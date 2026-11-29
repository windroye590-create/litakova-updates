-- Instructor administration, progress monitoring and audited answer corrections.
-- Existing accounts, password verifiers, attempts and originals are preserved.
alter table litakova_pilot.users add column if not exists revision integer not null default 1;
alter table litakova_pilot.attempts add column if not exists last_contact_at timestamptz;
alter table litakova_pilot.results add column if not exists answer_revision integer not null default 0;
create table if not exists litakova_pilot.admin_receipts (
 actor_id text not null references litakova_pilot.users(id), request_id text not null,
 digest text not null, response jsonb not null, primary key(actor_id,request_id)
);
create table if not exists litakova_pilot.admin_audit (
 id text primary key default gen_random_uuid()::text,
 actor_id text not null references litakova_pilot.users(id), action text not null,
 target_id text not null, details jsonb not null default '{}', created_at timestamptz not null default now()
);
create index if not exists admin_audit_actor_idx on litakova_pilot.admin_audit(actor_id);
create index if not exists admin_audit_target_idx on litakova_pilot.admin_audit(target_id,created_at desc);
create table if not exists litakova_pilot.cadet_notes (
 id text not null, cadet_id text not null references litakova_pilot.users(id),
 author_id text not null references litakova_pilot.users(id), text text not null check(length(text) between 1 and 2000),
 created_at timestamptz not null default now(), primary key(author_id,id)
);
create index if not exists cadet_notes_cadet_idx on litakova_pilot.cadet_notes(cadet_id,created_at desc);
create table if not exists litakova_pilot.answer_amendments (
 id text primary key default gen_random_uuid()::text,
 result_id text not null references litakova_pilot.results(id), revision integer not null,
 actor_id text not null references litakova_pilot.users(id), reason text not null check(length(reason) between 3 and 1000),
 before_result jsonb not null, before_review jsonb not null, after_result jsonb not null, after_review jsonb not null,
 request_id text not null, digest text not null, created_at timestamptz not null default now(),
 unique(result_id,revision), unique(actor_id,request_id)
);
create index if not exists answer_amendments_actor_idx on litakova_pilot.answer_amendments(actor_id);
alter table litakova_pilot.admin_receipts enable row level security;
alter table litakova_pilot.admin_audit enable row level security;
alter table litakova_pilot.cadet_notes enable row level security;
alter table litakova_pilot.answer_amendments enable row level security;
revoke all on litakova_pilot.admin_receipts,litakova_pilot.admin_audit,litakova_pilot.cadet_notes,litakova_pilot.answer_amendments from public,anon,authenticated,service_role;
grant select,insert on litakova_pilot.admin_receipts,litakova_pilot.admin_audit,litakova_pilot.cadet_notes,litakova_pilot.answer_amendments to service_role;

create or replace function litakova_pilot.contact_attempt() returns trigger
language plpgsql security invoker set search_path='' as $$
begin new.last_contact_at:=statement_timestamp();return new;end $$;
drop trigger if exists attempt_contact on litakova_pilot.attempts;
create trigger attempt_contact before update on litakova_pilot.attempts for each row execute function litakova_pilot.contact_attempt();

create or replace function litakova_pilot.check_credential(value jsonb) returns void
language plpgsql immutable security invoker set search_path='' as $$
begin
 if jsonb_typeof(value->'passwordSalt') is distinct from 'string' or jsonb_typeof(value->'passwordHash') is distinct from 'string'
 or coalesce(value->>'passwordSalt','') !~ '^[A-Za-z0-9+/]{22}==$' or coalesce(value->>'passwordHash','') !~ '^[A-Za-z0-9+/]{43}=$'
 then perform litakova_pilot.fail('BAD_REQUEST','Некоректні дані нового пароля.');end if;
 if octet_length(decode(value->>'passwordSalt','base64'))<>16 or octet_length(decode(value->>'passwordHash','base64'))<>32 then
  perform litakova_pilot.fail('BAD_REQUEST','Некоректні дані нового пароля.');end if;
