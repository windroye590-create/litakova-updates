-- Pilot schema. Synthetic seed data is separate from an explicitly authorized
-- private account import; credentials must never be checked into source control.
-- Requests execute as service_role through the Edge Function; anon cannot call
-- this RPC or access the private schema. App sessions are checked in the router.
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
grant usage on schema extensions to service_role;
create schema if not exists litakova_pilot;
revoke all on schema litakova_pilot from public, anon, authenticated;
grant usage on schema litakova_pilot to service_role;
alter default privileges in schema litakova_pilot revoke execute on functions from public;

create table litakova_pilot.groups (
 id text primary key, name text unique not null, revision integer not null default 1
);
create table litakova_pilot.users (
 id text primary key, username text unique not null, full_name text not null,
 role text not null check (role in ('cadet','instructor')),
 group_id text references litakova_pilot.groups(id),
 password_salt text not null, password_hash text not null,
 vault_key text not null default encode(extensions.gen_random_bytes(32),'hex'),
 active boolean not null default true, created_at timestamptz not null default now()
);
create unique index users_username_folded_uidx on litakova_pilot.users(lower(btrim(username)));
create unique index groups_name_folded_uidx on litakova_pilot.groups(lower(btrim(name)));
create index users_group_id_idx on litakova_pilot.users(group_id);
create table litakova_pilot.challenges (
 nonce text primary key, username text not null, group_name text not null,
 created_at timestamptz not null default now(), used boolean not null default false
);
create index challenges_identity_created_idx on litakova_pilot.challenges(username,created_at);
create table litakova_pilot.sessions (
 token_hash text primary key, user_id text not null references litakova_pilot.users(id),
 expires_at timestamptz not null default (now()+interval '24 hours')
);
create index sessions_user_idx on litakova_pilot.sessions(user_id);
create table litakova_pilot.tests (
 id text primary key, source jsonb not null, open boolean not null default true,
 answers_released boolean not null default false, answers_released_at timestamptz,
 revision integer not null default 1, created_at timestamptz not null default now(),
 check (source->>'mode' in ('training','exam')),
 check (jsonb_array_length(source->'questions') between 1 and 200)
);
create table litakova_pilot.attempts (
 id text primary key, user_id text not null references litakova_pilot.users(id),
 test_id text not null references litakova_pilot.tests(id), source jsonb not null,
 visible_test jsonb not null, mode text not null check(mode in ('training','exam')),
 permit_hash text, status text not null default 'active' check(status in ('active','completed')),
 owner_id text not null default '', fence integer not null default 1,
 revision integer not null default 1, claim_id text not null default '',
 started_at timestamptz not null default now(), deadline timestamptz,
 answers jsonb not null default '{}', question_index integer not null default 0,
 exit_count integer not null default 0, last_request text, last_digest text,
 last_device text, unique (user_id,test_id)
);
create unique index attempts_one_active_exam_idx on litakova_pilot.attempts(user_id)
 where mode='exam' and status='active';
create index attempts_test_idx on litakova_pilot.attempts(test_id);
create table litakova_pilot.results (
 id text primary key, user_id text not null references litakova_pilot.users(id),
 test_id text not null references litakova_pilot.tests(id),
 attempt_id text not null unique references litakova_pilot.attempts(id),
 result jsonb not null, review jsonb not null,
 created_at timestamptz not null default now(), unique(user_id,test_id)
);
create index results_user_created_idx on litakova_pilot.results(user_id,created_at desc);
create index results_test_idx on litakova_pilot.results(test_id);
create table litakova_pilot.documents (
 user_id text not null references litakova_pilot.users(id), key text not null,
 revision integer not null default 1, value jsonb not null,
 updated_at timestamptz not null default now(), request_id text not null,
 digest text not null, primary key(user_id,key)
);
create table litakova_pilot.settings (
 id boolean primary key default true check(id),
 fake_salt_key bytea not null default extensions.gen_random_bytes(32),
 assessment_test_id text references litakova_pilot.tests(id),
 assessment_group_id text references litakova_pilot.groups(id),
 check ((assessment_test_id is null)=(assessment_group_id is null))
);
create index settings_assessment_test_idx on litakova_pilot.settings(assessment_test_id);
create index settings_assessment_group_idx on litakova_pilot.settings(assessment_group_id);
insert into litakova_pilot.settings(id) values(true);

