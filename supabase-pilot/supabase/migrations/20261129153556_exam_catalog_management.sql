-- Upgrade 0.0.5 without rewriting accounts, attempts, questions or accepted grades.
do $guard$ begin if encode(extensions.digest((select prosrc from pg_proc where oid='litakova_pilot.test_for(litakova_pilot.tests,text,boolean)'::regprocedure),'sha256'),'hex') not in ('7aad0d71f3b6303db9d82031f68deb7ce4c4896a815594e4dbb809675d1f0c05','975a93988708d40960547fb2871bfc878e444c8e302e780916b8145dbe672ad4') then raise exception 'Unexpected test_for version; aborting catalog upgrade';end if;end $guard$;
do $guard$ begin if encode(extensions.digest((select prosrc from pg_proc where oid='litakova_pilot.review_reply(litakova_pilot.results,text)'::regprocedure),'sha256'),'hex') not in ('c253819737c377ff0e975142c071ff073976e9e51df33a181f312349de8a6b0a','4df9da5683e5185ebafa4cb6c43100a00b4b4dad5cc673966108f6706f58e72b') then raise exception 'Unexpected review_reply version; aborting catalog upgrade';end if;end $guard$;
do $guard$ begin if encode(extensions.digest((select prosrc from pg_proc where oid='litakova_pilot.check_answers(jsonb,jsonb)'::regprocedure),'sha256'),'hex') not in ('a417bc5c37386e74e5ca1d318c6760b0a0ef644f9f3907b2712cc3f9680649ca','c3de69ddf77e9b937917b9ac18b1bd4356a1cc25a458e10c68749017759b43c2') then raise exception 'Unexpected check_answers version; aborting catalog upgrade';end if;end $guard$;
do $guard$ begin if encode(extensions.digest((select prosrc from pg_proc where oid='litakova_pilot.finalize(litakova_pilot.attempts,integer)'::regprocedure),'sha256'),'hex') not in ('00d853d8e06e002b1bcdba3fa608f343705ee2dfb695826dfbd4f70244975a3e','e6ff3f6b245fba74d780ec9251749bbead93d2534515d7db607c185bf14242ab') then raise exception 'Unexpected finalize version; aborting catalog upgrade';end if;end $guard$;
do $guard$ begin if encode(extensions.digest((select prosrc from pg_proc where oid='litakova_pilot.result_in_scope(text,text,text,text)'::regprocedure),'sha256'),'hex') not in ('203a6df058b889713c8fe29304c7fb2302d596e853afc3aaa1f8b6f517a1608f','8a53461fd6c0b793b2c566cad4b1ecb58cf2fe26efb6ce390cac30f4de5eb2fb') then raise exception 'Unexpected result_in_scope version; aborting catalog upgrade';end if;end $guard$;
do $guard$ begin if encode(extensions.digest((select prosrc from pg_proc where oid='litakova_pilot.route(jsonb)'::regprocedure),'sha256'),'hex') not in ('38551274133626df5d55a0d97e5724d30f91bf30da0ad9c5d50f802e16ac562c','eaca22ad66f99db46847809ae8fd200034420b9ffc47e8e98c86f5e4fffedfe5') then raise exception 'Unexpected route version; aborting catalog upgrade';end if;end $guard$;
-- Additive catalog support. The migration activates only the real assessment;
-- local bootstrap leaves catalog_enabled=false for legacy contract fixtures.
alter table litakova_pilot.settings add column if not exists catalog_enabled boolean not null default false;
alter table litakova_pilot.tests add column if not exists managed boolean not null default false;
alter table litakova_pilot.tests add column if not exists archived boolean not null default false;
alter table litakova_pilot.tests add column if not exists deleted boolean not null default false;
alter table litakova_pilot.tests add column if not exists group_rules jsonb not null default '{}';
alter table litakova_pilot.tests add column if not exists creation_owner text;
alter table litakova_pilot.tests add column if not exists creation_request text;
alter table litakova_pilot.tests add column if not exists creation_digest text;
alter table litakova_pilot.tests add column if not exists replaces_id text;
create unique index if not exists tests_publication_receipt_idx on litakova_pilot.tests(creation_owner,creation_request) where creation_request is not null;
create index if not exists tests_managed_catalog_idx on litakova_pilot.tests(created_at,id) where managed and not archived and not deleted;
alter table litakova_pilot.results add column if not exists grading_request text;
alter table litakova_pilot.results add column if not exists grading_digest text;
alter table litakova_pilot.results add column if not exists grading_owner text;
create table if not exists litakova_pilot.question_bank (
 id text primary key, question jsonb not null, category text not null,
 difficulty text not null check(difficulty in ('easy','medium','hard')),
 created_by text not null references litakova_pilot.users(id), created_at timestamptz not null default now()
);
create index if not exists question_bank_created_by_idx on litakova_pilot.question_bank(created_by);
create table if not exists litakova_pilot.review_leases (
 result_id text primary key references litakova_pilot.results(id),
 reviewer_id text not null references litakova_pilot.users(id), client_id text not null,
 lease_id text not null, expires_at timestamptz not null
);
create index if not exists review_leases_reviewer_idx on litakova_pilot.review_leases(reviewer_id);
alter table litakova_pilot.question_bank enable row level security;
alter table litakova_pilot.review_leases enable row level security;
revoke all on litakova_pilot.question_bank,litakova_pilot.review_leases from public,anon,authenticated;
grant select,insert,update,delete on litakova_pilot.question_bank,litakova_pilot.review_leases to service_role;