end $$;

create or replace function litakova_pilot.manage_people(request jsonb, actor litakova_pilot.users) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare method text:=request->>'method';path text:=request->>'path';b jsonb:=coalesce(request->'body','{}');
 target text;g litakova_pilot.groups;member litakova_pilot.users;item jsonb;members jsonb;response jsonb;wanted_name text;login text;
 rid text;digest text;receipt litakova_pilot.admin_receipts;new_id text;rows jsonb:='[]';note litakova_pilot.cadet_notes;
begin
 if path !~ '^/api/instructor/(groups($|/)|users($|/)|cadets/[^/]+($|/notes$))' then return null;end if;
 if actor.id is null then perform litakova_pilot.fail('SESSION_EXPIRED','Увійдіть у свій обліковий запис.');end if;
 if actor.role<>'instructor' then perform litakova_pilot.fail('FORBIDDEN','Лише для інструктора.');end if;
 if path='/api/instructor/groups' and method='POST' then
  if jsonb_typeof(b->'name') is distinct from 'string' or length(btrim(b->>'name')) not between 1 and 80 or b->>'name' ~ '[[:cntrl:]]' then perform litakova_pilot.fail('BAD_REQUEST','Назва групи: 1–80 символів.');end if;
  wanted_name:=btrim(b->>'name');perform pg_advisory_xact_lock(hashtextextended(lower(wanted_name),275));
  if exists(select 1 from litakova_pilot.groups gg where lower(btrim(gg.name))=lower(wanted_name)) then perform litakova_pilot.fail('ALREADY_EXISTS','Група з такою назвою вже існує.');end if;
  insert into litakova_pilot.groups(id,name) values(gen_random_uuid()::text,wanted_name) returning * into g;
  insert into litakova_pilot.admin_audit(actor_id,action,target_id) values(actor.id,'group-created',g.id);
  return jsonb_build_object('group',jsonb_build_object('id',g.id,'name',g.name,'revision',g.revision,'archived',g.archived));
 end if;
 if path ~ '^/api/instructor/groups/[^/]+(/archive)?$' and method in ('POST','DELETE') then
  target:=split_part(path,'/',5);select * into g from litakova_pilot.groups where id=target and managed for update;
  if not found then perform litakova_pilot.fail('NOT_FOUND','Групу не знайдено.');end if;
  if path like '%/archive' and method='POST' then
   if jsonb_typeof(b->'archived') is distinct from 'boolean' or b->>'expectedRevision' !~ '^[0-9]{1,9}$' then perform litakova_pilot.fail('BAD_REQUEST','Оновіть групу та повторіть дію.');end if;
   if (b->>'expectedRevision')::integer is distinct from g.revision then perform litakova_pilot.fail('REVISION_CONFLICT','Групу вже змінено. Оновіть список.');end if;
   update litakova_pilot.groups set archived=(b->>'archived')::boolean,revision=revision+1 where id=g.id returning * into g;
   insert into litakova_pilot.admin_audit(actor_id,action,target_id,details) values(actor.id,'group-archive',g.id,jsonb_build_object('archived',g.archived));
   return jsonb_build_object('group',jsonb_build_object('id',g.id,'name',g.name,'revision',g.revision,'archived',g.archived));
  elsif method='DELETE' and path not like '%/archive' then
   if exists(select 1 from litakova_pilot.users where group_id=g.id) or exists(select 1 from litakova_pilot.settings where assessment_group_id=g.id)
    or exists(select 1 from litakova_pilot.tests where litakova_pilot.assigned_groups(source->>'description') ? g.name or group_rules ? g.id)
   then perform litakova_pilot.fail('GROUP_NOT_EMPTY','Група містить курсантів або призначення. Використайте архівування.');end if;
   delete from litakova_pilot.groups where id=g.id;
   insert into litakova_pilot.admin_audit(actor_id,action,target_id) values(actor.id,'empty-group-deleted',g.id);
   return jsonb_build_object('deleted',true,'groupId',g.id);
  end if;
 end if;
 if path in ('/api/instructor/users','/api/instructor/users/import') and method='POST' then
  members:=case when path like '%/import' then b->'users' else jsonb_build_array(b) end;
  if jsonb_typeof(members) is distinct from 'array' or jsonb_array_length(members) not between 1 and 100 then perform litakova_pilot.fail('BAD_REQUEST','За один імпорт можна додати 1–100 курсантів.');end if;
  rid:=b->>'requestId';
  if rid is not null then
   if rid !~ '^[A-Za-z0-9_-]{8,100}$' then perform litakova_pilot.fail('BAD_REQUEST','Некоректний ключ імпорту.');end if;
   digest:=encode(extensions.digest(b::text,'sha256'),'hex');select * into receipt from litakova_pilot.admin_receipts where actor_id=actor.id and request_id=rid;
   if found then
    if receipt.digest<>digest then perform litakova_pilot.fail('REQUEST_CONFLICT','Ключ імпорту використано для іншого списку.');end if;
    return receipt.response;
   end if;
  elsif path like '%/import' then perform litakova_pilot.fail('BAD_REQUEST','Відсутній ключ імпорту.');end if;
  -- One roster transaction serializes duplicate identities from different PCs.
  perform pg_advisory_xact_lock(276,1);
  for item in select * from jsonb_array_elements(members) loop
   if jsonb_typeof(item) is distinct from 'object' or jsonb_typeof(item->'fullName') is distinct from 'string' or length(btrim(item->>'fullName')) not between 1 and 160
    or jsonb_typeof(item->'username') is distinct from 'string' or length(btrim(item->>'username')) not between 3 and 80
    or item->>'username' ~ '[[:space:][:cntrl:]]' or item->>'fullName' ~ '[[:cntrl:]]' or jsonb_typeof(item->'groupName') is distinct from 'string'
   then perform litakova_pilot.fail('BAD_REQUEST','Перевірте ПІБ, логін і групу кожного курсанта.');end if;
   perform litakova_pilot.check_credential(item);login:=btrim(item->>'username');
   if exists(select 1 from litakova_pilot.users where lower(btrim(username))=lower(login)) then perform litakova_pilot.fail('ALREADY_EXISTS','Логін «'||login||'» уже зайнятий. Імпорт не виконано.');end if;
   select * into g from litakova_pilot.groups where lower(btrim(groups.name))=lower(btrim(item->>'groupName')) and not archived and managed for share;
   if not found then perform litakova_pilot.fail('BAD_GROUP','Оберіть наявну активну групу.');end if;
   insert into litakova_pilot.users(id,username,full_name,role,group_id,password_salt,password_hash)
    values(gen_random_uuid()::text,login,btrim(item->>'fullName'),'cadet',g.id,item->>'passwordSalt',item->>'passwordHash') returning * into member;
   rows:=rows||jsonb_build_array(litakova_pilot.public_user(member)||jsonb_build_object('revision',member.revision));
   insert into litakova_pilot.admin_audit(actor_id,action,target_id,details) values(actor.id,'cadet-created',member.id,jsonb_build_object('groupId',g.id));
  end loop;
  response:=jsonb_build_object('created',true,'users',rows,'user',rows->0,'count',jsonb_array_length(rows));
  if rid is not null then insert into litakova_pilot.admin_receipts values(actor.id,rid,digest,response);end if;
  return response;
 end if;
 if path ~ '^/api/instructor/users/[^/]+/(group|status|password)$' and method='POST' then
  target:=split_part(path,'/',5);perform pg_advisory_xact_lock(hashtextextended(target,172));
  select * into member from litakova_pilot.users where id=target and role='cadet' for update;
  if not found then perform litakova_pilot.fail('NOT_FOUND','Курсанта не знайдено.');end if;
  if path like '%/group' then
   if jsonb_typeof(b->'groupId') is distinct from 'string' or jsonb_typeof(b->'expectedGroupName') is distinct from 'string' then perform litakova_pilot.fail('BAD_REQUEST','Оберіть нову групу.');end if;
   if b->>'expectedGroupName' is distinct from (select gg.name from litakova_pilot.groups gg where gg.id=member.group_id) then perform litakova_pilot.fail('REVISION_CONFLICT','Групу курсанта вже змінено. Оновіть список.');end if;
   if exists(select 1 from litakova_pilot.attempts where user_id=target and status='active') then perform litakova_pilot.fail('ACTIVE_ATTEMPT','Спочатку завершіть розпочаті тести курсанта, включно з простроченими.');end if;
   select * into g from litakova_pilot.groups where id=b->>'groupId' and not archived and managed for share;
   if not found then perform litakova_pilot.fail('BAD_GROUP','Групу не знайдено або архівовано.');end if;
   update litakova_pilot.users set group_id=g.id,revision=revision+1 where id=target returning * into member;
   delete from litakova_pilot.sessions where user_id=target;
  elsif path like '%/status' then
   if jsonb_typeof(b->'active') is distinct from 'boolean' then perform litakova_pilot.fail('BAD_REQUEST','Некоректний статус облікового запису.');end if;
   update litakova_pilot.users set active=(b->>'active')::boolean,revision=revision+1 where id=target returning * into member;
   delete from litakova_pilot.sessions where user_id=target;
  else
   perform litakova_pilot.check_credential(b);
   update litakova_pilot.users set password_salt=b->>'passwordSalt',password_hash=b->>'passwordHash',revision=revision+1 where id=target returning * into member;
   delete from litakova_pilot.sessions where user_id=target;
  end if;
  insert into litakova_pilot.admin_audit(actor_id,action,target_id,details) values(actor.id,'cadet-'||split_part(path,'/',6),target,jsonb_build_object('groupId',member.group_id,'active',member.active));
  return jsonb_build_object('saved',true,'transferred',path like '%/group','user',litakova_pilot.public_user(member)||jsonb_build_object('revision',member.revision));
 end if;
 if path ~ '^/api/instructor/cadets/[^/]+(/notes)?$' then
  target:=split_part(path,'/',5);select * into member from litakova_pilot.users where id=target and role='cadet';
  if not found then perform litakova_pilot.fail('NOT_FOUND','Курсанта не знайдено.');end if;
  if path like '%/notes' and method='POST' then
   if jsonb_typeof(b->'text') is distinct from 'string' or length(btrim(b->>'text')) not between 1 and 2000 or coalesce(b->>'requestId','')!~'^[A-Za-z0-9_-]{8,100}$' then perform litakova_pilot.fail('BAD_REQUEST','Примітка: 1–2000 символів.');end if;
   select * into note from litakova_pilot.cadet_notes where author_id=actor.id and id=b->>'requestId';
   if found and (note.cadet_id<>target or note.text<>btrim(b->>'text')) then perform litakova_pilot.fail('REQUEST_CONFLICT','Ключ примітки використано повторно.');end if;
   if note.id is null then insert into litakova_pilot.cadet_notes(id,cadet_id,author_id,text) values(b->>'requestId',target,actor.id,btrim(b->>'text')) returning * into note;end if;
   return jsonb_build_object('saved',true,'cadetId',target,'note',jsonb_build_object('id',note.id,'cadetId',target,'text',note.text,'authorId',actor.id,'authorName',actor.full_name,'createdAt',note.created_at));
  elsif method='GET' and path not like '%/notes' then
   perform set_config('litakova.viewer_group',coalesce(member.group_id,''),true);
   return jsonb_build_object('cadetCardProtocol',1,'cadet',litakova_pilot.public_user(member),'updatedAt',statement_timestamp(),
    'results',(select coalesce(jsonb_agg(result order by created_at desc),'[]') from litakova_pilot.results where user_id=target),
    'tests',(select coalesce(jsonb_agg(litakova_pilot.test_for(tt,'cadet',false)),'[]') from litakova_pilot.tests tt where litakova_pilot.catalog_visible(tt,member,null,null)),
    'notes',(select coalesce(jsonb_agg(jsonb_build_object('id',nn.id,'cadetId',target,'text',nn.text,'authorId',nn.author_id,'authorName',author.full_name,'createdAt',nn.created_at) order by nn.created_at desc),'[]') from litakova_pilot.cadet_notes nn join litakova_pilot.users author on author.id=nn.author_id where nn.cadet_id=target),
    'recoveries','[]'::jsonb);
  end if;
 end if;
 perform litakova_pilot.fail('NOT_FOUND','Дію керування не знайдено.');return null;