alter table litakova_pilot.groups enable row level security;
alter table litakova_pilot.users enable row level security;
alter table litakova_pilot.challenges enable row level security;
alter table litakova_pilot.sessions enable row level security;
alter table litakova_pilot.tests enable row level security;
alter table litakova_pilot.attempts enable row level security;
alter table litakova_pilot.results enable row level security;
alter table litakova_pilot.documents enable row level security;
alter table litakova_pilot.settings enable row level security;
revoke all on all tables in schema litakova_pilot from public,anon,authenticated;
grant select,insert,update,delete on all tables in schema litakova_pilot to service_role;

create function litakova_pilot.fail(code text, message text) returns void
language plpgsql security invoker set search_path='' as $$
begin raise exception using errcode='P0001',message=code,detail=message; end $$;

create function litakova_pilot.public_user(u litakova_pilot.users) returns jsonb
language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('id',u.id,'username',u.username,'fullName',u.full_name,
 'role',u.role,'groupName',coalesce(g.name,''),'active',u.active,'createdAt',u.created_at)
 from (select 1) x left join litakova_pilot.groups g on g.id=u.group_id
$$;
create function litakova_pilot.safe_test(source jsonb) returns jsonb
language sql immutable security invoker set search_path='' as $$
 select (source-'questions') || jsonb_build_object('questions',
 (select jsonb_agg((q-'answers'-'explanation'-'rubric')||jsonb_build_object('answers',
   (select coalesce(jsonb_agg(a-'isCorrect' order by ai),'[]') from jsonb_array_elements(q->'answers') with ordinality as aa(a,ai))) order by qi)
 from jsonb_array_elements(source->'questions') with ordinality as qq(q,qi)))
$$;
create function litakova_pilot.test_for(t litakova_pilot.tests, role text, full_test boolean) returns jsonb
language sql stable security invoker set search_path='' as $$
 select (case when full_test then case when role='instructor' then t.source else litakova_pilot.safe_test(t.source) end else t.source-'questions' end)
 || jsonb_build_object('id',t.id,'questionCount',jsonb_array_length(t.source->'questions'),
 'answersReleased',t.answers_released,'answersReleasedAt',t.answers_released_at,
 'activeAttempts',case when role='instructor' then (select count(*) from litakova_pilot.attempts a where a.test_id=t.id and a.status='active' and a.deadline>statement_timestamp()) else null end,
 'access',jsonb_build_object('protocol',1,'open',t.open,'revision',t.revision,'defaultOpen',t.open,'groupOverrides','[]'::jsonb))
$$;
-- Only the active single-exam assessment delays cadet answer keys. Legacy
-- synthetic catalog/training behavior is retained for independent fixtures.
create function litakova_pilot.review_reply(r litakova_pilot.results, viewer_role text) returns jsonb
language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('result',r.result,'review',case when allowed then r.review else '[]'::jsonb end,
 'reviewAvailable',allowed,'answersReleased',allowed)
 from (select viewer_role='instructor' or s.assessment_test_id is distinct from r.test_id or t.answers_released as allowed
 from litakova_pilot.settings s join litakova_pilot.tests t on t.id=r.test_id) access
$$;
create function litakova_pilot.doc(d litakova_pilot.documents) returns jsonb
language sql stable security invoker set search_path='' as $$
 select jsonb_build_object('key',d.key,'revision',d.revision,'value',d.value,
 'updatedAt',d.updated_at,'deleted',d.value='null'::jsonb,'requestId',d.request_id)
