-- This integration probe creates only synthetic records inside one rolled-back
-- transaction. It never changes an existing account, test or accepted result.
begin;
do $qa$
declare teacher_id text:=gen_random_uuid()::text;teacher_token text:=encode(extensions.gen_random_bytes(32),'hex');
 cadet_token text:=encode(extensions.gen_random_bytes(32),'hex');salt text:=encode(extensions.gen_random_bytes(16),'base64');hash text:=encode(extensions.gen_random_bytes(32),'base64');
 r jsonb;g jsonb;g2 jsonb;member jsonb;body jsonb;test jsonb;opened jsonb;finished jsonb;edited jsonb;exam jsonb;
 request jsonb:=jsonb_build_object('action','api','catalogProtocol',1,'managementProtocol',1);
 original_answers jsonb;vault text;
begin
 insert into litakova_pilot.users(id,username,full_name,role,password_salt,password_hash)
 values(teacher_id,'qa-'||teacher_id,'Synthetic transaction probe','instructor',salt,hash);
 insert into litakova_pilot.sessions(token_hash,user_id) values(encode(extensions.digest(teacher_token,'sha256'),'hex'),teacher_id);
 request:=request||jsonb_build_object('token',teacher_token);
 g:=public.litakova_pilot_api(request||jsonb_build_object('method','POST','path','/api/instructor/groups','body',jsonb_build_object('name','QA-A-'||teacher_id)))->'group';
 g2:=public.litakova_pilot_api(request||jsonb_build_object('method','POST','path','/api/instructor/groups','body',jsonb_build_object('name','QA-B-'||teacher_id)))->'group';
 if g->>'id' is null or g2->>'id' is null then raise exception 'QA: groups';end if;
 body:=jsonb_build_object('requestId',gen_random_uuid()::text,'users',jsonb_build_array(jsonb_build_object('fullName','Synthetic candidate','username','cadet-'||teacher_id,'groupName',g->>'name','passwordSalt',salt,'passwordHash',hash)));
 r:=public.litakova_pilot_api(request||jsonb_build_object('method','POST','path','/api/instructor/users/import','body',body));member:=r->'users'->0;
 if r->>'count'<>'1' or member->>'id' is null then raise exception 'QA: roster';end if;
 r:=public.litakova_pilot_api(request||jsonb_build_object('method','POST','path','/api/instructor/users/import','body',body));
 if r->'users'->0->>'id' is distinct from member->>'id' then raise exception 'QA: roster retry';end if;
 insert into litakova_pilot.sessions(token_hash,user_id) values(encode(extensions.digest(cadet_token,'sha256'),'hex'),member->>'id');
 select vault_key into vault from litakova_pilot.users where id=member->>'id';
 body:=jsonb_build_object('requestId','pc-test-'||encode(extensions.gen_random_bytes(32),'hex'),'title','Synthetic probe','description','',
  'mode','training','published',true,'passingPercent',70,'questions',jsonb_build_array(jsonb_build_object('id','0','type','choice','text','Synthetic choice','maxPoints',1,'explanation','',
   'answers',jsonb_build_array(jsonb_build_object('id','0','text','First','isCorrect',true),jsonb_build_object('id','0','text','Second','isCorrect',false)))));
 test:=public.litakova_pilot_api(request||jsonb_build_object('method','POST','path','/api/instructor/tests','body',body))->'test';
 r:=public.litakova_pilot_api(request||jsonb_build_object('method','POST','path','/api/instructor/tests/'||(test->>'id')||'/access','body',jsonb_build_object('scope','all','open',true,'expectedRevision',(test->'access'->>'revision')::integer)));
 if r->>'ok'<>'true' then raise exception 'QA: test access';end if;
 opened:=public.litakova_pilot_api(request||jsonb_build_object('token',cadet_token,'method','POST','path','/api/tests/'||(test->>'id')||'/start','body',jsonb_build_object('submissionId','pc-'||gen_random_uuid()::text)));
 finished:=public.litakova_pilot_api(request||jsonb_build_object('token',cadet_token,'method','POST','path','/api/results','body',jsonb_build_object('testId',test->>'id','submissionId',opened->>'submissionId','startPermit',opened->>'startPermit','durationSeconds',10,
  'answers',jsonb_build_array(jsonb_build_object('questionId',test->'questions'->0->>'id','answerIds',jsonb_build_array(test->'questions'->0->'answers'->1->>'id'))))));
 if finished->'result'->>'score'<>'0' then raise exception 'QA: submission';end if;
 select answers into original_answers from litakova_pilot.attempts where id=opened->>'submissionId';
 edited:=public.litakova_pilot_api(request||jsonb_build_object('method','POST','path','/api/instructor/results/'||(finished->'result'->>'id')||'/amend','body',jsonb_build_object('requestId',gen_random_uuid()::text,'reason','Synthetic audit check','expectedRevision',0,
  'answers',jsonb_build_object(test->'questions'->0->>'id',jsonb_build_array(test->'questions'->0->'answers'->0->>'id')))));
 if edited->'result'->>'score'<>'100' or edited->>'answerRevision'<>'1' then raise exception 'QA: correction';end if;
 if original_answers is distinct from (select answers from litakova_pilot.attempts where id=opened->>'submissionId') then raise exception 'QA: original overwritten';end if;
 if not exists(select 1 from litakova_pilot.answer_amendments where result_id=finished->'result'->>'id' and before_result->>'score'='0' and after_result->>'score'='100') then raise exception 'QA: amendment audit';end if;
 body:=body||jsonb_build_object('requestId','pc-test-'||encode(extensions.gen_random_bytes(32),'hex'),'mode','exam','durationMinutes',10);
 exam:=public.litakova_pilot_api(request||jsonb_build_object('method','POST','path','/api/instructor/tests','body',body))->'test';
 r:=public.litakova_pilot_api(request||jsonb_build_object('method','GET','path','/api/instructor/exam-control','body',jsonb_build_object('testId',exam->>'id','groupId',g->>'id')));
 if r->'counts'->>'notStarted'<>'1' then raise exception 'QA: exam control';end if;
 r:=public.litakova_pilot_api(request||jsonb_build_object('token',cadet_token,'method','GET','path','/api/instructor/exam-control','body',jsonb_build_object('testId',exam->>'id','groupId',g->>'id')));
 if r->>'code'<>'FORBIDDEN' then raise exception 'QA: instructor boundary';end if;
 r:=public.litakova_pilot_api(request||jsonb_build_object('method','POST','path','/api/instructor/users/'||(member->>'id')||'/group','body',jsonb_build_object('groupId',g2->>'id','expectedGroupName',g->>'name')));
 if r->>'transferred'<>'true' or r->'user'->>'groupName' is distinct from g2->>'name' then raise exception 'QA: transfer';end if;
 if (select result->>'groupName' from litakova_pilot.results where id=finished->'result'->>'id') is distinct from g->>'name' then raise exception 'QA: historical group';end if;
 r:=public.litakova_pilot_api(request||jsonb_build_object('method','POST','path','/api/instructor/users/'||(member->>'id')||'/password','body',jsonb_build_object('passwordSalt',salt,'passwordHash',hash)));
 if r->>'saved'<>'true' or vault is distinct from (select vault_key from litakova_pilot.users where id=member->>'id') then raise exception 'QA: password reset';end if;
 if exists(select 1 from litakova_pilot.sessions where user_id=member->>'id') then raise exception 'QA: sessions';end if;
end $qa$;
rollback;
select 'PASS: live management, answer correction and progress probe rolled back; no synthetic records retained' as verification;
