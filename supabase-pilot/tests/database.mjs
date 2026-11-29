// Destructive fixture adjustments are confined to the named local container.
import assert from 'node:assert/strict';
import {execFileSync,spawnSync} from 'node:child_process';
import {transport,login,uuid,answerMap,saveEvidence} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Fixture mutation tests run only in local PostgreSQL.');
const sql=query=>execFileSync('docker',['exec','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres','-c',query],{encoding:'utf8'}).trim();
const net=transport(),{api}=net,checks=[];
async function check(name,work){await work();checks.push(name);console.log('PASS '+name);}
try{
 await check('Anon/authenticated cannot invoke the privileged RPC or read private tables',async()=>{
  for(const role of ['anon','authenticated'])for(const query of ["select public.litakova_pilot_api('{}'::jsonb)",'select * from litakova_pilot.users']){
   const r=spawnSync('docker',['exec','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres','-c','set role '+role+';'+query],{encoding:'utf8'});assert.notEqual(r.status,0);assert.match(r.stderr,/permission denied/);
  }
  const counts=sql("select count(*)||','||count(*) filter(where relrowsecurity) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='litakova_pilot' and relkind='r'");assert.equal(counts,'11,11');
 });
 const cadet=await login(api,5),other=await login(api,6);
 let attempt;
 await check('Unknown answers, duplicate choices and out-of-range indices never persist',async()=>{
  const reply=await api('POST','/api/exam-session/start',{testId:'pilot-deadline',deviceId:'device-'+uuid(),requestId:uuid()},cadet.token);attempt=reply.document;
  const v=attempt.value,first=v.test.questions[0];const body={submissionId:v.submissionId,deviceId:v.ownerId,fence:v.fence,expectedRevision:attempt.revision,requestId:uuid(),checkpoint:{answers:{[first.id]:['invalid']},index:0,exitCount:0}};
  for(const bad of [body,{...body,checkpoint:{...body.checkpoint,answers:{[first.id]:[first.answers[0].id,first.answers[0].id]}}},{...body,checkpoint:{answers:{},index:200,exitCount:0}}]){
   await assert.rejects(()=>api('POST','/api/exam-session/save',bad,cadet.token),e=>e.code==='BAD_REQUEST');
  }
  const unchanged=(await api('GET','/api/exam-session',{},cadet.token)).document;assert.equal(unchanged.revision,attempt.revision);assert.deepEqual(unchanged.value.answers,{});
  await assert.rejects(()=>api('POST','/api/exam-session/finish',body,other.token),e=>e.code==='EXAM_REPLACED');
 });
 await check('A server deadline excludes late answers and ignores the client’s claimed elapsed time',async()=>{
  const v=attempt.value,first=v.test.questions[0],checkpoint={answers:{[first.id]:first.answers[0].id},index:0,exitCount:0};
  const save=await api('POST','/api/exam-session/save',{submissionId:v.submissionId,deviceId:v.ownerId,fence:v.fence,expectedRevision:attempt.revision,requestId:uuid(),checkpoint},cadet.token);
  sql("update litakova_pilot.attempts set started_at=now()-interval '31 minutes',deadline=now()-interval '1 minute' where user_id='pilot-cadet-5' and test_id='pilot-deadline'");
  const finished=await api('POST','/api/exam-session/finish',{submissionId:v.submissionId,deviceId:v.ownerId,fence:v.fence,expectedRevision:save.document.revision,requestId:uuid(),durationSeconds:1,checkpoint:{...checkpoint,answers:answerMap(v.test)}},cadet.token);
  assert.equal(finished.completion.result.correct,1);assert.equal(finished.completion.result.durationSeconds,1800);
 });
 await check('Two correct choices require the exact set; client flags cannot change the grade',async()=>{
  sql("update litakova_pilot.tests set source=jsonb_set(source,'{questions,0,answers,1,isCorrect}','true'),revision=revision+1 where id='pilot-training-200'");
  const s=await api('POST','/api/tests/pilot-training-200/start',{submissionId:'pc-'+uuid()},cadet.token);
  const answers=s.test.questions.map((q,i)=>({questionId:q.id,...(i===0?{answerIds:[q.answers[1].id,q.answers[0].id]}:{answerId:q.answers[0].id}),isCorrect:false}));
  const r=await api('POST','/api/results',{...s,testId:s.test.id,answers,durationSeconds:30},cadet.token);assert.equal(r.result.correct,200);assert.equal(r.result.score,100);
  sql("update litakova_pilot.tests set source=jsonb_set(source,'{questions,0,answers,1,isCorrect}','false'),revision=revision+1 where id='pilot-training-200'");
 });
 await check('Expired sessions cannot retrieve the vault key or authorize native migration',async()=>{
  sql("update litakova_pilot.sessions set expires_at=now()-interval '1 second' where user_id='pilot-cadet-5'");
  await assert.rejects(()=>api('GET','/api/local-storage/key',{},cadet.token),e=>e.code==='SESSION_EXPIRED');
  assert.equal((await net.raw({action:'local-storage-authorize',userId:cadet.user.id,token:cadet.token,nonce:'f'.repeat(64)})).code,'FORBIDDEN');
 });
 saveEvidence('local-database',{date:new Date().toISOString(),backend:'local PostgreSQL 17 using the deployment schema',checks});
}finally{net.close();}