$$;
create function litakova_pilot.exam_reply(a litakova_pilot.attempts, uid text) returns jsonb
language plpgsql stable security invoker set search_path='' as $$
declare out jsonb; r litakova_pilot.results;
begin
 out:=jsonb_build_object('examProtocol',1,'userId',uid,'serverNow',floor(extract(epoch from statement_timestamp())*1000),
 'document',jsonb_build_object('revision',coalesce(a.revision,0),'value',case when a.id is null then null else
 jsonb_build_object('test',a.visible_test,'submissionId',a.id,'status',a.status,
 'startedAt',floor(extract(epoch from a.started_at)*1000),'deadline',floor(extract(epoch from a.deadline)*1000),
 'ownerId',a.owner_id,'fence',a.fence,'claimId',a.claim_id,'answers',a.answers,'index',a.question_index,'exitCount',a.exit_count) end));
 if a.status='completed' then
  select * into r from litakova_pilot.results where attempt_id=a.id;
  out:=out||jsonb_build_object('completion',litakova_pilot.review_reply(r,'cadet')||jsonb_build_object('alreadyAccepted',true));
 end if;
 return out;
end $$;

-- Strictly validate both scalar and two-choice answers before persisting them.
create function litakova_pilot.check_answers(source jsonb, answer_values jsonb) returns jsonb
language plpgsql immutable security invoker set search_path='' as $$
declare q jsonb; selected jsonb; answer_id text; normalized jsonb:='{}'; seen text[];
begin
 if jsonb_typeof(answer_values) is distinct from 'object' or length(answer_values::text)>48000 then
  perform litakova_pilot.fail('BAD_REQUEST','Некоректні або завеликі відповіді.'); end if;
 if exists(select 1 from jsonb_object_keys(answer_values) k where not exists(select 1 from jsonb_array_elements(source->'questions') qq(question) where qq.question->>'id'=k)) then
  perform litakova_pilot.fail('BAD_REQUEST','Невідоме питання.'); end if;
 for q in select * from jsonb_array_elements(source->'questions') loop
  selected:=answer_values->(q->>'id');
  if selected is null or selected='null' or selected='"0"' or selected='0' then selected:='[]';
  elsif jsonb_typeof(selected) in ('string','number') then selected:=jsonb_build_array(selected); end if;
  if jsonb_typeof(selected) is distinct from 'array' or jsonb_array_length(selected)>2 then
   perform litakova_pilot.fail('BAD_REQUEST','Можна вибрати максимум дві відповіді.'); end if;
  seen:='{}';
  for answer_id in select jsonb_array_elements_text(selected) loop
   if answer_id=any(seen) or not exists(select 1 from jsonb_array_elements(q->'answers') a where a->>'id'=answer_id) then
    perform litakova_pilot.fail('BAD_REQUEST','Невідомий або повторний варіант відповіді.'); end if;
   seen:=array_append(seen,answer_id);
  end loop;
  normalized:=normalized||jsonb_build_object(q->>'id',coalesce((select jsonb_agg(x order by x) from unnest(seen) x),'[]'::jsonb));
 end loop;
 return normalized;
end $$;

create function litakova_pilot.result_in_scope(owner_id text,test_id text,selected_test text,selected_group text) returns boolean
language sql stable security invoker set search_path='' as $$
 select (selected_test is null or test_id=selected_test) and
 (selected_group is null or exists(select 1 from litakova_pilot.users u where u.id=owner_id and u.group_id=selected_group and u.role='cadet'))
$$;