create or replace function litakova_pilot.assigned_groups(description text) returns jsonb
language plpgsql immutable security invoker set search_path='' as $$
declare encoded text; value jsonb;
begin
 encoded:=substring(description from '\[\[LK-GROUPS:([A-Za-z0-9_-]+)\]\]');
 if encoded is null then
  if position('[[LK-GROUPS:' in coalesce(description,''))>0 then perform litakova_pilot.fail('BAD_TEST','Некоректне призначення груп.');end if;
  return '[]';
 end if;
 begin
  value:=convert_from(decode(translate(encoded,'-_','+/')||repeat('=',(4-length(encoded)%4)%4),'base64'),'UTF8')::jsonb;
 exception when others then perform litakova_pilot.fail('BAD_TEST','Некоректне призначення груп.');end;
 if jsonb_typeof(value) is distinct from 'array' or jsonb_array_length(value)>200 then perform litakova_pilot.fail('BAD_TEST','Некоректне призначення груп.');end if;
 if exists(select 1 from jsonb_array_elements(value) g where jsonb_typeof(g)<>'string' or length(g#>>'{}') not between 1 and 80) then perform litakova_pilot.fail('BAD_TEST','Некоректна назва групи.');end if;
 return value;
end $$;

create or replace function litakova_pilot.catalog_visible(t litakova_pilot.tests, viewer litakova_pilot.users, selected_test text, selected_group text) returns boolean
language sql stable security invoker set search_path='' as $$
 select not t.deleted and not t.archived and (selected_test is null or t.id=selected_test)
 and (not (select catalog_enabled from litakova_pilot.settings) or t.managed)
 and (viewer.role='instructor' or t.source->>'published'='true' and (selected_group is null or viewer.group_id=selected_group)
  and (jsonb_array_length(litakova_pilot.assigned_groups(t.source->>'description'))=0 or litakova_pilot.assigned_groups(t.source->>'description') ? (select name from litakova_pilot.groups where id=viewer.group_id)))
$$;

create or replace function litakova_pilot.result_in_scope(owner_id text,test_id text,selected_test text,selected_group text) returns boolean
language sql stable security invoker set search_path='' as $$
 select (test_id=selected_test or selected_test is null and (not (select catalog_enabled from litakova_pilot.settings)
   or exists(select 1 from litakova_pilot.tests t where t.id=test_id and t.managed))) and
 (selected_group is null or exists(select 1 from litakova_pilot.users u where u.id=owner_id and u.group_id=selected_group and u.role='cadet'))
$$;

create or replace function litakova_pilot.test_for(t litakova_pilot.tests, role text, full_test boolean) returns jsonb
language sql stable security invoker set search_path='' as $$
 select (case when full_test then case when role='instructor' then t.source else litakova_pilot.safe_test(t.source) end else t.source-'questions' end)
 || jsonb_build_object('id',t.id,'questionCount',jsonb_array_length(t.source->'questions'),
 'assignedGroups',litakova_pilot.assigned_groups(t.source->>'description'),'archived',t.archived,'deleted',t.deleted,
 'answersReleased',t.answers_released,'answersReleasedAt',t.answers_released_at,
 'activeAttempts',case when role='instructor' then (select count(*) from litakova_pilot.attempts a where a.test_id=t.id and a.status='active' and a.deadline>statement_timestamp()) else null end,
 'access',jsonb_build_object('protocol',1,'open',case when role='cadet' then coalesce((t.group_rules->>(select assessment_group_id from litakova_pilot.settings))::boolean,t.open) else t.open end,
  'revision',t.revision,'defaultOpen',t.open,'groups',t.group_rules,'groupOverrides','[]'::jsonb))
$$;

create or replace function litakova_pilot.review_reply(r litakova_pilot.results, viewer_role text) returns jsonb
language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('result',r.result,'review',case when allowed then
  case when viewer_role<>'instructor' and r.result->>'gradingStatus'='pending_review' then
   (select jsonb_agg(case when question->>'type'='written' then question-'rubric'-'explanation' else question end order by position) from jsonb_array_elements(r.review) with ordinality entry(question,position))
  else r.review end else '[]'::jsonb end,'reviewAvailable',allowed,'answersReleased',allowed,'testMode',mode,'testAnswersReleased',released)
 from (select viewer_role='instructor' or not coalesce((t.source->>'mode'='exam' and (s.assessment_test_id=r.test_id or s.catalog_enabled and t.managed)),false) or t.answers_released as allowed,t.source->>'mode' as mode,t.answers_released as released
 from litakova_pilot.settings s join litakova_pilot.tests t on t.id=r.test_id) access
$$;

create or replace function litakova_pilot.normalized_test(body jsonb, test_id text, owner_id text) returns jsonb
language plpgsql volatile security invoker set search_path='' as $$
declare q jsonb; answer jsonb; questions jsonb:='[]'; answers jsonb; typ text; points integer; maximum integer:=0;
 qi integer:=0; ai integer; correct_count integer; written_count integer:=0; multi boolean:=false; description text; assigned jsonb; group_name text;
begin
 if jsonb_typeof(body) is distinct from 'object' or jsonb_typeof(body->'title') is distinct from 'string' or length(btrim(body->>'title')) not between 1 and 180
  or jsonb_typeof(body->'description') is distinct from 'string' or length(body->>'description')>4000 or jsonb_typeof(body->'mode') is distinct from 'string' or body->>'mode' not in ('training','exam')
  or jsonb_typeof(body->'published') is distinct from 'boolean' or jsonb_typeof(body->'passingPercent') is distinct from 'number' or coalesce(body->>'passingPercent','')!~'^[0-9]{1,3}$'
  or (body->>'passingPercent')::integer not between 1 and 100 or jsonb_typeof(body->'questions') is distinct from 'array' or jsonb_array_length(body->'questions') not between 1 and 200 then
  perform litakova_pilot.fail('BAD_TEST','Перевірте назву, режим, прохідний бал та питання тесту.');end if;
 if body->>'mode'='exam' and (jsonb_typeof(body->'durationMinutes') is distinct from 'number' or coalesce(body->>'durationMinutes','')!~'^[0-9]{1,3}$' or (body->>'durationMinutes')::integer not between 1 and 600) then
  perform litakova_pilot.fail('BAD_TEST','Тривалість іспиту: від 1 до 600 хвилин.');end if;
 description:=body->>'description';
 if description ~ '\[\[LK-(RETRY|ARCHIVED)' or body ? 'retryUserId' or body ? 'retakeOf' then perform litakova_pilot.fail('RETAKES_DISABLED','Повторне проходження тестів вимкнено.');end if;
 assigned:=litakova_pilot.assigned_groups(description);
 for group_name in select jsonb_array_elements_text(assigned) loop
  if not exists(select 1 from litakova_pilot.groups g join litakova_pilot.settings s on s.assessment_group_id=g.id where g.name=group_name) then perform litakova_pilot.fail('BAD_TEST','Оберіть доступну навчальну групу.');end if;
 end loop;
 for q in select * from jsonb_array_elements(body->'questions') loop
  qi:=qi+1;typ:=coalesce(q->>'type','choice');
  if jsonb_typeof(q) is distinct from 'object' or jsonb_typeof(q->'text') is distinct from 'string' or length(btrim(q->>'text')) not between 1 and 1000 or typ not in ('choice','written')
   or q ? 'rubric' and (jsonb_typeof(q->'rubric') is distinct from 'string' or length(q->>'rubric')>2000)
   or q ? 'explanation' and (jsonb_typeof(q->'explanation') is distinct from 'string' or length(q->>'explanation')>2000)
   or jsonb_typeof(q->'maxPoints') is distinct from 'number' or coalesce(q->>'maxPoints','')!~'^[0-9]{1,3}$' or (q->>'maxPoints')::integer not between 1 and 100 then
   perform litakova_pilot.fail('BAD_TEST','Перевірте текст, тип та бали кожного питання.');end if;
  points:=(q->>'maxPoints')::integer;maximum:=maximum+points;answers:='[]';correct_count:=0;ai:=0;
  if typ='written' then written_count:=written_count+1;
  else
   if jsonb_typeof(q->'answers') is distinct from 'array' or jsonb_array_length(q->'answers') not between 2 and 6 then perform litakova_pilot.fail('BAD_TEST','Потрібно від 2 до 6 варіантів відповіді.');end if;
   for answer in select * from jsonb_array_elements(q->'answers') loop
    ai:=ai+1;
    if jsonb_typeof(answer->'text') is distinct from 'string' or length(btrim(answer->>'text')) not between 1 and 500 or jsonb_typeof(answer->'isCorrect') is distinct from 'boolean' then
     perform litakova_pilot.fail('BAD_TEST','Заповніть варіанти й позначки правильних відповідей.');end if;
    if (answer->>'isCorrect')::boolean then correct_count:=correct_count+1;end if;
    answers:=answers||jsonb_build_array(jsonb_build_object('id',test_id||'-q'||qi||'-a'||ai,'text',btrim(answer->>'text'),'isCorrect',(answer->>'isCorrect')::boolean));
   end loop;
   if correct_count not in (1,2) then perform litakova_pilot.fail('BAD_TEST','Позначте одну або дві правильні відповіді.');end if;
   multi:=multi or correct_count=2;
  end if;
  questions:=questions||jsonb_build_array(jsonb_build_object('id',test_id||'-q'||qi,'type',typ,'text',btrim(q->>'text'),'maxPoints',points,'explanation',btrim(coalesce(q->>'explanation','')),'rubric',btrim(coalesce(q->>'rubric','')),'answers',answers));
 end loop;
 if multi then description:='[[LK-PC-MULTICHOICE:1]]'||E'\n'||description;end if;
 if written_count>0 or maximum<>qi then description:='[[LK-PC-WRITTEN:1]]'||E'\n'||description;end if;
 return jsonb_build_object('id',test_id,'title',btrim(body->>'title'),'description',description,'mode',body->>'mode',
  'durationMinutes',case when body->>'mode'='exam' then (body->>'durationMinutes')::integer else 0 end,'passingPercent',(body->>'passingPercent')::integer,
  'published',(body->>'published')::boolean,'questionCount',qi,'maxPoints',maximum,'choiceQuestionCount',qi-written_count,
  'randomizeQuestions',coalesce(substring(description from '\[\[LK-RANDOM:([^\]]*)\]\]') like '%Q%',true),
  'randomizeAnswers',coalesce(substring(description from '\[\[LK-RANDOM:([^\]]*)\]\]') like '%A%',true),
  'createdAt',statement_timestamp(),'createdBy',owner_id,'questions',questions);
end $$;

create or replace function litakova_pilot.check_answers(source jsonb, answer_values jsonb) returns jsonb
language plpgsql immutable security invoker set search_path='' as $$
declare q jsonb; selected jsonb; answer_id text; normalized jsonb:='{}'; seen text[];
begin
 if jsonb_typeof(answer_values) is distinct from 'object' or length(answer_values::text)>60000 then perform litakova_pilot.fail('BAD_REQUEST','Некоректні або завеликі відповіді.');end if;
 if exists(select 1 from jsonb_object_keys(answer_values) k where not exists(select 1 from jsonb_array_elements(source->'questions') qq(question) where qq.question->>'id'=k)) then perform litakova_pilot.fail('BAD_REQUEST','Невідоме питання.');end if;
 for q in select * from jsonb_array_elements(source->'questions') loop
  selected:=answer_values->(q->>'id');
  if q->>'type'='written' then
   if selected is null or selected='null' then selected:='""';end if;
   if jsonb_typeof(selected) is distinct from 'string' or length(selected#>>'{}')>3000 then perform litakova_pilot.fail('BAD_REQUEST','Письмова відповідь: до 3000 символів.');end if;
  else
   if selected is null or selected='null' or selected='"0"' or selected='0' then selected:='[]';
   elsif jsonb_typeof(selected) in ('string','number') then selected:=jsonb_build_array(selected);end if;
   if jsonb_typeof(selected) is distinct from 'array' or jsonb_array_length(selected)>2 then perform litakova_pilot.fail('BAD_REQUEST','Можна вибрати максимум дві відповіді.');end if;
   seen:='{}';
   for answer_id in select jsonb_array_elements_text(selected) loop
    if answer_id=any(seen) or not exists(select 1 from jsonb_array_elements(q->'answers') a where a->>'id'=answer_id) then perform litakova_pilot.fail('BAD_REQUEST','Невідомий або повторний варіант відповіді.');end if;
    seen:=array_append(seen,answer_id);
   end loop;
   selected:=coalesce((select jsonb_agg(x order by x) from unnest(seen) x),'[]'::jsonb);
  end if;
  normalized:=normalized||jsonb_build_object(q->>'id',selected);
 end loop;
 return normalized;
end $$;

create or replace function litakova_pilot.finalize(a litakova_pilot.attempts, duration integer) returns litakova_pilot.results
language plpgsql security invoker set search_path='' as $$
declare u litakova_pilot.users; r litakova_pilot.results; q jsonb; correct_ids jsonb; selected jsonb;
 review jsonb:='[]'; correct integer:=0; count integer:=0; choices integer:=0; pending integer:=0; earned integer:=0; maximum integer:=0; points integer; score integer; passed boolean; rid text:=gen_random_uuid()::text;
begin
 select * into r from litakova_pilot.results where attempt_id=a.id;if found then return r;end if;
 select * into u from litakova_pilot.users where id=a.user_id;
 for q in select * from jsonb_array_elements(a.source->'questions') loop
  count:=count+1;points:=coalesce((q->>'maxPoints')::integer,1);
  if points not between 1 and 100 then perform litakova_pilot.fail('BAD_TEST','Некоректні бали питання.');end if;
  maximum:=maximum+points;selected:=a.answers->(q->>'id');
  if q->>'type'='written' then
   pending:=pending+1;
   review:=review||jsonb_build_array(jsonb_build_object('questionId',q->>'id','questionText',q->>'text','type','written','text',coalesce(selected#>>'{}',''),'rubric',coalesce(q->>'rubric',''),'explanation',coalesce(q->>'explanation',''),'maxPoints',points,'points',null,'earnedPoints',null,'comment',''));
  else
   choices:=choices+1;selected:=coalesce(selected,'[]'::jsonb);
   select coalesce(jsonb_agg(v->>'id' order by v->>'id'),'[]') into correct_ids from jsonb_array_elements(q->'answers') v where v->>'isCorrect'='true';
   if selected=correct_ids then correct:=correct+1;earned:=earned+points;end if;
   review:=review||jsonb_build_array(jsonb_build_object('questionId',q->>'id','questionText',q->>'text','type','choice','answers',q->'answers','correctAnswerIds',correct_ids,'selectedAnswerIds',selected,
    'correctAnswerId',coalesce(correct_ids->>0,'0'),'selectedAnswerId',coalesce(selected->>0,'0'),
    'selectedAnswerText',coalesce((select string_agg(option->>'text','; ' order by option->>'id') from jsonb_array_elements(q->'answers') option where selected ? (option->>'id')),'Без відповіді'),
    'correctAnswerText',(select string_agg(option->>'text','; ' order by option->>'id') from jsonb_array_elements(q->'answers') option where correct_ids ? (option->>'id')),
    'correct',selected=correct_ids,'isCorrect',selected=correct_ids,'explanation',coalesce(q->>'explanation',''),'maxPoints',points,'earnedPoints',case when selected=correct_ids then points else 0 end));
  end if;
 end loop;
 score:=case when pending=0 then round(100.0*earned/maximum) else null end;passed:=case when pending=0 then score>=coalesce((a.source->>'passingPercent')::integer,70) else null end;
 insert into litakova_pilot.results(id,user_id,test_id,attempt_id,result,review)
 values(rid,u.id,a.test_id,a.id,jsonb_build_object('id',rid,'userId',u.id,'userName',u.full_name,'groupName',litakova_pilot.public_user(u)->>'groupName','testId',a.test_id,'testTitle',a.source->>'title',
  'score',score,'correct',correct,'total',count,'durationSeconds',greatest(1,least(duration,86400)),'completedAt',statement_timestamp(),'passed',passed,'examExitCount',a.exit_count,'examPinned',false,
  'gradingStatus',case when pending=0 then 'graded' else 'pending_review' end,'earnedPoints',earned,'maxPoints',maximum,'choiceTotal',choices,'pendingWritten',pending,'gradingRevision',0),review) returning * into r;
 update litakova_pilot.attempts set status='completed',revision=revision+1 where id=a.id;return r;
end $$;

create or replace function litakova_pilot.review_session(r litakova_pilot.results, viewer_id text, client text) returns jsonb
language sql stable security invoker set search_path='' as $$
 select jsonb_strip_nulls(jsonb_build_object('resultId',r.id,'serverNow',floor(extract(epoch from statement_timestamp())*1000),
  'state',case when not exists(select 1 from jsonb_array_elements(r.review) question where question->>'type'='written') then 'view' when lease.expires_at is null then 'free' when lease.reviewer_id=viewer_id and lease.client_id=client then 'owned' else 'busy' end,
  'reviewerName',u.full_name,'expiresAt',floor(extract(epoch from lease.expires_at)*1000),
  'leaseId',case when lease.reviewer_id=viewer_id and lease.client_id=client then lease.lease_id else null end))
 from (select 1) one left join litakova_pilot.review_leases lease on lease.result_id=r.id and lease.expires_at>statement_timestamp()
 left join litakova_pilot.users u on u.id=lease.reviewer_id
$$;

create or replace function litakova_pilot.route(request jsonb) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare
 method text:=request->>'method'; path text:=request->>'path'; b jsonb:=coalesce(request->'body','{}'::jsonb);
 uid text; u litakova_pilot.users; t litakova_pilot.tests; a litakova_pilot.attempts;
 d litakova_pilot.documents; r litakova_pilot.results; ch litakova_pilot.challenges;
 nonce text; salt text; token text; doc_key text; body_digest text; wanted text; device text; rid text;
 rows jsonb; changes jsonb; revisions jsonb; cursor text; v jsonb; answers jsonb; item jsonb;
 expected integer; duration integer; checkpoint jsonb; seconds integer;
 selected_test text; selected_group text; anchor_test text; target_test text; catalog_enabled boolean; catalog boolean;
 new_id text; assigned jsonb; encoded text; description text; client text; lease litakova_pilot.review_leases; earned integer; pending integer;
begin
 if request->>'action'='local-storage-authorize' then
  select s.user_id into uid from litakova_pilot.sessions s join litakova_pilot.users user_row on user_row.id=s.user_id and user_row.active where token_hash=encode(extensions.digest(coalesce(request->>'token',''),'sha256'),'hex') and expires_at>now();
  if uid is null or uid is distinct from request->>'userId' or coalesce(request->>'nonce','') !~ '^[a-f0-9]{64}$' then perform litakova_pilot.fail('FORBIDDEN','Доступ заборонено.'); end if;
  return jsonb_build_object('ok',true,'localStorageAuthorization',request->>'nonce');
 end if;
 if request->>'action' is distinct from 'api' or coalesce(method,'') not in ('GET','POST','DELETE') or coalesce(path,'') not like '/api/%' or jsonb_typeof(b) is distinct from 'object' then
  perform litakova_pilot.fail('BAD_REQUEST','Некоректний запит.'); end if;
 select assessment_test_id,assessment_group_id,settings.catalog_enabled into anchor_test,selected_group,catalog_enabled from litakova_pilot.settings;
 catalog:=catalog_enabled and coalesce(request->>'catalogProtocol'='1',false);
 selected_test:=case when catalog then null else anchor_test end;
 if method='GET' and path='/api/groups' then
  return jsonb_build_object('groups',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'revision',revision,'archived',false) order by name),'[]') from litakova_pilot.groups where selected_group is null or id=selected_group));
 end if;
 if method='POST' and path='/api/challenge' then
  wanted:=lower(trim(b->>'username'));
  if jsonb_typeof(b->'username') is distinct from 'string' or length(coalesce(wanted,'')) not between 1 and 80 or
   b ? 'groupName' and jsonb_typeof(b->'groupName') is distinct from 'string' or length(coalesce(b->>'groupName',''))>80 then
   perform litakova_pilot.fail('BAD_REQUEST','Перевірте логін та групу.'); end if;
  if (select count(*) from litakova_pilot.challenges where username=wanted and created_at>now()-interval '1 minute')>=12 then
   perform litakova_pilot.fail('AUTH_CAPACITY','Забагато спроб входу. Зачекайте хвилину.'); end if;
  select * into u from litakova_pilot.users where lower(btrim(username))=wanted and active and
   (role='instructor' and coalesce(b->>'groupName','')='' or role='cadet' and group_id in (select id from litakova_pilot.groups where lower(btrim(name))=lower(btrim(b->>'groupName'))));
  salt:=case when u.id is not null then u.password_salt else encode(substring(extensions.hmac(convert_to(wanted,'UTF8'),(select fake_salt_key from litakova_pilot.settings),'sha256') from 1 for 16),'base64') end;
  nonce:=encode(extensions.gen_random_bytes(32),'hex');
  insert into litakova_pilot.challenges(nonce,username,group_name) values(nonce,wanted,lower(btrim(coalesce(b->>'groupName',''))));
  delete from litakova_pilot.challenges where created_at<now()-interval '10 minutes';
  return jsonb_build_object('salt',salt,'nonce',nonce);
 end if;
 if method='POST' and path='/api/login' then
  select * into ch from litakova_pilot.challenges where challenges.nonce=b->>'nonce' and not used and created_at>now()-interval '5 minutes' for update;
  if not found then return jsonb_build_object('ok',false,'code','BAD_CREDENTIALS','error','Перевірте логін, пароль та групу.'); end if;
  update litakova_pilot.challenges set used=true where challenges.nonce=ch.nonce;
  select * into u from litakova_pilot.users where lower(btrim(username))=ch.username and active and
   (role='instructor' and ch.group_name='' or role='cadet' and group_id in (select id from litakova_pilot.groups where lower(btrim(name))=ch.group_name));
  if u.id is null or lower(trim(b->>'username')) is distinct from ch.username or lower(btrim(coalesce(b->>'groupName',''))) is distinct from ch.group_name or
   replace(encode(extensions.hmac(convert_to(ch.nonce,'UTF8'),decode(u.password_hash,'base64'),'sha256'),'base64'),E'\n','') is distinct from b->>'proof' then
   return jsonb_build_object('ok',false,'code','BAD_CREDENTIALS','error','Перевірте логін, пароль та групу.'); end if;
  token:=encode(extensions.gen_random_bytes(32),'hex');
  insert into litakova_pilot.sessions(token_hash,user_id) values(encode(extensions.digest(token,'sha256'),'hex'),u.id);
  return jsonb_build_object('token',token,'user',litakova_pilot.public_user(u));
 end if;
 select user_id into uid from litakova_pilot.sessions where token_hash=encode(extensions.digest(coalesce(request->>'token',''),'sha256'),'hex') and expires_at>now();
 select * into u from litakova_pilot.users where id=uid and active;
 if u.id is null then perform litakova_pilot.fail('SESSION_EXPIRED','Увійдіть у свій обліковий запис.'); end if;
 if method='POST' then perform pg_advisory_xact_lock(hashtextextended(uid,172)); end if;
 -- Catalog authoring uses the same role and cohort boundaries as delivery.
 if path like '/api/instructor/%' and u.role<>'instructor' and not (method='GET' and path ~ '^/api/instructor/results/[^/]+/review$') then perform litakova_pilot.fail('FORBIDDEN','Лише для інструктора.');end if;
 if path='/api/instructor/tests' and method='POST' or path ~ '^/api/instructor/tests/[^/]+/replace$' and method='POST' then
  if not catalog then perform litakova_pilot.fail('UPDATE_REQUIRED','Оновіть застосунок для керування тестами.');end if;
  rid:=b->>'requestId';if coalesce(rid,'')!~'^pc-test-[a-f0-9]{64}$' then perform litakova_pilot.fail('BAD_REQUEST','Некоректний ключ публікації.');end if;
  body_digest:=encode(extensions.digest((b-'requestId')::text,'sha256'),'hex');
  wanted:=case when path like '%/replace' then split_part(path,'/',5) else null end;
  select * into t from litakova_pilot.tests where creation_owner=uid and creation_request=rid;
  if found then
   if t.creation_digest<>body_digest or t.replaces_id is distinct from wanted then perform litakova_pilot.fail('REQUEST_CONFLICT','Ключ публікації використано для іншого тесту.');end if;
   return jsonb_build_object('test',litakova_pilot.test_for(t,u.role,true));
  end if;
  if wanted is not null then
   perform pg_advisory_xact_lock(hashtextextended(wanted,174));
   select * into t from litakova_pilot.tests where id=wanted and managed and not archived and not deleted for no key update;
   if not found then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест уже змінено або видалено. Оновіть каталог.');end if;
  end if;
  new_id:='test-'||gen_random_uuid();v:=litakova_pilot.normalized_test(b,new_id,uid);
  insert into litakova_pilot.tests(id,source,open,managed,creation_owner,creation_request,creation_digest,replaces_id)
   values(new_id,v,false,true,uid,rid,body_digest,wanted) returning * into t;
  if wanted is not null then
   update litakova_pilot.tests set archived=true,open=false,group_rules='{}'::jsonb,revision=revision+1 where id=wanted;
   update litakova_pilot.settings set assessment_test_id=new_id where assessment_test_id=wanted;
  end if;
  return jsonb_build_object('test',litakova_pilot.test_for(t,u.role,true));
 end if;
 if path ~ '^/api/instructor/tests/[^/]+$' and method='DELETE' then
  if not catalog then perform litakova_pilot.fail('UPDATE_REQUIRED','Оновіть застосунок для керування тестами.');end if;
  wanted:=split_part(path,'/',5);perform pg_advisory_xact_lock(hashtextextended(wanted,174));
  update litakova_pilot.tests set deleted=true,open=false,group_rules='{}'::jsonb,revision=revision+1 where id=wanted and managed and not deleted returning * into t;
  if not found and not exists(select 1 from litakova_pilot.tests where id=wanted and managed and deleted) then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест не знайдено.');end if;
  return jsonb_build_object('deleted',true,'testId',wanted);
 end if;
 if path='/api/instructor/tests/assign' and method='POST' then
  if not catalog or jsonb_typeof(b->'tests') is distinct from 'array' or jsonb_array_length(b->'tests') not between 1 and 200
   or jsonb_typeof(b->'groupIds') is distinct from 'array' or jsonb_array_length(b->'groupIds')<>1 or b->'groupIds'->>0 is distinct from selected_group
   or (select count(distinct e->>'testId') from jsonb_array_elements(b->'tests') e)<>jsonb_array_length(b->'tests') then perform litakova_pilot.fail('BAD_REQUEST','Перевірте тести й навчальні групи.');end if;
  select jsonb_build_array(name) into assigned from litakova_pilot.groups where id=selected_group;
  encoded:=replace(translate(replace(encode(convert_to(assigned::text,'UTF8'),'base64'),E'\n',''),'+/','-_'),'=','');rows:='[]';
  for item in select * from jsonb_array_elements(b->'tests') order by value->>'testId' loop
   wanted:=item->>'testId';perform pg_advisory_xact_lock(hashtextextended(wanted,174));
   select * into t from litakova_pilot.tests where id=wanted and managed and not archived and not deleted for no key update;
   if not found then perform litakova_pilot.fail('TEST_NOT_FOUND','Один із тестів уже змінено.');end if;
   if t.source->>'description' is distinct from item->>'expectedDescription' then perform litakova_pilot.fail('REVISION_CONFLICT','Призначення змінено на іншому ПК. Оновіть каталог.');end if;
   description:='[[LK-GROUPS:'||encoded||']]'||E'\n'||btrim(regexp_replace(t.source->>'description','\[\[LK-GROUPS:[A-Za-z0-9_-]+\]\][[:space:]]*','','g'));
   update litakova_pilot.tests set source=jsonb_set(source,'{description}',to_jsonb(description)),revision=revision+1 where id=wanted;
   rows:=rows||jsonb_build_array(wanted);
  end loop;
  return jsonb_build_object('assignedCount',jsonb_array_length(rows),'assignedTestIds',rows);
 end if;
 if path ~ '^/api/instructor/tests/[^/]+/access$' and method in ('GET','POST') then
  wanted:=split_part(path,'/',5);
  if method='POST' then perform pg_advisory_xact_lock(hashtextextended(wanted,174));end if;
  select * into t from litakova_pilot.tests where id=wanted and (not catalog_enabled or managed) and (catalog or id=anchor_test) and not archived and not deleted for no key update;
  if not found then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест не знайдено.');end if;
  if method='POST' then
   if not catalog or jsonb_typeof(b->'open') is distinct from 'boolean' or coalesce(b->>'scope','') not in ('all','group') then perform litakova_pilot.fail('BAD_REQUEST','Перевірте правила доступу.');end if;
   if b->>'scope'='group' and b->>'groupId' is distinct from selected_group then perform litakova_pilot.fail('FORBIDDEN','Ця група недоступна.');end if;
   if coalesce((b->>'expectedRevision')::integer,-1)<>t.revision then perform litakova_pilot.fail('REVISION_CONFLICT','Оновіть правила доступу та повторіть дію.');end if;
   if (b->>'open')::boolean and t.source->>'published'<>'true' then perform litakova_pilot.fail('TEST_CLOSED','Спочатку опублікуйте тест.');end if;
   if (b->>'open')::boolean and t.answers_released then perform litakova_pilot.fail('ANSWERS_ALREADY_RELEASED','Правильні відповіді вже відкриті. Для нового іспиту створіть оновлену версію тесту.');end if;
   update litakova_pilot.tests set open=case when b->>'scope'='all' then (b->>'open')::boolean else open end,
    group_rules=case when b->>'scope'='all' then '{}'::jsonb else group_rules||jsonb_build_object(selected_group,(b->>'open')::boolean) end,revision=revision+1 where id=wanted returning * into t;
  end if;
  return jsonb_build_object('test',litakova_pilot.test_for(t,u.role,false),'groups',(select jsonb_agg(jsonb_build_object('id',id,'name',name,'archived',false)) from litakova_pilot.groups where selected_group is null or id=selected_group));
 end if;
 if path='/api/instructor/question-bank' and method in ('GET','POST') then
  if not catalog then perform litakova_pilot.fail('UPDATE_REQUIRED','Оновіть застосунок для роботи з банком питань.');end if;
  if method='POST' then
   if jsonb_typeof(b->'category') is distinct from 'string' or length(btrim(b->>'category')) not between 1 and 80 or coalesce(b->>'difficulty','') not in ('easy','medium','hard') then perform litakova_pilot.fail('BAD_REQUEST','Перевірте категорію та складність питання.');end if;
   new_id:='bank-'||gen_random_uuid();v:=litakova_pilot.normalized_test(jsonb_build_object('title','Питання банку','description','','mode','training','published',false,'passingPercent',70,'questions',jsonb_build_array(b->'question')),new_id,uid);
   insert into litakova_pilot.question_bank(id,question,category,difficulty,created_by) values(new_id,v->'questions'->0,btrim(b->>'category'),b->>'difficulty',uid);
   return jsonb_build_object('question',(select jsonb_build_object('id',qb.id,'question',qb.question,'category',qb.category,'difficulty',qb.difficulty,'createdAt',qb.created_at,'createdByName',author.full_name) from litakova_pilot.question_bank qb join litakova_pilot.users author on author.id=qb.created_by where qb.id=new_id));
  end if;
  return jsonb_build_object('questions',(select coalesce(jsonb_agg(jsonb_build_object('id',qb.id,'question',qb.question,'category',qb.category,'difficulty',qb.difficulty,'createdAt',qb.created_at,'createdByName',author.full_name) order by qb.created_at desc,qb.id),'[]') from litakova_pilot.question_bank qb join litakova_pilot.users author on author.id=qb.created_by));
 end if;
 if path='/api/instructor/reports/results' and method='GET' then
  if not catalog then perform litakova_pilot.fail('UPDATE_REQUIRED','Оновіть застосунок для відомості каталогу.');end if;
  if coalesce(b->>'groupId','')<>'' and b->>'groupId' is distinct from selected_group then perform litakova_pilot.fail('FORBIDDEN','Ця група недоступна.');end if;
  target_test:=nullif(b->>'testId','');
  if target_test is not null and not exists(select 1 from litakova_pilot.tests where id=target_test and managed) then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест не знайдено.');end if;
  wanted:=coalesce(b->>'query','');if length(wanted)>200 then perform litakova_pilot.fail('BAD_REQUEST','Скоротіть пошук.');end if;
  return jsonb_build_object('reportProtocol',1,'attemptStatusProtocol',1,'userId',uid,'generatedAt',statement_timestamp(),'scope',coalesce((select source->>'title' from litakova_pilot.tests where id=target_test),'Усі тести'),
   'cadets',(select coalesce(jsonb_agg(litakova_pilot.public_user(c) order by c.full_name,c.id),'[]') from litakova_pilot.users c where c.role='cadet' and c.group_id=selected_group),
   'tests',(select coalesce(jsonb_agg(litakova_pilot.test_for(x,u.role,false) order by x.created_at,x.id),'[]') from litakova_pilot.tests x where x.managed and (target_test is null and not x.archived and not x.deleted or x.id=target_test)),
   'attempts',(select coalesce(jsonb_agg(jsonb_build_object('userId',x.user_id,'testId',x.test_id,'status',case when x.mode='exam' and x.deadline<=statement_timestamp() then 'expired' else 'active' end)),'[]') from litakova_pilot.attempts x where x.status='active' and litakova_pilot.result_in_scope(x.user_id,x.test_id,target_test,selected_group)),
   'results',(select coalesce(jsonb_agg(x.result order by x.created_at,x.id),'[]') from litakova_pilot.results x where litakova_pilot.result_in_scope(x.user_id,x.test_id,target_test,selected_group) and (wanted='' or position(lower(wanted) in lower(concat_ws(' ',x.result->>'userName',x.result->>'testTitle',x.result->>'groupName')))>0)));
 end if;
 if path ~ '^/api/instructor/results/[^/]+/(review-session|grade)$' and method in ('GET','POST') then
  wanted:=split_part(path,'/',5);
  select * into r from litakova_pilot.results where id=wanted and litakova_pilot.result_in_scope(user_id,test_id,selected_test,selected_group) for update;
  if not found then perform litakova_pilot.fail('NOT_FOUND','Роботу не знайдено.');end if;
  if path like '%/review-session' then
   client:=b->>'clientId';if coalesce(client,'')!~'^[A-Za-z0-9_-]{8,100}$' then perform litakova_pilot.fail('BAD_REQUEST','Некоректний ключ перевірки.');end if;
   if method='POST' and coalesce(b->>'action','') not in ('open','renew','release') then perform litakova_pilot.fail('BAD_REQUEST','Некоректна дія перевірки.');end if;
   select * into lease from litakova_pilot.review_leases where result_id=r.id for update;
   if method='POST' and b->>'action'='release' then
    delete from litakova_pilot.review_leases where result_id=r.id and reviewer_id=uid and client_id=client and lease_id=b->>'leaseId';
   elsif method='POST' and b->>'action'='renew' then
    if lease.reviewer_id is distinct from uid or lease.client_id is distinct from client or lease.lease_id is distinct from b->>'leaseId' or lease.expires_at<=statement_timestamp() then perform litakova_pilot.fail('REVIEW_LEASE_EXPIRED','Почніть перевірку знову. Чернетку збережено.');end if;
    update litakova_pilot.review_leases set expires_at=statement_timestamp()+interval '120 seconds' where result_id=r.id;
   elsif method='POST' and b->>'action'='open' and exists(select 1 from jsonb_array_elements(r.review) question where question->>'type'='written') and (lease.result_id is null or lease.expires_at<=statement_timestamp() or lease.reviewer_id=uid and lease.client_id=client) then
    insert into litakova_pilot.review_leases(result_id,reviewer_id,client_id,lease_id,expires_at) values(r.id,uid,client,coalesce(case when lease.reviewer_id=uid and lease.client_id=client then lease.lease_id else null end,gen_random_uuid()::text),statement_timestamp()+interval '120 seconds')
     on conflict(result_id) do update set reviewer_id=excluded.reviewer_id,client_id=excluded.client_id,lease_id=excluded.lease_id,expires_at=excluded.expires_at;
   end if;
   return litakova_pilot.review_reply(r,u.role)||jsonb_build_object('reviewSession',litakova_pilot.review_session(r,uid,client));
  end if;
  if method<>'POST' then perform litakova_pilot.fail('NOT_FOUND','Дію не знайдено.');end if;
  rid:=b->>'requestId';body_digest:=encode(extensions.digest((b-'reviewLease')::text,'sha256'),'hex');
  if coalesce(rid,'')!~'^[A-Za-z0-9_-]{8,100}$' then perform litakova_pilot.fail('BAD_REQUEST','Некоректний ключ збереження оцінок.');end if;
  if r.grading_request=rid and r.grading_owner=uid then
   if r.grading_digest<>body_digest then perform litakova_pilot.fail('REQUEST_CONFLICT','Ключ запиту використано для інших оцінок.');end if;
   return litakova_pilot.review_reply(r,u.role);
  end if;
  select * into lease from litakova_pilot.review_leases where result_id=r.id;
  if lease.reviewer_id is distinct from uid or lease.client_id is distinct from b->'reviewLease'->>'clientId' or lease.lease_id is distinct from b->'reviewLease'->>'leaseId' or lease.expires_at<=statement_timestamp() then perform litakova_pilot.fail('REVIEW_LEASE_EXPIRED','Почніть перевірку знову. Чернетку збережено.');end if;
  if coalesce((b->>'expectedRevision')::integer,-1)<>coalesce((r.result->>'gradingRevision')::integer,0) then perform litakova_pilot.fail('REVISION_CONFLICT','Оцінки вже змінено. Завантажте збережену версію.');end if;
  if jsonb_typeof(b->'grades') is distinct from 'array' or jsonb_array_length(b->'grades') not between 1 and 200 or (select count(distinct e->>'questionId') from jsonb_array_elements(b->'grades') e)<>jsonb_array_length(b->'grades') then perform litakova_pilot.fail('BAD_REQUEST','Некоректний набір оцінок.');end if;
  for item in select * from jsonb_array_elements(b->'grades') loop
   select value into v from jsonb_array_elements(r.review) where value->>'type'='written' and value->>'questionId'=item->>'questionId';
   if not found or jsonb_typeof(item->'points') is distinct from 'number' or coalesce(item->>'points','')!~'^[0-9]{1,3}$' or (item->>'points')::integer>(v->>'maxPoints')::integer or jsonb_typeof(item->'comment') is distinct from 'string' or length(item->>'comment')>1000 then perform litakova_pilot.fail('BAD_REQUEST','Перевірте бали та коментарі до письмових питань.');end if;
  end loop;
  rows:='[]';
  for item in select * from jsonb_array_elements(r.review) loop
   select value into v from jsonb_array_elements(b->'grades') where value->>'questionId'=item->>'questionId';
   if found then item:=item||jsonb_build_object('points',(v->>'points')::integer,'earnedPoints',(v->>'points')::integer,'comment',v->>'comment','gradedBy',u.full_name);end if;
   rows:=rows||jsonb_build_array(item);
  end loop;
  select coalesce(sum((e->>'earnedPoints')::integer),0),count(*) filter(where e->>'type'='written' and e->>'points' is null) into earned,pending from jsonb_array_elements(rows) e;
  select * into a from litakova_pilot.attempts where id=r.attempt_id;
  expected:=(r.result->>'gradingRevision')::integer+1;duration:=case when pending=0 then round(100.0*earned/(r.result->>'maxPoints')::integer) else null end;
  v:=r.result||jsonb_build_object('earnedPoints',earned,'score',duration,'passed',case when pending=0 then duration>=(a.source->>'passingPercent')::integer else null end,
   'gradingStatus',case when pending=0 then 'graded' else 'pending_review' end,'pendingWritten',pending,'gradingRevision',expected,'gradedAt',statement_timestamp());
  update litakova_pilot.results set result=v,review=rows,grading_request=rid,grading_digest=body_digest,grading_owner=uid where id=r.id returning * into r;
  delete from litakova_pilot.review_leases where result_id=r.id;
  return litakova_pilot.review_reply(r,u.role);
 end if;

 if path='/api/local-storage/key' and method='GET' then return jsonb_build_object('localStorageProtocol',2,'userId',uid,'key',u.vault_key); end if;
 if path='/api/logout' and method='POST' then
  delete from litakova_pilot.sessions where token_hash=encode(extensions.digest(request->>'token','sha256'),'hex');return '{}'; end if;
 if path='/api/assessment/report' and method='GET' then
  if u.role<>'instructor' then perform litakova_pilot.fail('FORBIDDEN','Відомість доступна лише інструктору.');end if;
  target_test:=coalesce(nullif(b->>'testId',''),anchor_test);
  if not catalog and target_test is distinct from anchor_test then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест недоступний.');end if;
  select * into t from litakova_pilot.tests where id=target_test and (not catalog_enabled or managed);
  if not found then perform litakova_pilot.fail('NOT_FOUND','Іспит ще не налаштовано.');end if;
  return jsonb_build_object('reportProtocol',1,'attemptStatusProtocol',1,'userId',uid,'generatedAt',statement_timestamp(),
   'scope',t.source->>'title','test',litakova_pilot.test_for(t,u.role,false),
   'cadets',(select coalesce(jsonb_agg(litakova_pilot.public_user(c) order by c.full_name,c.id),'[]') from litakova_pilot.users c where c.role='cadet' and c.group_id=selected_group),
   'attempts',(select coalesce(jsonb_agg(jsonb_build_object('userId',attempt.user_id,'testId',attempt.test_id,
    'status',case when attempt.deadline<=statement_timestamp() then 'expired' else 'active' end) order by attempt.user_id),'[]')
    from litakova_pilot.attempts attempt join litakova_pilot.users member on member.id=attempt.user_id
    where attempt.test_id=target_test and attempt.status='active' and member.role='cadet' and member.group_id=selected_group),
   'results',(select coalesce(jsonb_agg(result order by created_at,id),'[]') from litakova_pilot.results where litakova_pilot.result_in_scope(user_id,test_id,target_test,selected_group)));
 end if;
 if path='/api/assessment/answers/release' and method='POST' then
  if u.role<>'instructor' then perform litakova_pilot.fail('FORBIDDEN','Правильні відповіді відкриває інструктор.');end if;
  target_test:=b->>'testId';
  if target_test is null or not catalog and target_test is distinct from anchor_test or not exists(select 1 from litakova_pilot.tests where id=target_test and (not catalog_enabled or managed) and source->>'mode'='exam') then perform litakova_pilot.fail('TEST_NOT_FOUND','Іспит недоступний.');end if;
  -- Serialize admission and publication. A start cannot slip between the
  -- active-attempt check and closing admission to the exam.
  perform pg_advisory_xact_lock(hashtextextended(target_test,174));
  select * into t from litakova_pilot.tests where id=target_test for no key update;
  if t.answers_released then return jsonb_build_object('released',true,'test',litakova_pilot.test_for(t,u.role,false));end if;
  if coalesce((b->>'expectedRevision')::integer,-1)<>t.revision then perform litakova_pilot.fail('REVISION_CONFLICT','Оновіть дані іспиту та повторіть дію.');end if;
  if exists(select 1 from litakova_pilot.attempts where test_id=target_test and status='active' and deadline>statement_timestamp()) then
   perform litakova_pilot.fail('ACTIVE_EXAMS','Ще є незавершені спроби. Дочекайтеся завершення іспиту.');end if;
  -- Expired attempts are graded from their committed checkpoints, never from
  -- a teacher-supplied answer payload or before their server deadline.
  for a in select * from litakova_pilot.attempts where test_id=target_test and status='active' and deadline<=statement_timestamp() order by id for update loop
   perform litakova_pilot.finalize(a,(a.source->>'durationMinutes')::integer*60);
  end loop;
  update litakova_pilot.tests set open=false,group_rules='{}'::jsonb,answers_released=true,answers_released_at=statement_timestamp(),revision=revision+1 where id=target_test returning * into t;
  return jsonb_build_object('released',true,'test',litakova_pilot.test_for(t,u.role,false));
 end if;
 if path='/api/workspace' and method='GET' then
  revisions:=jsonb_build_object('groups',md5(coalesce((select jsonb_agg(jsonb_build_array(g.id,g.name,g.revision) order by g.id)::text from litakova_pilot.groups g where selected_group is null or g.id=selected_group),'[]')),
   'cadets',case when u.role='instructor' then md5(coalesce((select jsonb_agg(jsonb_build_array(c.id,c.username,c.full_name,c.group_id,c.active) order by c.id)::text from litakova_pilot.users c where c.role='cadet' and (selected_group is null or c.group_id=selected_group)),'[]')) else 'own' end,
   'tests','catalog-1:'||coalesce(selected_test,'all')||':'||coalesce((select md5(jsonb_agg(jsonb_build_array(test_row.id,test_row.revision) order by test_row.id)::text) from litakova_pilot.tests test_row where litakova_pilot.catalog_visible(test_row,u,selected_test,selected_group)),'empty')||':'||case when u.role='instructor' then (select count(*)::text from litakova_pilot.attempts where status='active' and deadline>statement_timestamp() and (selected_test is null or test_id=selected_test)) else '0' end,
   'results',coalesce(selected_test,'all')||':'||(select count(*)::text||':'||coalesce(sum((result->>'gradingRevision')::integer),0)::text from litakova_pilot.results where (u.role='instructor' or user_id=uid) and litakova_pilot.result_in_scope(user_id,test_id,selected_test,selected_group)));
  changes:='{}';
  if b->'known'->>'groups' is distinct from revisions->>'groups' then changes:=changes||jsonb_build_object('groups',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'revision',revision,'archived',false)),'[]') from litakova_pilot.groups where selected_group is null or id=selected_group));end if;
  if b->'known'->>'tests' is distinct from revisions->>'tests' then changes:=changes||jsonb_build_object('tests',(select coalesce(jsonb_agg(litakova_pilot.test_for(test_row,u.role,false) order by test_row.created_at,test_row.id),'[]') from litakova_pilot.tests test_row where litakova_pilot.catalog_visible(test_row,u,selected_test,selected_group)));end if;
  if b->'known'->>'results' is distinct from revisions->>'results' then changes:=changes||jsonb_build_object('results',(select coalesce(jsonb_agg(result order by created_at desc),'[]') from litakova_pilot.results where (u.role='instructor' or user_id=uid) and litakova_pilot.result_in_scope(user_id,test_id,selected_test,selected_group)));end if;
  if u.role='instructor' and b->'known'->>'cadets' is distinct from revisions->>'cadets' then changes:=changes||jsonb_build_object('cadets',(select coalesce(jsonb_agg(litakova_pilot.public_user(x)),'[]') from litakova_pilot.users x where role='cadet' and (selected_group is null or x.group_id=selected_group)));end if;
  return jsonb_build_object('workspaceProtocol',1,'user',litakova_pilot.public_user(u),'changes',changes,'revisions',revisions,'snapshotStable',true,
   'resultTotal',(select count(*) from litakova_pilot.results where (u.role='instructor' or user_id=uid) and litakova_pilot.result_in_scope(user_id,test_id,selected_test,selected_group)),'resultScope','all','examRecoveries','[]'::jsonb,
   'capabilities',jsonb_build_object('catalogManagement',catalog,'singleAssessment',not catalog and selected_test is not null,'writtenTests',catalog,'chunkedTests',catalog,'bulkAssignment',catalog,'reviewPresence',catalog,'fastTestStart',true,'singleAttempt',true,'multipleChoice',true,'examResume',true,'privateLocalStorage',true,'trainingResume',true,'testAccess',true,'pcAccountSync',true,'conditionalWorkspace',true));
 end if;
 if path='/api/account-state' and method='GET' then
  select coalesce(sum(revision),0)::text into cursor from litakova_pilot.documents where user_id=uid;
  return jsonb_build_object('accountSyncProtocol',1,'userId',uid,'cursor',cursor,'stable',true,'unchanged',coalesce(b->>'known','')=cursor,
   'documents',(select coalesce(jsonb_agg(litakova_pilot.doc(document_row)-'value'),'[]') from litakova_pilot.documents document_row where user_id=uid));
 end if;
 if path='/api/account-state/document' and method in ('GET','POST') then
  doc_key:=b->>'key';
  if jsonb_typeof(b->'key') is distinct from 'string' or length(coalesce(doc_key,'')) not between 1 and 80 then
   perform litakova_pilot.fail('BAD_REQUEST','Вкажіть коректний ключ чернетки.');end if;
  if not coalesce((u.role='cadet' and doc_key='training' or u.role='instructor' and (doc_key='test-draft' or catalog and doc_key ~ '^grading:[A-Za-z0-9_-]{1,100}$' and exists(select 1 from litakova_pilot.results gr where gr.id=substring(doc_key from 9) and litakova_pilot.result_in_scope(gr.user_id,gr.test_id,selected_test,selected_group)))),false) then perform litakova_pilot.fail('FORBIDDEN','Ця чернетка недоступна.');end if;
  select * into d from litakova_pilot.documents where user_id=uid and documents.key=doc_key for update;
  if method='POST' then
   if not (b ? 'value') or jsonb_typeof(b->'value') not in ('object','null') or length((b->'value')::text)>2000000 or coalesce(b->>'requestId','')!~'^[A-Za-z0-9_-]{8,100}$' then perform litakova_pilot.fail('BAD_REQUEST','Некоректна чернетка.');end if;
   body_digest:=encode(extensions.digest((b->'value')::text,'sha256'),'hex');
   if d.request_id=b->>'requestId' then
    if d.digest<>body_digest then perform litakova_pilot.fail('REQUEST_CONFLICT','Ключ запиту використано для інших даних.');end if;
   else
    if coalesce((b->>'expectedRevision')::integer,-1)<>coalesce(d.revision,0) then perform litakova_pilot.fail('REVISION_CONFLICT','На іншому ПК вже є новіша чернетка.');end if;
    if doc_key='training' and b->'value'<>'null'::jsonb then
     v:=b->'value';select * into a from litakova_pilot.attempts where id=v->>'submissionId' and user_id=uid and test_id=v->'test'->>'id' and mode='training' and status='active';
     if not found or a.permit_hash is distinct from encode(extensions.digest(coalesce(v->>'startPermit',''),'sha256'),'hex') then perform litakova_pilot.fail('INVALID_START_PERMIT','Спочатку почніть тренування.');end if;
     perform litakova_pilot.check_answers(a.source,coalesce(v->'answers','{}'));
    end if;
    insert into litakova_pilot.documents(user_id,key,revision,value,request_id,digest)
     values(uid,doc_key,coalesce(d.revision,0)+1,b->'value',b->>'requestId',body_digest)
     on conflict(user_id,key) do update set revision=excluded.revision,value=excluded.value,request_id=excluded.request_id,digest=excluded.digest,updated_at=now() returning * into d;
   end if;
  end if;
  return jsonb_build_object('accountSyncProtocol',1,'userId',uid,'document',case when d.user_id is null then jsonb_build_object('key',doc_key,'revision',0,'value',null) else litakova_pilot.doc(d) end);
 end if;
 if path ~ '^/api/tests/[^/]+(/start)?$' and method in ('GET','POST') then
  wanted:=split_part(path,'/',4);
  select * into t from litakova_pilot.tests test_row where id=wanted and
   (litakova_pilot.catalog_visible(test_row,u,selected_test,selected_group)
    or u.role='instructor' and (not catalog_enabled or managed) and (catalog or id=anchor_test)
    or exists(select 1 from litakova_pilot.attempts own where own.test_id=test_row.id and own.user_id=uid and own.status='active'));
  if not found then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест недоступний.');end if;
  if method='GET' then return jsonb_build_object('test',litakova_pilot.test_for(t,u.role,true));end if;
  if u.role<>'cadet' or path not like '%/start' or t.source->>'mode'<>'training' then perform litakova_pilot.fail('FORBIDDEN','Дію заборонено.');end if;
  perform pg_advisory_xact_lock(hashtextextended(t.id,174));
  select * into t from litakova_pilot.tests where id=wanted;
  rid:=b->>'submissionId';if coalesce(rid,'')!~'^[A-Za-z0-9_-]{8,100}$' then perform litakova_pilot.fail('BAD_REQUEST','Некоректний ключ спроби.');end if;
  select * into a from litakova_pilot.attempts where user_id=uid and test_id=t.id for update;
  if a.status='completed' then perform litakova_pilot.fail('ALREADY_COMPLETED','Тест уже завершено.');end if;
  if a.id is not null then
   if a.id<>rid then perform litakova_pilot.fail('ATTEMPT_EXISTS','На іншому ПК вже почато цю спробу.');end if;
   -- A lost start acknowledgement can be retried with the SAME submission id.
   token:=a.id||'.'||encode(extensions.hmac(convert_to(a.id,'UTF8'),(select fake_salt_key from litakova_pilot.settings),'sha256'),'hex');
  else
   if not litakova_pilot.catalog_visible(t,u,selected_test,selected_group) then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест недоступний.');end if;
   if not (litakova_pilot.test_for(t,'cadet',false)->'access'->>'open')::boolean then perform litakova_pilot.fail('TEST_CLOSED','Дочекайтеся відкриття тесту інструктором.');end if;
   token:=rid||'.'||encode(extensions.hmac(convert_to(rid,'UTF8'),(select fake_salt_key from litakova_pilot.settings),'sha256'),'hex');
   insert into litakova_pilot.attempts(id,user_id,test_id,source,visible_test,mode,permit_hash)
    values(rid,uid,t.id,t.source,litakova_pilot.test_for(t,u.role,true),'training',encode(extensions.digest(token,'sha256'),'hex')) returning * into a;
  end if;
  if b ? 'startPermit' and b->>'startPermit' is distinct from token then perform litakova_pilot.fail('INVALID_START_PERMIT','Не вдалося підтвердити спробу.');end if;
  return jsonb_build_object('test',a.visible_test,'submissionId',a.id,'startPermit',token,'trainingResumeProtocol',1);
 end if;
 if path='/api/results' and method='POST' then
  if u.role<>'cadet' then perform litakova_pilot.fail('FORBIDDEN','Лише для курсанта.');end if;
  select * into a from litakova_pilot.attempts where id=b->>'submissionId' and user_id=uid and test_id=b->>'testId' and mode='training' for update;
  if not found or a.permit_hash is distinct from encode(extensions.digest(coalesce(b->>'startPermit',''),'sha256'),'hex') then perform litakova_pilot.fail('INVALID_START_PERMIT','Спочатку почніть тренування.');end if;
  if a.status='completed' then select * into r from litakova_pilot.results where attempt_id=a.id;
  else
   if jsonb_typeof(b->'answers') is distinct from 'array' or jsonb_array_length(b->'answers')<>jsonb_array_length(a.source->'questions') or
    (select count(distinct answer_item->>'questionId') from jsonb_array_elements(b->'answers') answer_item)<>jsonb_array_length(b->'answers') then perform litakova_pilot.fail('BAD_REQUEST','Некоректний набір відповідей.');end if;
   select jsonb_object_agg(answer_item->>'questionId',coalesce(answer_item->'text',answer_item->'answerIds',answer_item->'answerId','"0"'::jsonb)) into answers from jsonb_array_elements(b->'answers') answer_item;
   a.answers:=litakova_pilot.check_answers(a.source,answers);
   update litakova_pilot.attempts set answers=a.answers where id=a.id;
   r:=litakova_pilot.finalize(a,coalesce((b->>'durationSeconds')::integer,1));
  end if;
  return litakova_pilot.review_reply(r,u.role)||jsonb_build_object('tableSynced',true);
 end if;
 if path ~ '^/api/exam-session(/(start|claim|save|finish|release))?$' then
  if u.role<>'cadet' then perform litakova_pilot.fail('FORBIDDEN','Лише для курсанта.');end if;
  if method='GET' and path='/api/exam-session' then
   select * into a from litakova_pilot.attempts where user_id=uid and mode='exam' and (not catalog and (selected_test is null or test_id=selected_test or status='active') or catalog and (status='active' or id=b->>'knownSubmissionId')) order by started_at desc,id desc limit 1;
   return litakova_pilot.exam_reply(a,uid);
  end if;
  if method<>'POST' then perform litakova_pilot.fail('NOT_FOUND','Дію не знайдено.');end if;
  device:=b->>'deviceId';rid:=b->>'requestId';
  if coalesce(device,'')!~'^[A-Za-z0-9_-]{8,100}$' or coalesce(rid,'')!~'^[A-Za-z0-9_-]{8,100}$' then perform litakova_pilot.fail('BAD_REQUEST','Некоректний ключ пристрою або запиту.');end if;
  if path='/api/exam-session/start' then
   if not exists(select 1 from litakova_pilot.tests tt where tt.id=b->>'testId' and tt.source->>'mode'='exam' and litakova_pilot.catalog_visible(tt,u,selected_test,selected_group)) then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест недоступний для вашої групи.');end if;
   perform pg_advisory_xact_lock(hashtextextended(b->>'testId',174));
   select * into a from litakova_pilot.attempts where user_id=uid and mode='exam' and status='active' for update;
   if a.id is not null and a.test_id is distinct from b->>'testId' then perform litakova_pilot.fail('ACTIVE_EXAM','Спочатку завершіть уже розпочатий іспит.');end if;
   if a.id is null then
    select * into t from litakova_pilot.tests where id=b->>'testId' and source->>'mode'='exam' and source->>'published'='true';
    if not found or not litakova_pilot.catalog_visible(t,u,selected_test,selected_group) then perform litakova_pilot.fail('TEST_NOT_FOUND','Іспит недоступний.');end if;
    if t.answers_released or not (litakova_pilot.test_for(t,'cadet',false)->'access'->>'open')::boolean then perform litakova_pilot.fail('TEST_CLOSED','Дочекайтеся відкриття іспиту.');end if;
    if exists(select 1 from litakova_pilot.results where user_id=uid and test_id=t.id) then perform litakova_pilot.fail('ALREADY_COMPLETED','Іспит уже завершено.');end if;
    insert into litakova_pilot.attempts(id,user_id,test_id,source,visible_test,mode,owner_id,claim_id,deadline)
     values('exam-'||gen_random_uuid(),uid,t.id,t.source,litakova_pilot.shuffle_test(litakova_pilot.test_for(t,u.role,true)),'exam',device,rid,now()+make_interval(mins=>(t.source->>'durationMinutes')::integer)) returning * into a;
   end if;
  else
   select * into a from litakova_pilot.attempts where id=b->>'submissionId' and user_id=uid and mode='exam' for update;
   if a.id is null then perform litakova_pilot.fail('EXAM_REPLACED','Спробу вже змінено.');end if;
   if a.status='completed' then return litakova_pilot.exam_reply(a,uid);end if;
   if path='/api/exam-session/claim' then
    if a.owner_id=device and a.claim_id=rid then return litakova_pilot.exam_reply(a,uid);end if;
    if coalesce((b->>'fence')::integer,-1)<>a.fence then perform litakova_pilot.fail('EXAM_TAKEN','Іспит уже продовжили на іншому ПК.');end if;
    a.owner_id:=device;a.fence:=a.fence+1;a.claim_id:=rid;a.revision:=a.revision+1;
   else
    checkpoint:=b->'checkpoint';body_digest:=encode(extensions.digest(jsonb_build_object('action',path,'checkpoint',checkpoint)::text,'sha256'),'hex');
    if a.last_request=rid and a.last_device=device then
     if a.last_digest<>body_digest then perform litakova_pilot.fail('REQUEST_CONFLICT','Ключ запиту використано для інших відповідей.');end if;
     return litakova_pilot.exam_reply(a,uid);
    end if;
    if a.owner_id<>device or coalesce((b->>'fence')::integer,-1)<>a.fence then perform litakova_pilot.fail('EXAM_TAKEN','Редагування продовжено на іншому ПК.');end if;
    if a.deadline>now() then
     if coalesce((b->>'expectedRevision')::integer,-1)<>a.revision then perform litakova_pilot.fail('REVISION_CONFLICT','На сервері вже є новіша версія спроби.');end if;
     a.answers:=litakova_pilot.check_answers(a.source,checkpoint->'answers');
     expected:=(checkpoint->>'index')::integer;
     if expected is null or expected<0 or expected>=jsonb_array_length(a.source->'questions') then perform litakova_pilot.fail('BAD_REQUEST','Некоректний номер питання.');end if;
     a.question_index:=expected;a.exit_count:=greatest(a.exit_count,least(10000,coalesce((checkpoint->>'exitCount')::integer,0)));
     a.last_request:=rid;a.last_digest:=body_digest;a.last_device:=device;a.revision:=a.revision+1;
     if path='/api/exam-session/release' then a.owner_id:='';a.fence:=a.fence+1;end if;
    end if;
   end if;
   update litakova_pilot.attempts set owner_id=a.owner_id,fence=a.fence,claim_id=a.claim_id,revision=a.revision,
    answers=a.answers,question_index=a.question_index,exit_count=a.exit_count,last_request=a.last_request,last_digest=a.last_digest,last_device=a.last_device where id=a.id;
  end if;
  if path='/api/exam-session/finish' or a.deadline<=now() then
   seconds:=greatest(1,ceil(extract(epoch from least(now(),a.deadline)-a.started_at))::integer);
   r:=litakova_pilot.finalize(a,seconds);select * into a from litakova_pilot.attempts where id=a.id;
  end if;
  return litakova_pilot.exam_reply(a,uid);
 end if;
 if path ~ '^/api/(instructor/)?results/[^/]+/review$' and method='GET' then
  wanted:=case when path like '/api/instructor/%' then split_part(path,'/',5) else split_part(path,'/',4) end;
  select * into r from litakova_pilot.results where id=wanted and (u.role='instructor' or user_id=uid);
  if not found then perform litakova_pilot.fail('NOT_FOUND','Роботу не знайдено.');end if;
  return litakova_pilot.review_reply(r,u.role);
 end if;
 if path='/api/instructor/reviews' and method='GET' and u.role='instructor' then
  cursor:=(select count(*)::text||':'||coalesce(sum((result->>'gradingRevision')::integer),0)::text from litakova_pilot.results where litakova_pilot.result_in_scope(user_id,test_id,selected_test,selected_group));
  return jsonb_build_object('reviewQueueProtocol',2,'unchanged',false,'resultsRevision',cursor,'serverNow',floor(extract(epoch from statement_timestamp())*1000),
   'results',(select coalesce(jsonb_agg(rr.result||jsonb_build_object('reviewPresence',litakova_pilot.review_session(rr,uid,'')) order by rr.created_at,rr.id),'[]') from litakova_pilot.results rr where rr.result->>'gradingStatus'='pending_review' and litakova_pilot.result_in_scope(rr.user_id,rr.test_id,selected_test,selected_group)),
   'recoveries','[]'::jsonb);
 end if;
 if path='/api/instructor/exam-recoveries' and method='GET' and u.role='instructor' then return jsonb_build_object('recoveries','[]'::jsonb);end if;
 perform litakova_pilot.fail('PILOT_SCOPE','Ця дія поки недоступна у застосунку.');
 return null;
end $$;

revoke all on all functions in schema litakova_pilot from public,anon,authenticated;
grant execute on all functions in schema litakova_pilot to service_role;

-- Activate only the real assessment. The seven synthetic catalogs stay hidden.
update litakova_pilot.tests t set managed=true,
 source=jsonb_set(jsonb_set(source,'{title}',to_jsonb(regexp_replace(source->>'title','^Пробний[[:space:]]+іспит','Іспит','i'))),'{description}',to_jsonb(regexp_replace(regexp_replace(coalesce(source->>'description',''),'Пробний[[:space:]]+іспит','Іспит','gi'),'Пробне[[:space:]]+тестування','Тестування','gi'))),revision=revision+1
where t.id=(select assessment_test_id from litakova_pilot.settings) and (not t.managed or source->>'title' ~* '^Пробний[[:space:]]+іспит');
update litakova_pilot.users set full_name='Розробник' where username='pilot-instructor' and role='instructor' and full_name='Розробник · Пілот';
update litakova_pilot.settings set catalog_enabled=true where not catalog_enabled;