end $$;

create or replace function litakova_pilot.monitor_exam(request jsonb, actor litakova_pilot.users) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare b jsonb:=coalesce(request->'body','{}');t litakova_pilot.tests;g litakova_pilot.groups;rows jsonb;revision text;
begin
 if request->>'path'<>'/api/instructor/exam-control' then return null;end if;
 if actor.id is null then perform litakova_pilot.fail('SESSION_EXPIRED','Увійдіть у свій обліковий запис.');end if;
 if actor.role<>'instructor' then perform litakova_pilot.fail('FORBIDDEN','Лише для інструктора.');end if;
 if request->>'method'<>'GET' or jsonb_typeof(b->'testId') is distinct from 'string' or jsonb_typeof(b->'groupId') is distinct from 'string' then perform litakova_pilot.fail('BAD_REQUEST','Оберіть іспит і групу.');end if;
 select * into t from litakova_pilot.tests where id=b->>'testId' and managed and source->>'mode'='exam';
 select * into g from litakova_pilot.groups where id=b->>'groupId' and managed;
 if t.id is null or g.id is null then perform litakova_pilot.fail('NOT_FOUND','Іспит або групу не знайдено.');end if;
 select coalesce(jsonb_agg(jsonb_build_object('userId',u.id,'fullName',u.full_name,'username',u.username,'active',u.active,
  'status',case when r.id is not null then 'completed' when a.id is null then 'not_started' when a.deadline<=statement_timestamp() then 'expired' else 'in_progress' end,
  'answeredCount',coalesce((select count(*) from jsonb_each(a.answers) entry where jsonb_typeof(value)='array' and value<>'[]' or jsonb_typeof(value)='string' and length(btrim(value#>>'{}'))>0),0),
  'totalQuestions',jsonb_array_length(coalesce(a.visible_test,t.source)->'questions'),'startedAt',a.started_at,'deadline',a.deadline,
  'lastSavedAt',coalesce(a.last_contact_at,a.started_at),'resultId',r.id,'score',r.result->'score','gradingStatus',r.result->>'gradingStatus') order by u.full_name,u.id),'[]') into rows
 from litakova_pilot.users u left join litakova_pilot.attempts a on a.user_id=u.id and a.test_id=t.id
 left join litakova_pilot.results r on r.user_id=u.id and r.test_id=t.id
 where u.role='cadet' and u.group_id=g.id;
 revision:=md5(rows::text||':'||g.revision::text||':'||t.revision::text);
 return jsonb_build_object('examControlProtocol',1,'userId',actor.id,'generatedAt',statement_timestamp(),'revision',revision,
  'unchanged',b->>'knownRevision'=revision,'test',jsonb_build_object('id',t.id,'title',t.source->>'title','questionCount',jsonb_array_length(t.source->'questions'),'archived',t.archived,
   'assigned',jsonb_array_length(litakova_pilot.assigned_groups(t.source->>'description'))=0 or litakova_pilot.assigned_groups(t.source->>'description') ? g.name,
   'open',not t.answers_released and coalesce((t.group_rules->>g.id)::boolean,t.open)),
  'group',jsonb_build_object('id',g.id,'name',g.name,'archived',g.archived),'rows',case when b->>'knownRevision'=revision then null else rows end,
  'counts',(select jsonb_build_object('total',count(*),'notStarted',count(*) filter(where e->>'status'='not_started'),
   'inProgress',count(*) filter(where e->>'status'='in_progress'),'expired',count(*) filter(where e->>'status'='expired'),'completed',count(*) filter(where e->>'status'='completed')) from jsonb_array_elements(rows) e));
end $$;

create or replace function litakova_pilot.amend_answers(request jsonb, actor litakova_pilot.users) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare b jsonb:=coalesce(request->'body','{}');target text;r litakova_pilot.results;a litakova_pilot.attempts;
 item jsonb;q jsonb;selected jsonb;correct_ids jsonb;answers jsonb;new_review jsonb:='[]';new_result jsonb;
 original_result jsonb;original_review jsonb;original_answer jsonb:='{}';current_answers jsonb:='{}';entry litakova_pilot.answer_amendments;
 pending integer:=0;earned integer:=0;correct integer:=0;points integer;score integer;rid text;digest text;reason text;
begin
 if coalesce(request->>'path','') !~ '^/api/instructor/results/[^/]+/(amend|amendments)$' then return null;end if;
 if actor.id is null then perform litakova_pilot.fail('SESSION_EXPIRED','Увійдіть у свій обліковий запис.');end if;
 if actor.role<>'instructor' then perform litakova_pilot.fail('FORBIDDEN','Лише для інструктора.');end if;
 target:=split_part(request->>'path','/',5);
 select * into r from litakova_pilot.results where id=target for update;
 if not found then perform litakova_pilot.fail('NOT_FOUND','Завершену роботу не знайдено.');end if;
 select * into a from litakova_pilot.attempts where id=r.attempt_id;
 if request->>'method'='GET' and request->>'path' like '%/amendments' then
  if b ? 'beforeRevision' and (jsonb_typeof(b->'beforeRevision') is distinct from 'number' or coalesce(b->>'beforeRevision','')!~'^[1-9][0-9]{0,8}$') then perform litakova_pilot.fail('BAD_REQUEST','Некоректна сторінка історії.');end if;
  return jsonb_build_object('answerAmendmentProtocol',1,'resultId',r.id,'answerRevision',r.answer_revision,
   'entries',(select coalesce(jsonb_agg(to_jsonb(history) order by history.revision desc),'[]') from
    (select aa.id,aa.revision,aa.reason,aa.created_at as "createdAt",teacher.full_name as "authorName",
      aa.before_result->'score' as "beforeScore",aa.after_result->'score' as "afterScore",
      (select count(*) from jsonb_array_elements(aa.before_review) old_q join jsonb_array_elements(aa.after_review) new_q on old_q->>'questionId'=new_q->>'questionId'
       where (old_q->'text') is distinct from (new_q->'text') or (old_q->'selectedAnswerIds') is distinct from (new_q->'selectedAnswerIds')) as "changedQuestions"
     from litakova_pilot.answer_amendments aa join litakova_pilot.users teacher on teacher.id=aa.actor_id
     where aa.result_id=r.id and aa.revision<coalesce((b->>'beforeRevision')::integer,2147483647) order by aa.revision desc limit 20) history));
 end if;
 if request->>'path' not like '%/amend' then perform litakova_pilot.fail('NOT_FOUND','Дію не знайдено.');end if;
 for item in select * from jsonb_array_elements(r.review) loop
  current_answers:=current_answers||jsonb_build_object(item->>'questionId',case when item->>'type'='written' then coalesce(item->'text','""') else coalesce(item->'selectedAnswerIds','[]') end);
 end loop;
 if request->>'method'='GET' then
  return jsonb_build_object('answerAmendmentProtocol',1,'result',r.result,'source',a.source,'answers',current_answers,
   'originalAnswers',a.answers,'answerRevision',r.answer_revision,'expectedRevision',coalesce((r.result->>'gradingRevision')::integer,0));
 end if;
 if request->>'method'<>'POST' then perform litakova_pilot.fail('NOT_FOUND','Дію не знайдено.');end if;
 rid:=b->>'requestId';reason:=btrim(b->>'reason');digest:=encode(extensions.digest(b::text,'sha256'),'hex');
 if coalesce(rid,'')!~'^[A-Za-z0-9_-]{8,100}$' or jsonb_typeof(b->'reason') is distinct from 'string' or length(reason) not between 3 and 1000
  or jsonb_typeof(b->'expectedRevision') is distinct from 'number' or coalesce(b->>'expectedRevision','')!~'^[0-9]{1,9}$' then perform litakova_pilot.fail('BAD_REQUEST','Зазначте причину виправлення та оновіть роботу.');end if;
 select * into entry from litakova_pilot.answer_amendments where actor_id=actor.id and request_id=rid;
 if found then
  if entry.result_id<>r.id or entry.digest<>digest then perform litakova_pilot.fail('REQUEST_CONFLICT','Ключ виправлення використано для інших змін.');end if;
  return litakova_pilot.review_reply(r,'instructor')||jsonb_build_object('amended',true,'answerRevision',r.answer_revision);
 end if;
 if (b->>'expectedRevision')::integer<>coalesce((r.result->>'gradingRevision')::integer,0) then perform litakova_pilot.fail('REVISION_CONFLICT','Роботу вже змінено з іншого ПК. Завантажте поточну версію.');end if;
 if exists(select 1 from litakova_pilot.review_leases where result_id=r.id and expires_at>statement_timestamp()) then perform litakova_pilot.fail('REVIEW_IN_PROGRESS','Завершіть поточну перевірку роботи перед виправленням відповідей.');end if;
 answers:=litakova_pilot.check_answers(a.source,b->'answers');
 if (select count(*) from jsonb_object_keys(b->'answers'))<>jsonb_array_length(a.source->'questions') then perform litakova_pilot.fail('BAD_REQUEST','Потрібні відповіді для всіх питань.');end if;
 if answers=current_answers then perform litakova_pilot.fail('NO_CHANGES','Відповіді не змінено.');end if;
 original_result:=r.result;original_review:=r.review;
 for item in select * from jsonb_array_elements(r.review) loop
  select value into q from jsonb_array_elements(a.source->'questions') where value->>'id'=item->>'questionId';
  selected:=answers->(q->>'id');points:=(item->>'maxPoints')::integer;
  if item->>'type'='written' then
   if selected is distinct from item->'text' then item:=item||jsonb_build_object('text',selected#>>'{}','points',null,'earnedPoints',null,'comment','','gradedBy',null);end if;
   if item->>'points' is null then pending:=pending+1;else earned:=earned+(item->>'points')::integer;end if;
  else
   select jsonb_agg(v->>'id' order by v->>'id') into correct_ids from jsonb_array_elements(q->'answers') v where v->>'isCorrect'='true';
   if selected=correct_ids then correct:=correct+1;earned:=earned+points;end if;
   item:=item||jsonb_build_object('selectedAnswerIds',selected,'selectedAnswerId',coalesce(selected->>0,'0'),
    'selectedAnswerText',coalesce((select string_agg(option->>'text','; ' order by option->>'id') from jsonb_array_elements(q->'answers') option where selected ? (option->>'id')),'Без відповіді'),
    'correct',selected=correct_ids,'isCorrect',selected=correct_ids,'earnedPoints',case when selected=correct_ids then points else 0 end);
  end if;
  new_review:=new_review||jsonb_build_array(item);
 end loop;
 score:=case when pending=0 then round(100.0*earned/(r.result->>'maxPoints')::integer) else null end;
 new_result:=r.result||jsonb_build_object('correct',correct,'earnedPoints',earned,'pendingWritten',pending,'score',score,
  'passed',case when pending=0 then score>=(a.source->>'passingPercent')::integer else null end,
  'gradingStatus',case when pending=0 then 'graded' else 'pending_review' end,'gradingRevision',coalesce((r.result->>'gradingRevision')::integer,0)+1,
  'answerRevision',r.answer_revision+1,'answersAmended',true,'answersAmendedAt',statement_timestamp());
 insert into litakova_pilot.answer_amendments(result_id,revision,actor_id,reason,before_result,before_review,after_result,after_review,request_id,digest)
 values(r.id,r.answer_revision+1,actor.id,reason,original_result,original_review,new_result,new_review,rid,digest);
 update litakova_pilot.results set result=new_result,review=new_review,answer_revision=answer_revision+1,grading_request=null,grading_digest=null,grading_owner=null where id=r.id returning * into r;
 delete from litakova_pilot.review_leases where result_id=r.id;
 insert into litakova_pilot.admin_audit(actor_id,action,target_id,details) values(actor.id,'answers-amended',r.id,jsonb_build_object('revision',r.answer_revision,'reason',reason));
 return litakova_pilot.review_reply(r,'instructor')||jsonb_build_object('amended',true,'answerRevision',r.answer_revision);
end $$;

create or replace function litakova_pilot.management_route(request jsonb) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare actor litakova_pilot.users;response jsonb;uid text;supplied_hash text;
begin
 if jsonb_typeof(request) is distinct from 'object' then perform litakova_pilot.fail('BAD_REQUEST','Некоректний запит.');end if;
 if request->>'action' is distinct from 'api' then return litakova_pilot.route(request);end if;
 if jsonb_typeof(request->'body') is distinct from 'object' or coalesce(request->>'method','') not in ('GET','POST','DELETE')
  or jsonb_typeof(request->'path') is distinct from 'string' then perform litakova_pilot.fail('BAD_REQUEST','Некоректний запит.');end if;
 supplied_hash:=encode(extensions.digest(coalesce(request->>'token',''),'sha256'),'hex');
 select user_id into uid from litakova_pilot.sessions s where s.token_hash=supplied_hash and expires_at>statement_timestamp();
 if uid is not null and request->>'method' in ('POST','DELETE') then
  perform pg_advisory_xact_lock(hashtextextended(uid,172));
  select user_id into uid from litakova_pilot.sessions s where s.token_hash=supplied_hash and expires_at>statement_timestamp();
 end if;
 select * into actor from litakova_pilot.users where id=uid and active;
 perform set_config('litakova.viewer_group',coalesce(actor.group_id,''),true);
 response:=litakova_pilot.manage_people(request,actor);if response is not null then return response;end if;
 response:=litakova_pilot.monitor_exam(request,actor);if response is not null then return response;end if;
 response:=litakova_pilot.amend_answers(request,actor);if response is not null then return response;end if;
 response:=litakova_pilot.route(request);
 if request->>'path'='/api/workspace' and request->>'method'='GET' and request->>'managementProtocol'='1' and actor.role='instructor' then
  response:=jsonb_set(response,'{capabilities}',coalesce(response->'capabilities','{}')||jsonb_build_object('groupArchive',true,'cadetManagement',true,'examControl',true,'answerAmendments',true,'cadetCard',true));
 end if;
 return response;
end $$;

create or replace function public.litakova_pilot_api(request jsonb) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare result jsonb;code text;detail text;
begin
 result:=litakova_pilot.management_route(request);
 return jsonb_build_object('ok',true)||result;
exception when sqlstate 'P0001' then
 get stacked diagnostics code=message_text,detail=pg_exception_detail;
 return jsonb_build_object('ok',false,'code',code,'error',detail);
end $$;
revoke all on all functions in schema litakova_pilot from public,anon,authenticated;
grant execute on all functions in schema litakova_pilot to service_role;
revoke all on function public.litakova_pilot_api(jsonb) from public,anon,authenticated;
grant execute on function public.litakova_pilot_api(jsonb) to service_role;

-- The original load-test cohort remains intact and outside instructor menus.
update litakova_pilot.groups set managed=false where id='pilot-group' and managed;