-- Randomize the sanitized snapshot once; ownership transfer reuses its order.
create function litakova_pilot.shuffle_test(test jsonb) returns jsonb
language sql volatile security invoker set search_path='' as $$
 select (test-'questions')||jsonb_build_object('questions',
 (select jsonb_agg((qq.question-'answers')||jsonb_build_object('answers',
  (select jsonb_agg(aa.answer order by case when coalesce((test->>'randomizeAnswers')::boolean,false) then random() else aa.position::double precision end)
   from jsonb_array_elements(qq.question->'answers') with ordinality aa(answer,position)))
  order by case when coalesce((test->>'randomizeQuestions')::boolean,false) then random() else qq.position::double precision end)
 from jsonb_array_elements(test->'questions') with ordinality qq(question,position)))
$$;

-- Grading + immutable result + attempt completion commit in ONE transaction.
create function litakova_pilot.finalize(a litakova_pilot.attempts, duration integer) returns litakova_pilot.results
language plpgsql security invoker set search_path='' as $$
declare u litakova_pilot.users; r litakova_pilot.results; q jsonb; correct_ids jsonb; selected jsonb;
 review jsonb:='[]'; correct integer:=0; count integer:=0; earned integer:=0; maximum integer:=0; points integer; score integer; passed boolean; rid text:=gen_random_uuid()::text;
begin
 select * into r from litakova_pilot.results where attempt_id=a.id;
 if found then return r; end if;
 select * into u from litakova_pilot.users where id=a.user_id;
 for q in select * from jsonb_array_elements(a.source->'questions') loop
  count:=count+1;points:=coalesce((q->>'maxPoints')::integer,1);
  if points not between 1 and 100 then perform litakova_pilot.fail('BAD_TEST','Некоректні бали питання.');end if;
  maximum:=maximum+points;
  select coalesce(jsonb_agg(v->>'id' order by v->>'id'),'[]') into correct_ids from jsonb_array_elements(q->'answers') v where v->>'isCorrect'='true';
  selected:=coalesce(a.answers->(q->>'id'),'[]'::jsonb);
  if selected=correct_ids then correct:=correct+1;earned:=earned+points;end if;
  review:=review||jsonb_build_array(jsonb_build_object('questionId',q->>'id','questionText',q->>'text','type','choice',
   'answers',(q->'answers'),'correctAnswerIds',correct_ids,'selectedAnswerIds',selected,
   'correctAnswerId',coalesce(correct_ids->>0,'0'),'selectedAnswerId',coalesce(selected->>0,'0'),
   'selectedAnswerText',coalesce((select string_agg(option->>'text','; ' order by option->>'id') from jsonb_array_elements(q->'answers') option where selected ? (option->>'id')),'Без відповіді'),
   'correctAnswerText',(select string_agg(option->>'text','; ' order by option->>'id') from jsonb_array_elements(q->'answers') option where correct_ids ? (option->>'id')),
   'correct',selected=correct_ids,'isCorrect',selected=correct_ids,'explanation',coalesce(q->>'explanation',''),
   'maxPoints',points,'earnedPoints',case when selected=correct_ids then points else 0 end));
 end loop;
 score:=round(100.0*earned/maximum); passed:=score>=coalesce((a.source->>'passingPercent')::integer,70);
 insert into litakova_pilot.results(id,user_id,test_id,attempt_id,result,review)
 values(rid,u.id,a.test_id,a.id,jsonb_build_object('id',rid,'userId',u.id,'userName',u.full_name,
 'groupName',litakova_pilot.public_user(u)->>'groupName','testId',a.test_id,'testTitle',a.source->>'title',
 'score',score,'correct',correct,'total',count,'durationSeconds',greatest(1,least(duration,86400)),
 'completedAt',statement_timestamp(),'passed',passed,'examExitCount',a.exit_count,'examPinned',false,
 'gradingStatus','graded','earnedPoints',earned,'maxPoints',maximum,'choiceTotal',count,'pendingWritten',0,'gradingRevision',0),review)
 returning * into r;
 update litakova_pilot.attempts set status='completed',revision=revision+1 where id=a.id;
 return r;
end $$;

