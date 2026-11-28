import assert from 'node:assert/strict';
import {transport,login,uuid,C,answerMap,finishBody,credentials,saveEvidence} from './support.mjs';
import {readWorkspace} from '../../source/web/workspace.js';
import {createExamSession} from '../../source/web/exam-session.js';
const net=transport(),{api}=net,checks=[];
async function check(name,work){await work();checks.push(name);console.log('PASS '+name);}
const rejection=(work,code)=>assert.rejects(work,error=>error.code===code,error=>String(error));
let cadet,other,teacher,training;
try{
 await check('Real PBKDF2/HMAC challenge login for cadet and instructor',async()=>{cadet=await login(api,2);other=await login(api,3);teacher=await login(api,0);assert.equal(cadet.user.role,'cadet');assert.equal(teacher.user.role,'instructor');});
 await check('Wrong passwords and consumed challenges cannot authenticate',async()=>{
  const u=credentials.users[4],body={username:u.username,groupName:credentials.group.name};
  const challenge=await api('POST','/api/challenge',body);
  await rejection(()=>api('POST','/api/login',{...body,nonce:challenge.nonce,proof:'invalid'}),'BAD_CREDENTIALS');
  await rejection(async()=>api('POST','/api/login',{...body,nonce:challenge.nonce,proof:await C.proof(u.password,challenge.salt,challenge.nonce)}),'BAD_CREDENTIALS');
 });
 await check('Unauthenticated workspace and key requests are rejected',async()=>{
  for(const p of ['/api/workspace','/api/local-storage/key'])await rejection(()=>api('GET',p),'SESSION_EXPIRED');
 });
 await check('Existing frontend validates the workspace; no answer keys leak',async()=>{
  const w=readWorkspace(await api('GET','/api/workspace',{},cadet.token),cadet);assert.ok(w.capabilities.fastTestStart);assert.ok(!w.changes.cadets);
  const t=await api('GET','/api/tests/pilot-exam-50',{},cadet.token);
  assert.ok(!JSON.stringify(t).includes('isCorrect'));assert.ok(!JSON.stringify(t).includes('explanation'));
 });
 await check('A closed test cannot start; instructor cannot impersonate a cadet',async()=>{
  await rejection(()=>api('POST','/api/tests/pilot-closed/start',{submissionId:'pc-'+uuid()},cadet.token),'TEST_CLOSED');
  await rejection(()=>api('POST','/api/tests/pilot-training-50/start',{submissionId:'pc-'+uuid()},teacher.token),'FORBIDDEN');
 });
 await check('Training starts once; a lost acknowledgement returns the same permit',async()=>{
  const body={submissionId:'pc-'+uuid()};training=await api('POST','/api/tests/pilot-training-50/start',body,cadet.token);
  const retry=await api('POST','/api/tests/pilot-training-50/start',body,cadet.token);assert.equal(retry.startPermit,training.startPermit);
  await rejection(()=>api('POST','/api/tests/pilot-training-50/start',{submissionId:'pc-'+uuid()},cadet.token),'ATTEMPT_EXISTS');
 });
 await check('Server documents enforce revisions, ownership and request idempotency',async()=>{
  const value={test:training.test,submissionId:training.submissionId,startPermit:training.startPermit,answers:{[training.test.questions[0].id]:training.test.questions[0].answers[0].id},index:0,userId:cadet.user.id};
  const body={key:'training',value,expectedRevision:0,requestId:uuid()};const d=await api('POST','/api/account-state/document',body,cadet.token);assert.equal(d.document.revision,1);
  assert.equal((await api('POST','/api/account-state/document',body,cadet.token)).document.revision,1);
  await rejection(()=>api('POST','/api/account-state/document',{...body,value:{...value,index:1}},cadet.token),'REQUEST_CONFLICT');
  await rejection(()=>api('POST','/api/account-state/document',{...body,requestId:uuid()},cadet.token),'REVISION_CONFLICT');
  assert.equal((await api('GET','/api/account-state/document',{key:'training'},other.token)).document.value,null);
 });
 let result;
 await check('Fifty answers grade and commit; repeated delivery preserves the original result',async()=>{
  const body=finishBody(training);const first=await api('POST','/api/results',body,cadet.token);result=first.result;C.validateResult(result,cadet.user.id,training.test.id);assert.equal(result.score,100);assert.equal(first.review.length,50);
  const retry=await api('POST','/api/results',finishBody(training,true),cadet.token);assert.deepEqual(retry.result,result);assert.deepEqual(retry.review,first.review);
  await rejection(()=>api('POST','/api/results',{...body,startPermit:'forged'},cadet.token),'INVALID_START_PERMIT');
 });
 await check('A cadet cannot read another cadet’s review or workspace results',async()=>{
  await rejection(()=>api('GET','/api/results/'+result.id+'/review',{},other.token),'NOT_FOUND');
  const w=await api('GET','/api/workspace',{},other.token);assert.ok(w.changes.results.every(r=>r.userId===other.user.id));
  assert.equal((await api('GET','/api/instructor/results/'+result.id+'/review',{},teacher.token)).result.id,result.id);
 });
 await check('The unchanged exam controller starts, saves, transfers and fences the old PC',async()=>{
  let state={},snapshot=null;const device1='device-'+uuid(),device2='device-'+uuid();
  const controller=(account,deviceId,completed)=>createExamSession({session:()=>cadet,account:()=>account,deviceId:()=>deviceId,
   rpc:(method,path,body,token)=>api(method,path,body,token),persist:async()=>{snapshot=structuredClone(account);},now:()=>performance.now(),completed});
  const one=controller(state,device1,async()=>{});await one.start('pilot-resume');assert.ok(one.owned());
  state.run.answers=answerMap(state.run.test);await one.sync();assert.equal(Object.keys(snapshot.run.answers).length,50);const deadline=state.run.deadline;
  let twoState={},completion;const two=controller(twoState,device2,async reply=>{completion=reply;});await two.discover();assert.ok(!two.owned());await two.claim();assert.ok(two.owned());assert.equal(twoState.run.deadline,deadline);assert.equal(Object.keys(twoState.run.answers).length,50);
  state.run.answers={};await rejection(()=>one.sync(),'EXAM_TAKEN');await two.finish();assert.equal(completion.result.score,100);assert.equal(twoState.run,null);
  const recovered=await api('GET','/api/exam-session',{},cadet.token);assert.equal(recovered.completion.result.id,completion.result.id);
 });
 await check('Native legacy authorization is bound to account, session and request nonce',async()=>{
  const nonce='a'.repeat(64);let reply=await net.raw({action:'local-storage-authorize',userId:cadet.user.id,token:cadet.token,nonce});assert.equal(reply.localStorageAuthorization,nonce);
  reply=await net.raw({action:'local-storage-authorize',userId:other.user.id,token:cadet.token,nonce});assert.equal(reply.code,'FORBIDDEN');
 });
 saveEvidence(process.env.PILOT_LIVE==='1'?'live-core':'local-core',{date:new Date().toISOString(),backend:process.env.PILOT_LIVE==='1'?'Supabase Edge + PostgreSQL':'local PostgreSQL 17',checks,requestCount:net.requests.length});
} finally {net.close();}
