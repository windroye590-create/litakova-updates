import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {execFileSync,spawn} from 'node:child_process';
import {transport,root,C,uuid,saveEvidence} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Admission/release race fixtures are local only.');
const f=JSON.parse(fs.readFileSync(path.join(root,'.private/single-test-fixture.json')));
const source=JSON.parse(fs.readFileSync(path.join(root,'.private/single-test-fixture-source.json')));
const answers=Object.fromEntries(source.questions.map(q=>[q.id,q.answers.filter(a=>a.isCorrect).map(a=>a.id)]));
const net=transport(),parallel=transport(),api=net.api,checks=[];
const sign=u=>C.signIn(u.username,u.password,u.role==='cadet'?f.group.name:'',(p,b)=>api('POST',p,b,''));
const start=s=>api('POST','/api/exam-session/start',{testId:f.testId,deviceId:'release-test-'+uuid(),requestId:uuid()},s.token);
const finish=(s,r,selected=answers)=>{const v=r.document.value;return api('POST','/api/exam-session/finish',{testId:f.testId,submissionId:v.submissionId,deviceId:v.ownerId,fence:v.fence,expectedRevision:r.document.revision,requestId:uuid(),checkpoint:{answers:selected,index:49,exitCount:0}},s.token);};
async function check(name,work){await work();checks.push(name);console.log('PASS '+name);}
let teacher,a,b,c,d,doneA,startedB,startedD,revision,released;
try{
 teacher=await sign(f.teacher);[a,b,c,d]=await Promise.all(f.users.slice(10,14).map(sign));
 await check('The fresh instructor report contains the whole cohort and only the selected exam',async()=>{
  const r=await api('GET','/api/assessment/report',{},teacher.token);assert.equal(r.reportProtocol,1);assert.equal(r.cadets.length,20);assert.equal(r.test.id,f.testId);assert.ok(r.results.every(v=>v.testId===f.testId));revision=r.test.access.revision;
  assert.ok(!/"(?:passwordHash|passwordSalt|questions|isCorrect|correctAnswerIds)"/.test(JSON.stringify(r)));
  await assert.rejects(()=>api('GET','/api/assessment/report',{},a.token),e=>e.code==='FORBIDDEN');
 });
 await check('Cadets receive the immediate grade but no keys through finish, discovery, either review path or replay',async()=>{
  const s=await start(a);doneA=await finish(a,s);assert.equal(doneA.completion.result.score,100);assert.equal(doneA.completion.reviewAvailable,false);assert.deepEqual(doneA.completion.review,[]);
  assert.deepEqual((await finish(a,s)).completion.review,[]);
  assert.deepEqual((await api('GET','/api/exam-session',{},a.token)).completion.review,[]);
  for(const prefix of ['/api/results/','/api/instructor/results/']){
   const r=await api('GET',prefix+doneA.completion.result.id+'/review',{},a.token);assert.equal(r.reviewAvailable,false);assert.deepEqual(r.review,[]);
  }
  const teacherView=await api('GET','/api/results/'+doneA.completion.result.id+'/review',{},teacher.token);assert.equal(teacherView.review.length,50);
 });
 await check('A cadet cannot publish keys and a running exam prevents teacher publication',async()=>{
  await assert.rejects(()=>api('POST','/api/assessment/answers/release',{testId:f.testId,expectedRevision:revision},a.token),e=>e.code==='FORBIDDEN');
  startedB=await start(b);
  assert.equal((await api('GET','/api/assessment/report',{},teacher.token)).test.activeAttempts,1);
  await assert.rejects(()=>api('POST','/api/assessment/answers/release',{testId:f.testId,expectedRevision:revision},teacher.token),e=>e.code==='ACTIVE_EXAMS');
  const r=await api('GET','/api/assessment/report',{},teacher.token);assert.equal(r.test.answersReleased,false);assert.equal(r.test.access.open,true);
  await finish(b,startedB);
 });
 await check('Expired checkpoints remain pending until the instructor closes the exam',async()=>{
  startedD=await start(d);const v=startedD.document.value,selected=Object.fromEntries(Object.entries(answers).slice(0,12));
  await api('POST','/api/exam-session/save',{testId:f.testId,submissionId:v.submissionId,deviceId:v.ownerId,fence:v.fence,expectedRevision:startedD.document.revision,requestId:uuid(),checkpoint:{answers:selected,index:12,exitCount:0}},d.token);
  execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:`update litakova_pilot.attempts set started_at=now()-interval '61 minutes',deadline=now()-interval '1 minute' where id='${v.submissionId}';`,encoding:'utf8'});
  assert.equal((await api('GET','/api/assessment/report',{},teacher.token)).test.activeAttempts,0);
 });
 await check('Admission and publication serialize: either the new start wins or admission is closed',async()=>{
  const [entry,publish]=await Promise.allSettled([start(c),parallel.api('POST','/api/assessment/answers/release',{testId:f.testId,expectedRevision:revision},teacher.token)]);
  if(entry.status==='fulfilled'){
   assert.equal(publish.status,'rejected');assert.equal(publish.reason.code,'ACTIVE_EXAMS');await finish(c,entry.value,{});
   released=await api('POST','/api/assessment/answers/release',{testId:f.testId,expectedRevision:revision},teacher.token);
  }else{assert.equal(entry.reason.code,'TEST_CLOSED');assert.equal(publish.status,'fulfilled');released=publish.value;}
  assert.equal(released.released,true);assert.equal(released.test.access.open,false);assert.equal(released.test.answersReleased,true);
 });
 await check('Publication is idempotent, closes new admission, reveals only authorized work and grades expired answers',async()=>{
  const again=await api('POST','/api/assessment/answers/release',{testId:f.testId,expectedRevision:revision},teacher.token);assert.equal(again.test.access.revision,released.test.access.revision);
  const view=await api('GET','/api/results/'+doneA.completion.result.id+'/review',{},a.token);assert.equal(view.reviewAvailable,true);assert.equal(view.review.length,50);
  assert.equal((await api('GET','/api/exam-session',{},a.token)).completion.review.length,50);
  await assert.rejects(()=>api('GET','/api/results/'+doneA.completion.result.id+'/review',{},b.token),e=>e.code==='NOT_FOUND');
  const expired=await api('GET','/api/exam-session',{},d.token);assert.equal(expired.completion.result.correct,12);assert.equal(expired.completion.result.earnedPoints,24);assert.equal(expired.completion.result.durationSeconds,3600);
  const fresh=await sign(f.users[14]);await assert.rejects(()=>start(fresh),e=>e.code==='TEST_CLOSED');
  const w=await api('GET','/api/workspace',{},teacher.token);assert.equal(w.changes.tests[0].answersReleased,true);
 });
 await check('An expired finish commits while publication waits for its attempt row, without an FK-lock deadlock',async()=>{
  const sql=q=>execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:q,encoding:'utf8'}).trim();
  const next='release-lock-fixture';sql(`insert into litakova_pilot.tests(id,source) select '${next}',jsonb_set(source,'{id}','"${next}"') from litakova_pilot.tests where id='${f.testId}';update litakova_pilot.settings set assessment_test_id='${next}';`);
  const student=await sign(f.users[15]),opened=await api('POST','/api/exam-session/start',{testId:next,deviceId:'finish-race-'+uuid(),requestId:uuid()},student.token),v=opened.document.value;
  sql(`update litakova_pilot.attempts set started_at=now()-interval '61 minutes',deadline=now()-interval '1 minute' where id='${v.submissionId}';`);
  const child=spawn('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{stdio:['pipe','pipe','pipe']});
  let output='',err='';child.stdout.on('data',b=>output+=b);child.stderr.on('data',b=>err+=b);
  const closed=new Promise(resolve=>child.once('close',resolve));
  const until=async test=>{const end=Date.now()+7000;while(!test()){if(Date.now()>end)throw Error('Expected database lock state did not occur');await new Promise(r=>setTimeout(r,20));}};
  try{
   child.stdin.write(`begin;select id from litakova_pilot.attempts where id='${v.submissionId}' for update;select 'attempt-locked';\n`);
   await until(()=>output.includes('attempt-locked'));
   const publishing=parallel.api('POST','/api/assessment/answers/release',{testId:next,expectedRevision:1},teacher.token);
   await until(()=>sql("select exists(select 1 from pg_stat_activity where pid<>pg_backend_pid() and wait_event_type='Lock' and query like '%/api/assessment/answers/release%')")==='t');
   const body={testId:next,submissionId:v.submissionId,deviceId:v.ownerId,fence:v.fence,expectedRevision:opened.document.revision,requestId:uuid(),checkpoint:{answers:{},index:0,exitCount:0}};
   const payload=JSON.stringify(C.payload('POST','/api/exam-session/finish',student.token,body)).replaceAll("'","''");
   child.stdin.end(`select public.litakova_pilot_api('${payload}'::jsonb);commit;\n`);
   assert.equal(await closed,0,err);const published=await publishing;assert.equal(published.released,true);
   const value=JSON.parse(output.split('\n').find(line=>line.startsWith('{')));assert.equal(value.ok,true);assert.equal(value.completion.result.score,0);
   assert.equal((await api('GET','/api/exam-session',{},student.token)).completion.result.id,value.completion.result.id);
  }finally{if(!child.stdin.destroyed)child.stdin.end('rollback;\n\\q\n');}
 });
 saveEvidence('review-release',{date:new Date().toISOString(),syntheticOnly:true,parallelDatabaseConnections:true,checks});
}finally{net.close();parallel.close();}
