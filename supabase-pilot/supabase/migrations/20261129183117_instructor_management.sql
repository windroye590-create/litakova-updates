-- Guarded additive instructor-management upgrade.
do $guard$ begin if to_regprocedure('litakova_pilot.assigned_groups(text)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.assigned_groups(text)')),'sha256'),'hex') not in ('a229595115d31ac661d066686b66cf3b55e2490834c3f97cbf23458d21c6bf15') then raise exception 'Unexpected deployed function: litakova_pilot.assigned_groups(text)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.catalog_visible(litakova_pilot.tests,litakova_pilot.users,text,text)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.catalog_visible(litakova_pilot.tests,litakova_pilot.users,text,text)')),'sha256'),'hex') not in ('245e5b5b1c984918a4e44f17fd6cff905604104ca0dff2fb66e9125fedf2f285') then raise exception 'Unexpected deployed function: litakova_pilot.catalog_visible(litakova_pilot.tests,litakova_pilot.users,text,text)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.result_in_scope(text,text,text,text)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.result_in_scope(text,text,text,text)')),'sha256'),'hex') not in ('8a53461fd6c0b793b2c566cad4b1ecb58cf2fe26efb6ce390cac30f4de5eb2fb') then raise exception 'Unexpected deployed function: litakova_pilot.result_in_scope(text,text,text,text)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.test_for(litakova_pilot.tests,text,boolean)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.test_for(litakova_pilot.tests,text,boolean)')),'sha256'),'hex') not in ('975a93988708d40960547fb2871bfc878e444c8e302e780916b8145dbe672ad4','b74cf3a704ad569be52295bba775c2b4e6e6bf0e9ecb14ecf5c7a4426e51adf1') then raise exception 'Unexpected deployed function: litakova_pilot.test_for(litakova_pilot.tests,text,boolean)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.review_reply(litakova_pilot.results,text)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.review_reply(litakova_pilot.results,text)')),'sha256'),'hex') not in ('4df9da5683e5185ebafa4cb6c43100a00b4b4dad5cc673966108f6706f58e72b') then raise exception 'Unexpected deployed function: litakova_pilot.review_reply(litakova_pilot.results,text)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.normalized_test(jsonb,text,text)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.normalized_test(jsonb,text,text)')),'sha256'),'hex') not in ('3558685fabd11572903fa458d00f2ff20ca0ac5e788379628391d43c4f33ce1a','d322badef28b688a3215e89b51ead890031285c4396a31eaf7a9d24bbe5fc8b7') then raise exception 'Unexpected deployed function: litakova_pilot.normalized_test(jsonb,text,text)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.check_answers(jsonb,jsonb)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.check_answers(jsonb,jsonb)')),'sha256'),'hex') not in ('c3de69ddf77e9b937917b9ac18b1bd4356a1cc25a458e10c68749017759b43c2') then raise exception 'Unexpected deployed function: litakova_pilot.check_answers(jsonb,jsonb)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.finalize(litakova_pilot.attempts,integer)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.finalize(litakova_pilot.attempts,integer)')),'sha256'),'hex') not in ('e6ff3f6b245fba74d780ec9251749bbead93d2534515d7db607c185bf14242ab') then raise exception 'Unexpected deployed function: litakova_pilot.finalize(litakova_pilot.attempts,integer)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.review_session(litakova_pilot.results,text,text)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.review_session(litakova_pilot.results,text,text)')),'sha256'),'hex') not in ('02daed9d7020bdbd6ba9114077156abd805264393ce605fbbe09939297763a3a') then raise exception 'Unexpected deployed function: litakova_pilot.review_session(litakova_pilot.results,text,text)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.route(jsonb)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.route(jsonb)')),'sha256'),'hex') not in ('d6ee07bc29b0f0a5d79a6068093bd64f4af76987a3cbc0e4498689fe1bc80e43','eaca22ad66f99db46847809ae8fd200034420b9ffc47e8e98c86f5e4fffedfe5') then raise exception 'Unexpected deployed function: litakova_pilot.route(jsonb)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.contact_attempt()') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.contact_attempt()')),'sha256'),'hex') not in ('71bebfc928040883e72dd33206e3e291575b6c4c0a98fcc95cd4b5de064a5d0d') then raise exception 'Unexpected deployed function: litakova_pilot.contact_attempt()';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.check_credential(jsonb)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.check_credential(jsonb)')),'sha256'),'hex') not in ('eff3b8396cb346322fb15602227ceb7523596b0f7b003459e908f5e2516bacfb') then raise exception 'Unexpected deployed function: litakova_pilot.check_credential(jsonb)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.manage_people(jsonb,litakova_pilot.users)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.manage_people(jsonb,litakova_pilot.users)')),'sha256'),'hex') not in ('44c96d38c77e37fb6a46af2230d11724bc9fd0e3df85fbeb3f6b69a9ee4973ef') then raise exception 'Unexpected deployed function: litakova_pilot.manage_people(jsonb,litakova_pilot.users)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.monitor_exam(jsonb,litakova_pilot.users)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.monitor_exam(jsonb,litakova_pilot.users)')),'sha256'),'hex') not in ('ed3d8f8b07e5f8aa647394dd27e1f7d0c759fe7f28e7ca69d004118ba3ace613') then raise exception 'Unexpected deployed function: litakova_pilot.monitor_exam(jsonb,litakova_pilot.users)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.amend_answers(jsonb,litakova_pilot.users)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.amend_answers(jsonb,litakova_pilot.users)')),'sha256'),'hex') not in ('6fd7d6dab54ba22cb6ca60f21d0f5c3127851cf43b47f08f1896e110ddbf7153') then raise exception 'Unexpected deployed function: litakova_pilot.amend_answers(jsonb,litakova_pilot.users)';end if;end $guard$;
do $guard$ begin if to_regprocedure('litakova_pilot.management_route(jsonb)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('litakova_pilot.management_route(jsonb)')),'sha256'),'hex') not in ('bb3ae75e7bbbe261a87a97deaf33fb8e23d20bb854b220392eb08549805b2cb5') then raise exception 'Unexpected deployed function: litakova_pilot.management_route(jsonb)';end if;end $guard$;
do $guard$ begin if to_regprocedure('public.litakova_pilot_api(jsonb)') is not null and encode(extensions.digest((select prosrc from pg_proc where oid=to_regprocedure('public.litakova_pilot_api(jsonb)')),'sha256'),'hex') not in ('2bb4321f35e7cb4dd36caf1349448fe5a9b798fee0bea5176a42fabf1ea2671d','450aaa0cbe1c69bfa5b73fd1e51f3f5b57b7ca838021001e248282fd5e21ce70') then raise exception 'Unexpected deployed function: public.litakova_pilot_api(jsonb)';end if;end $guard$;

-- Additive catalog support. The migration activates only the real assessment;
-- local bootstrap leaves catalog_enabled=false for legacy contract fixtures.
alter table litakova_pilot.settings add column if not exists catalog_enabled boolean not null default false;
alter table litakova_pilot.groups add column if not exists archived boolean not null default false;
alter table litakova_pilot.groups add column if not exists managed boolean not null default true;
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
 'access',jsonb_build_object('protocol',1,'open',case when role='cadet' then coalesce((t.group_rules->>coalesce(nullif(current_setting('litakova.viewer_group',true),''),(select assessment_group_id from litakova_pilot.settings)))::boolean,t.open) else t.open end,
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
  if not exists(select 1 from litakova_pilot.groups g where g.name=group_name and not g.archived and g.managed) then perform litakova_pilot.fail('BAD_TEST','Оберіть доступну навчальну групу.');end if;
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
 selected_test text; selected_group text; anchor_test text; target_test text; catalog_enabled boolean; catalog boolean; management boolean;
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
 management:=catalog and coalesce(request->>'managementProtocol'='1',false);
 if management then selected_group:=null;end if;
 if method='GET' and path='/api/groups' then
  return jsonb_build_object('groups',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'revision',revision,'archived',archived) order by name),'[]') from litakova_pilot.groups where (selected_group is null or id=selected_group) and (not management or managed)));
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
   or jsonb_typeof(b->'groupIds') is distinct from 'array' or jsonb_array_length(b->'groupIds') not between 1 and 200
   or not management and (jsonb_array_length(b->'groupIds')<>1 or b->'groupIds'->>0 is distinct from selected_group)
   or (select count(distinct e->>'testId') from jsonb_array_elements(b->'tests') e)<>jsonb_array_length(b->'tests') then perform litakova_pilot.fail('BAD_REQUEST','Перевірте тести й навчальні групи.');end if;
  if exists(select 1 from jsonb_array_elements(b->'groupIds') entry(group_value) where jsonb_typeof(entry.group_value)<>'string' or not exists(select 1 from litakova_pilot.groups gg where gg.id=entry.group_value#>>'{}' and not gg.archived and gg.managed))
   or (select count(distinct entry.group_value) from jsonb_array_elements(b->'groupIds') entry(group_value))<>jsonb_array_length(b->'groupIds') then perform litakova_pilot.fail('BAD_REQUEST','Оберіть активні групи без повторень.');end if;
  select jsonb_agg(name order by name) into assigned from litakova_pilot.groups where b->'groupIds' ? id;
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
   if b->>'scope'='group' and (not management and b->>'groupId' is distinct from selected_group or not exists(select 1 from litakova_pilot.groups gg where gg.id=b->>'groupId' and not gg.archived)) then perform litakova_pilot.fail('FORBIDDEN','Ця група недоступна.');end if;
   if coalesce((b->>'expectedRevision')::integer,-1)<>t.revision then perform litakova_pilot.fail('REVISION_CONFLICT','Оновіть правила доступу та повторіть дію.');end if;
   if (b->>'open')::boolean and t.source->>'published'<>'true' then perform litakova_pilot.fail('TEST_CLOSED','Спочатку опублікуйте тест.');end if;
   if (b->>'open')::boolean and t.answers_released then perform litakova_pilot.fail('ANSWERS_ALREADY_RELEASED','Правильні відповіді вже відкриті. Для нового іспиту створіть оновлену версію тесту.');end if;
   update litakova_pilot.tests set open=case when b->>'scope'='all' then (b->>'open')::boolean else open end,
    group_rules=case when b->>'scope'='all' then '{}'::jsonb else group_rules||jsonb_build_object(b->>'groupId',(b->>'open')::boolean) end,revision=revision+1 where id=wanted returning * into t;
  end if;
  return jsonb_build_object('test',litakova_pilot.test_for(t,u.role,false),'groups',(select jsonb_agg(jsonb_build_object('id',id,'name',name,'archived',archived)) from litakova_pilot.groups where (selected_group is null or id=selected_group) and (not management or managed)));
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
  if management then selected_group:=nullif(b->>'groupId','');end if;
  if coalesce(b->>'groupId','')<>'' and (b->>'groupId' is distinct from selected_group or not exists(select 1 from litakova_pilot.groups gg where gg.id=selected_group)) then perform litakova_pilot.fail('FORBIDDEN','Ця група недоступна.');end if;
  target_test:=nullif(b->>'testId','');
  if target_test is not null and not exists(select 1 from litakova_pilot.tests where id=target_test and managed) then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест не знайдено.');end if;
  wanted:=coalesce(b->>'query','');if length(wanted)>200 then perform litakova_pilot.fail('BAD_REQUEST','Скоротіть пошук.');end if;
  return jsonb_build_object('reportProtocol',1,'attemptStatusProtocol',1,'userId',uid,'generatedAt',statement_timestamp(),'scope',coalesce((select source->>'title' from litakova_pilot.tests where id=target_test),'Усі тести'),
   'cadets',(select coalesce(jsonb_agg(litakova_pilot.public_user(c) order by c.full_name,c.id),'[]') from litakova_pilot.users c where c.role='cadet' and (selected_group is null or c.group_id=selected_group) and (not management or exists(select 1 from litakova_pilot.groups managed_group where managed_group.id=c.group_id and managed_group.managed))),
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
  if catalog and request->>'managementProtocol'='1' then selected_group:=nullif(b->>'groupId','');end if;
  if u.role<>'instructor' then perform litakova_pilot.fail('FORBIDDEN','Відомість доступна лише інструктору.');end if;
  target_test:=coalesce(nullif(b->>'testId',''),anchor_test);
  if not catalog and target_test is distinct from anchor_test then perform litakova_pilot.fail('TEST_NOT_FOUND','Тест недоступний.');end if;
  select * into t from litakova_pilot.tests where id=target_test and (not catalog_enabled or managed);
  if not found then perform litakova_pilot.fail('NOT_FOUND','Іспит ще не налаштовано.');end if;
  return jsonb_build_object('reportProtocol',1,'attemptStatusProtocol',1,'userId',uid,'generatedAt',statement_timestamp(),
   'scope',t.source->>'title','test',litakova_pilot.test_for(t,u.role,false),
   'cadets',(select coalesce(jsonb_agg(litakova_pilot.public_user(c) order by c.full_name,c.id),'[]') from litakova_pilot.users c where c.role='cadet' and (selected_group is null or c.group_id=selected_group) and (not management or exists(select 1 from litakova_pilot.groups managed_group where managed_group.id=c.group_id and managed_group.managed))),
   'attempts',(select coalesce(jsonb_agg(jsonb_build_object('userId',attempt.user_id,'testId',attempt.test_id,
    'status',case when attempt.deadline<=statement_timestamp() then 'expired' else 'active' end) order by attempt.user_id),'[]')
    from litakova_pilot.attempts attempt join litakova_pilot.users member on member.id=attempt.user_id
    where attempt.test_id=target_test and attempt.status='active' and member.role='cadet' and (selected_group is null or member.group_id=selected_group)),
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
  revisions:=jsonb_build_object('groups',md5(coalesce((select jsonb_agg(jsonb_build_array(g.id,g.name,g.revision) order by g.id)::text from litakova_pilot.groups g where (selected_group is null or g.id=selected_group) and (not management or g.managed)),'[]')),
   'cadets',case when u.role='instructor' then md5(coalesce((select jsonb_agg(jsonb_build_array(c.id,c.username,c.full_name,c.group_id,c.active) order by c.id)::text from litakova_pilot.users c where c.role='cadet' and (selected_group is null or c.group_id=selected_group) and (not management or exists(select 1 from litakova_pilot.groups managed_group where managed_group.id=c.group_id and managed_group.managed))),'[]')) else 'own' end,
   'tests','catalog-1:'||coalesce(selected_test,'all')||':'||coalesce((select md5(jsonb_agg(jsonb_build_array(test_row.id,test_row.revision) order by test_row.id)::text) from litakova_pilot.tests test_row where litakova_pilot.catalog_visible(test_row,u,selected_test,selected_group)),'empty')||':'||case when u.role='instructor' then (select count(*)::text from litakova_pilot.attempts where status='active' and deadline>statement_timestamp() and (selected_test is null or test_id=selected_test)) else '0' end,
   'results',coalesce(selected_test,'all')||':'||(select count(*)::text||':'||coalesce(sum((result->>'gradingRevision')::integer),0)::text from litakova_pilot.results where (u.role='instructor' or user_id=uid) and litakova_pilot.result_in_scope(user_id,test_id,selected_test,selected_group)));
  changes:='{}';
  if b->'known'->>'groups' is distinct from revisions->>'groups' then changes:=changes||jsonb_build_object('groups',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'revision',revision,'archived',archived)),'[]') from litakova_pilot.groups where (selected_group is null or id=selected_group) and (not management or managed)));end if;
  if b->'known'->>'tests' is distinct from revisions->>'tests' then changes:=changes||jsonb_build_object('tests',(select coalesce(jsonb_agg(litakova_pilot.test_for(test_row,u.role,false) order by test_row.created_at,test_row.id),'[]') from litakova_pilot.tests test_row where litakova_pilot.catalog_visible(test_row,u,selected_test,selected_group)));end if;
  if b->'known'->>'results' is distinct from revisions->>'results' then changes:=changes||jsonb_build_object('results',(select coalesce(jsonb_agg(result order by created_at desc),'[]') from litakova_pilot.results where (u.role='instructor' or user_id=uid) and litakova_pilot.result_in_scope(user_id,test_id,selected_test,selected_group)));end if;
  if u.role='instructor' and b->'known'->>'cadets' is distinct from revisions->>'cadets' then changes:=changes||jsonb_build_object('cadets',(select coalesce(jsonb_agg(litakova_pilot.public_user(x)),'[]') from litakova_pilot.users x where role='cadet' and (selected_group is null or x.group_id=selected_group) and (not management or exists(select 1 from litakova_pilot.groups managed_group where managed_group.id=x.group_id and managed_group.managed))));end if;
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