create function litakova_pilot.route(request jsonb) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare
 method text:=request->>'method'; path text:=request->>'path'; b jsonb:=coalesce(request->'body','{}'::jsonb);
 uid text; u litakova_pilot.users; t litakova_pilot.tests; a litakova_pilot.attempts;
 d litakova_pilot.documents; r litakova_pilot.results; ch litakova_pilot.challenges;
 nonce text; salt text; token text; doc_key text; body_digest text; wanted text; device text; rid text;
 rows jsonb; changes jsonb; revisions jsonb; cursor text; v jsonb; answers jsonb; item jsonb;
 expected integer; duration integer; checkpoint jsonb; seconds integer;
 selected_test text; selected_group text;
begin
 if request->>'action'='local-storage-authorize' then
  select s.user_id into uid from litakova_pilot.sessions s join litakova_pilot.users user_row on user_row.id=s.user_id and user_row.active where token_hash=encode(extensions.digest(coalesce(request->>'token',''),'sha256'),'hex') and expires_at>now();
  if uid is null or uid is distinct from request->>'userId' or coalesce(request->>'nonce','') !~ '^[a-f0-9]{64}$' then perform litakova_pilot.fail('FORBIDDEN','Доступ заборонено.'); end if;
  return jsonb_build_object('ok',true,'localStorageAuthorization',request->>'nonce');
 end if;
 if request->>'action' is distinct from 'api' or coalesce(method,'') not in ('GET','POST','DELETE') or coalesce(path,'') not like '/api/%' or jsonb_typeof(b) is distinct from 'object' then
  perform litakova_pilot.fail('BAD_REQUEST','Некоректний запит.'); end if;
 select assessment_test_id,assessment_group_id into selected_test,selected_group from litakova_pilot.settings;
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
 if u.id is null then perform litakova_pilot.fail('SESSION_EXPIRED','Увійдіть у тестовий обліковий запис.'); end if;
 if method='POST' then perform pg_advisory_xact_lock(hashtextextended(uid,172)); end if;
 if path='/api/local-storage/key' and method='GET' then return jsonb_build_object('localStorageProtocol',2,'userId',uid,'key',u.vault_key); end if;
 if path='/api/logout' and method='POST' then
  delete from litakova_pilot.sessions where token_hash=encode(extensions.digest(request->>'token','sha256'),'hex');return '{}'; end if;
 if path='/api/assessment/report' and method='GET' then
  if u.role<>'instructor' then perform litakova_pilot.fail('FORBIDDEN','Відомість доступна лише інструктору.');end if;
  select * into t from litakova_pilot.tests where id=selected_test;
  if not found then perform litakova_pilot.fail('NOT_FOUND','Іспит ще не налаштовано.');end if;
  return jsonb_build_object('reportProtocol',1,'attemptStatusProtocol',1,'userId',uid,'generatedAt',statement_timestamp(),
   'scope',t.source->>'title','test',litakova_pilot.test_for(t,u.role,false),
   'cadets',(select coalesce(jsonb_agg(litakova_pilot.public_user(c) order by c.full_name,c.id),'[]') from litakova_pilot.users c where c.role='cadet' and c.group_id=selected_group),
   'attempts',(select coalesce(jsonb_agg(jsonb_build_object('userId',attempt.user_id,'testId',attempt.test_id,
    'status',case when attempt.deadline<=statement_timestamp() then 'expired' else 'active' end) order by attempt.user_id),'[]')
    from litakova_pilot.attempts attempt join litakova_pilot.users member on member.id=attempt.user_id
    where attempt.test_id=selected_test and attempt.mode='exam' and attempt.status='active' and member.role='cadet' and member.group_id=selected_group),
   'results',(select coalesce(jsonb_agg(result order by created_at,id),'[]') from litakova_pilot.results where litakova_pilot.result_in_scope(user_id,test_id,selected_test,selected_group)));
 end if;
 if path='/api/assessment/answers/release' and method='POST' then
  if u.role<>'instructor' then perform litakova_pilot.fail('FORBIDDEN','Правильні відповіді відкриває інструктор.');end if;
  if selected_test is null or b->>'testId' is distinct from selected_test then perform litakova_pilot.fail('TEST_NOT_FOUND','Іспит недоступний.');end if;
  -- Serialize admission and publication. A start cannot slip between the
  -- active-attempt check and closing admission to the exam.
  perform pg_advisory_xact_lock(hashtextextended(selected_test,174));
  select * into t from litakova_pilot.tests where id=selected_test for no key update;
  if t.answers_released then return jsonb_build_object('released',true,'test',litakova_pilot.test_for(t,u.role,false));end if;
  if coalesce((b->>'expectedRevision')::integer,-1)<>t.revision then perform litakova_pilot.fail('REVISION_CONFLICT','Оновіть дані іспиту та повторіть дію.');end if;
  if exists(select 1 from litakova_pilot.attempts where test_id=selected_test and status='active' and deadline>statement_timestamp()) then
   perform litakova_pilot.fail('ACTIVE_EXAMS','Ще є незавершені спроби. Дочекайтеся завершення іспиту.');end if;
  -- Expired attempts are graded from their committed checkpoints, never from
  -- a teacher-supplied answer payload or before their server deadline.
  for a in select * from litakova_pilot.attempts where test_id=selected_test and status='active' and deadline<=statement_timestamp() order by id for update loop
   perform litakova_pilot.finalize(a,(a.source->>'durationMinutes')::integer*60);
  end loop;
  update litakova_pilot.tests set open=false,answers_released=true,answers_released_at=statement_timestamp(),revision=revision+1 where id=selected_test returning * into t;
  return jsonb_build_object('released',true,'test',litakova_pilot.test_for(t,u.role,false));
 end if;
 if path='/api/workspace' and method='GET' then
  revisions:=jsonb_build_object('groups',md5(coalesce((select jsonb_agg(jsonb_build_array(g.id,g.name,g.revision) order by g.id)::text from litakova_pilot.groups g where selected_group is null or g.id=selected_group),'[]')),
   'cadets',case when u.role='instructor' then md5(coalesce((select jsonb_agg(jsonb_build_array(c.id,c.username,c.full_name,c.group_id,c.active) order by c.id)::text from litakova_pilot.users c where c.role='cadet' and (selected_group is null or c.group_id=selected_group)),'[]')) else 'own' end,
   'tests','review-policy-1:'||coalesce(selected_test,'all')||':'||(select coalesce(sum(revision),0)::text from litakova_pilot.tests where selected_test is null or id=selected_test)||':'||case when u.role='instructor' then (select count(*)::text from litakova_pilot.attempts where status='active' and deadline>statement_timestamp() and (selected_test is null or test_id=selected_test)) else '0' end,
   'results',coalesce(selected_test,'all')||':'||(select count(*)::text from litakova_pilot.results where (u.role='instructor' or user_id=uid) and litakova_pilot.result_in_scope(user_id,test_id,selected_test,selected_group)));
  changes:='{}';
  if b->'known'->>'groups' is distinct from revisions->>'groups' then changes:=changes||jsonb_build_object('groups',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'revision',revision,'archived',false)),'[]') from litakova_pilot.groups where selected_group is null or id=selected_group));end if;
  if b->'known'->>'tests' is distinct from revisions->>'tests' then changes:=changes||jsonb_build_object('tests',(select coalesce(jsonb_agg(litakova_pilot.test_for(test_row,u.role,false) order by test_row.created_at,test_row.id),'[]') from litakova_pilot.tests test_row where source->>'published'='true' and (selected_test is null or test_row.id=selected_test) and (u.role='instructor' or selected_group is null or u.group_id=selected_group)));end if;
  if b->'known'->>'results' is distinct from revisions->>'results' then changes:=changes||jsonb_build_object('results',(select coalesce(jsonb_agg(result order by created_at desc),'[]') from litakova_pilot.results where (u.role='instructor' or user_id=uid) and litakova_pilot.result_in_scope(user_id,test_id,selected_test,selected_group)));end if;
  if u.role='instructor' and b->'known'->>'cadets' is distinct from revisions->>'cadets' then changes:=changes||jsonb_build_object('cadets',(select coalesce(jsonb_agg(litakova_pilot.public_user(x)),'[]') from litakova_pilot.users x where role='cadet' and (selected_group is null or x.group_id=selected_group)));end if;
  return jsonb_build_object('workspaceProtocol',1,'user',litakova_pilot.public_user(u),'changes',changes,'revisions',revisions,'snapshotStable',true,
   'resultTotal',(select count(*) from litakova_pilot.results where (u.role='instructor' or user_id=uid) and litakova_pilot.result_in_scope(user_id,test_id,selected_test,selected_group)),'resultScope','all','examRecoveries','[]'::jsonb,
   'capabilities',jsonb_build_object('singleAssessment',selected_test is not null,'fastTestStart',true,'singleAttempt',true,'multipleChoice',true,'examResume',true,'privateLocalStorage',true,'trainingResume',true,'testAccess',true,'pcAccountSync',true,'conditionalWorkspace',true));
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
  if not coalesce((u.role='cadet' and doc_key='training' or u.role='instructor' and doc_key='test-draft'),false) then perform litakova_pilot.fail('FORBIDDEN','Ця чернетка недоступна.');end if;
  select * into d from litakova_pilot.documents where user_id=uid and documents.key=doc_key for update;
  if method='POST' then
   if not (b ? 'value') or jsonb_typeof(b->'value') not in ('object','null') or length((b->'value')::text)>1000000 or coalesce(b->>'requestId','')!~'^[A-Za-z0-9_-]{8,100}$' then perform litakova_pilot.fail('BAD_REQUEST','Некоректна чернетка.');end if;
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
  if selected_test is not null and (wanted<>selected_test or u.role='cadet' and u.group_id is distinct from selected_group) then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест недоступний для вашої групи.');end if;
  select * into t from litakova_pilot.tests where id=wanted and source->>'published'='true';
  if not found then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест недоступний.');end if;
  if method='GET' then return jsonb_build_object('test',litakova_pilot.test_for(t,u.role,true));end if;
  if u.role<>'cadet' or path not like '%/start' or t.source->>'mode'<>'training' then perform litakova_pilot.fail('FORBIDDEN','Дію заборонено.');end if;
  rid:=b->>'submissionId';if coalesce(rid,'')!~'^[A-Za-z0-9_-]{8,100}$' then perform litakova_pilot.fail('BAD_REQUEST','Некоректний ключ спроби.');end if;
  select * into a from litakova_pilot.attempts where user_id=uid and test_id=t.id for update;
  if a.status='completed' then perform litakova_pilot.fail('ALREADY_COMPLETED','Тест уже завершено.');end if;
  if a.id is not null then
   if a.id<>rid then perform litakova_pilot.fail('ATTEMPT_EXISTS','На іншому ПК вже почато цю спробу.');end if;
   -- A lost start acknowledgement can be retried with the SAME submission id.
   token:=a.id||'.'||encode(extensions.hmac(convert_to(a.id,'UTF8'),(select fake_salt_key from litakova_pilot.settings),'sha256'),'hex');
  else
   if not t.open then perform litakova_pilot.fail('TEST_CLOSED','Дочекайтеся відкриття тесту інструктором.');end if;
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
   select jsonb_object_agg(answer_item->>'questionId',coalesce(answer_item->'answerIds',answer_item->'answerId','"0"'::jsonb)) into answers from jsonb_array_elements(b->'answers') answer_item;
   a.answers:=litakova_pilot.check_answers(a.source,answers);
   update litakova_pilot.attempts set answers=a.answers where id=a.id;
   r:=litakova_pilot.finalize(a,coalesce((b->>'durationSeconds')::integer,1));
  end if;
  return litakova_pilot.review_reply(r,u.role)||jsonb_build_object('tableSynced',true);
 end if;
 if path ~ '^/api/exam-session(/(start|claim|save|finish|release))?$' then
  if u.role<>'cadet' then perform litakova_pilot.fail('FORBIDDEN','Лише для курсанта.');end if;
  if method='GET' and path='/api/exam-session' then
   select * into a from litakova_pilot.attempts where user_id=uid and mode='exam' and (selected_test is null or test_id=selected_test or status='active') order by started_at desc,id desc limit 1;
   return litakova_pilot.exam_reply(a,uid);
  end if;
  if method<>'POST' then perform litakova_pilot.fail('NOT_FOUND','Дію не знайдено.');end if;
  device:=b->>'deviceId';rid:=b->>'requestId';
  if coalesce(device,'')!~'^[A-Za-z0-9_-]{8,100}$' or coalesce(rid,'')!~'^[A-Za-z0-9_-]{8,100}$' then perform litakova_pilot.fail('BAD_REQUEST','Некоректний ключ пристрою або запиту.');end if;
  if path='/api/exam-session/start' then
   if selected_test is not null and (b->>'testId' is distinct from selected_test or u.group_id is distinct from selected_group) then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест недоступний для вашої групи.');end if;
   perform pg_advisory_xact_lock(hashtextextended(b->>'testId',174));
   select * into a from litakova_pilot.attempts where user_id=uid and mode='exam' and status='active' for update;
   if a.id is null then
    select * into t from litakova_pilot.tests where id=b->>'testId' and source->>'mode'='exam' and source->>'published'='true';
    if not found then perform litakova_pilot.fail('TEST_NOT_FOUND','Іспит недоступний.');end if;
    if not t.open then perform litakova_pilot.fail('TEST_CLOSED','Дочекайтеся відкриття іспиту.');end if;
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
 if path ~ '^/api/instructor/tests/[^/]+/access$' and method='GET' and u.role='instructor' then
  select * into t from litakova_pilot.tests where id=split_part(path,'/',5);
  return jsonb_build_object('test',litakova_pilot.test_for(t,u.role,false),'access',jsonb_build_object('protocol',1,'defaultOpen',t.open,'revision',t.revision,'groupOverrides','[]'::jsonb));
 end if;
 if path='/api/instructor/reviews' and method='GET' and u.role='instructor' then return jsonb_build_object('results','[]'::jsonb,'recoveries','[]'::jsonb,'resultsRevision','pilot');end if;
 if path='/api/instructor/exam-recoveries' and method='GET' and u.role='instructor' then return jsonb_build_object('recoveries','[]'::jsonb);end if;
 perform litakova_pilot.fail('PILOT_SCOPE','У пілоті перевіряємо вхід, початок, проходження, завершення та результати. Цю функцію ще не перенесено.');
 return null;
end $$;

create function public.litakova_pilot_api(request jsonb) returns jsonb
language plpgsql security invoker set search_path='' as $$
declare result jsonb; code text; detail text;
begin
 result:=litakova_pilot.route(request);
 return jsonb_build_object('ok',true)||result;
exception when sqlstate 'P0001' then
 get stacked diagnostics code=message_text,detail=pg_exception_detail;
 return jsonb_build_object('ok',false,'code',code,'error',detail);
end $$;
revoke all on function public.litakova_pilot_api(jsonb) from public,anon,authenticated;
grant execute on function public.litakova_pilot_api(jsonb) to service_role;
revoke all on all functions in schema litakova_pilot from public,anon,authenticated;
grant execute on all functions in schema litakova_pilot to service_role;
