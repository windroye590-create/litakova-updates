do $guard$ begin if encode(extensions.digest((select prosrc from pg_proc where oid='litakova_pilot.route(jsonb)'::regprocedure),'sha256'),'hex') not in ('920f120fee012737fb96885dc4f0ac7fb662d050129ac27c838456044f879cd1','04bdad43c3d2f031231eee50b7741f1bb18e79fa2a28963332f96d49785891b2') then raise exception 'Unexpected route version; aborting single-test upgrade';end if;end $guard$;
do $guard$ begin if encode(extensions.digest((select prosrc from pg_proc where oid='litakova_pilot.finalize(litakova_pilot.attempts,integer)'::regprocedure),'sha256'),'hex') not in ('09b482c9786fc69873d33492b31940f51cd6837a07a7e194181ccd6d08342161','00d853d8e06e002b1bcdba3fa608f343705ee2dfb695826dfbd4f70244975a3e') then raise exception 'Unexpected finalize version; aborting single-test upgrade';end if;end $guard$;
alter table litakova_pilot.settings add column if not exists assessment_test_id text references litakova_pilot.tests(id);
alter table litakova_pilot.settings add column if not exists assessment_group_id text references litakova_pilot.groups(id);
create index if not exists settings_assessment_test_idx on litakova_pilot.settings(assessment_test_id);
create index if not exists settings_assessment_group_idx on litakova_pilot.settings(assessment_group_id);
do $constraint$ begin if not exists(select 1 from pg_constraint where conrelid='litakova_pilot.settings'::regclass and conname='assessment_scope_pair') then alter table litakova_pilot.settings add constraint assessment_scope_pair check ((assessment_test_id is null)=(assessment_group_id is null));end if;end $constraint$;
create or replace function litakova_pilot.result_in_scope(owner_id text,test_id text,selected_test text,selected_group text) returns boolean
language sql stable security invoker set search_path='' as $$
 select (selected_test is null or test_id=selected_test) and
 (selected_group is null or exists(select 1 from litakova_pilot.users u where u.id=owner_id and u.group_id=selected_group and u.role='cadet'))
$$;
create or replace function litakova_pilot.shuffle_test(test jsonb) returns jsonb
language sql volatile security invoker set search_path='' as $$
 select (test-'questions')||jsonb_build_object('questions',
 (select jsonb_agg((qq.question-'answers')||jsonb_build_object('answers',
  (select jsonb_agg(aa.answer order by case when coalesce((test->>'randomizeAnswers')::boolean,false) then random() else aa.position::double precision end)
   from jsonb_array_elements(qq.question->'answers') with ordinality aa(answer,position)))
  order by case when coalesce((test->>'randomizeQuestions')::boolean,false) then random() else qq.position::double precision end)
 from jsonb_array_elements(test->'questions') with ordinality qq(question,position)))
$$;
create or replace function litakova_pilot.finalize(a litakova_pilot.attempts, duration integer) returns litakova_pilot.results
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
create or replace function litakova_pilot.route(request jsonb) returns jsonb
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
 if request->>'action' is distinct from 'api' or method not in ('GET','POST','DELETE') or path not like '/api/%' or jsonb_typeof(b) is distinct from 'object' then
  perform litakova_pilot.fail('BAD_REQUEST','Некоректний запит.'); end if;
 select assessment_test_id,assessment_group_id into selected_test,selected_group from litakova_pilot.settings;
 if method='GET' and path='/api/groups' then
  return jsonb_build_object('groups',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'revision',revision,'archived',false) order by name),'[]') from litakova_pilot.groups where selected_group is null or id=selected_group));
 end if;
 if method='POST' and path='/api/challenge' then
  wanted:=lower(trim(b->>'username'));
  if length(wanted) not between 1 and 80 or length(coalesce(b->>'groupName',''))>80 then perform litakova_pilot.fail('BAD_REQUEST','Перевірте логін та групу.'); end if;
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
 if path='/api/workspace' and method='GET' then
  revisions:=jsonb_build_object('groups',md5(coalesce((select jsonb_agg(jsonb_build_array(g.id,g.name,g.revision) order by g.id)::text from litakova_pilot.groups g where selected_group is null or g.id=selected_group),'[]')),
   'cadets',case when u.role='instructor' then md5(coalesce((select jsonb_agg(jsonb_build_array(c.id,c.username,c.full_name,c.group_id,c.active) order by c.id)::text from litakova_pilot.users c where c.role='cadet' and (selected_group is null or c.group_id=selected_group)),'[]')) else 'own' end,
   'tests',coalesce(selected_test,'all')||':'||(select coalesce(sum(revision),0)::text from litakova_pilot.tests where selected_test is null or id=selected_test),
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
  if not (u.role='cadet' and doc_key='training' or u.role='instructor' and doc_key='test-draft') then perform litakova_pilot.fail('FORBIDDEN','Ця чернетка недоступна.');end if;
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
  return jsonb_build_object('result',r.result,'review',r.review,'tableSynced',true);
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
  return jsonb_build_object('result',r.result,'review',r.review);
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
revoke all on function litakova_pilot.result_in_scope(text,text,text,text),litakova_pilot.shuffle_test(jsonb) from public,anon,authenticated;
grant execute on function litakova_pilot.result_in_scope(text,text,text,text),litakova_pilot.shuffle_test(jsonb) to service_role;
