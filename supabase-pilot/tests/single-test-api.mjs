import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
import {transport,credentials,root,C,uuid,saveEvidence} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Synthetic one-exam fixtures must stay local.');
const sql=text=>execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:text,encoding:'utf8'}).trim();
const quote=v=>"'"+String(v).replaceAll("'","''")+"'";
const group={id:'assessment-fixture-group',name:'Пробна група'},testId='assessment-fixture';
const users=credentials.users.slice(1,21);
sql(`insert into litakova_pilot.groups(id,name) values(${quote(group.id)},${quote(group.name)});
update litakova_pilot.users set group_id=${quote(group.id)} where id in (${users.map(u=>quote(u.id)).join(',')});
insert into litakova_pilot.tests(id,source)
select ${quote(testId)},jsonb_set(source||jsonb_build_object('id',${quote(testId)},'title','Пробний іспит — 50 питань','durationMinutes',60,'passingPercent',75,'maxPoints',100,'randomizeQuestions',true,'randomizeAnswers',true),'{questions}',(select jsonb_agg(q||jsonb_build_object('maxPoints',2) order by pos) from jsonb_array_elements(source->'questions') with ordinality x(q,pos))) from litakova_pilot.tests where id='pilot-exam-50';
update litakova_pilot.tests set source=jsonb_set(source,'{questions,0,answers,1,isCorrect}','true') where id=${quote(testId)};
update litakova_pilot.settings set assessment_test_id=${quote(testId)},assessment_group_id=${quote(group.id)};`);
const fixture={group,testId,users,teacher:credentials.users[0]};
fs.writeFileSync(path.join(root,'.private/single-test-fixture.json'),JSON.stringify(fixture),{mode:0o600});
const source=JSON.parse(sql(`select source from litakova_pilot.tests where id=${quote(testId)}`));fs.writeFileSync(path.join(root,'.private/single-test-fixture-source.json'),JSON.stringify(source),{mode:0o600});
const answers=Object.fromEntries(source.questions.map(q=>[q.id,q.answers.filter(a=>a.isCorrect).map(a=>a.id)]));
const net=transport(),{api}=net,checks=[];
const sign=u=>C.signIn(u.username,u.password,u.role==='cadet'?group.name:'',(p,b)=>api('POST',p,b,''));
async function check(name,fn){await fn();checks.push(name);console.log('PASS '+name);}
let teacher,cadet,started;
try{
 await check('The catalog and instructor roster contain exactly one exam and the selected cohort',async()=>{
  teacher=await sign(fixture.teacher);cadet=await sign(users[1]);const r=await api('GET','/api/workspace',{},teacher.token);
  assert.equal(r.changes.tests.length,1);assert.equal(r.changes.tests[0].id,testId);assert.equal(r.changes.cadets.length,20);assert.equal(r.resultTotal,0);assert.equal(r.capabilities.singleAssessment,true);
  assert.equal((await api('GET','/api/groups')).groups.length,1);
 });
 await check('Unselected tests are hidden and cannot be started directly',async()=>{
  await assert.rejects(()=>api('GET','/api/tests/pilot-exam-50',{},cadet.token),e=>e.code==='TEST_NOT_FOUND');
  await assert.rejects(()=>api('POST','/api/exam-session/start',{testId:'pilot-exam-50',deviceId:'device-'+uuid(),requestId:uuid()},cadet.token),e=>e.code==='TEST_NOT_FOUND');
 });
 await check('An account outside the cohort cannot start or download the selected exam',async()=>{
  const u=credentials.users[30],s=await C.signIn(u.username,u.password,credentials.group.name,(p,b)=>api('POST',p,b,''));
  assert.equal((await api('GET','/api/workspace',{},s.token)).changes.tests.length,0);
  await assert.rejects(()=>api('GET','/api/tests/'+testId,{},s.token),e=>e.code==='TEST_NOT_FOUND');
  await assert.rejects(()=>api('POST','/api/exam-session/start',{testId,deviceId:'device-'+uuid(),requestId:uuid()},s.token),e=>e.code==='TEST_NOT_FOUND');
 });
 await check('A shuffled server snapshot omits the key and keeps the same order when resumed',async()=>{
  started=await api('POST','/api/exam-session/start',{testId,deviceId:'device-'+uuid(),requestId:uuid()},cadet.token);
  const v=started.document.value;assert.ok(!JSON.stringify(v.test).includes('isCorrect'));assert.ok(!JSON.stringify(v.test).includes('explanation'));
  assert.deepEqual((await api('GET','/api/exam-session',{},cadet.token)).document.value.test,v.test);
  assert.equal(v.deadline-v.startedAt,3600000);
 });
 await check('Fifty complete answer sets score 100 points; retry keeps the same result',async()=>{
  const v=started.document.value,b={testId,submissionId:v.submissionId,deviceId:v.ownerId,fence:v.fence,expectedRevision:started.document.revision,requestId:uuid(),checkpoint:{answers,index:49,exitCount:0}};
  const r=await api('POST','/api/exam-session/finish',b,cadet.token);assert.equal(r.completion.result.score,100);assert.equal(r.completion.result.earnedPoints,100);assert.equal(r.completion.result.maxPoints,100);
  assert.equal((await api('POST','/api/exam-session/finish',b,cadet.token)).completion.result.id,r.completion.result.id);
  assert.equal((await api('GET','/api/workspace',{},teacher.token)).resultTotal,1);
 });
 await check('A partial two-answer selection receives zero points; weighted pass/fail is exact',async()=>{
  const s=await sign(users[2]),r=await api('POST','/api/exam-session/start',{testId,deviceId:'device-'+uuid(),requestId:uuid()},s.token),v=r.document.value;
  const selected={};for(let i=0;i<38;i++)selected[source.questions[i].id]=answers[source.questions[i].id];selected[source.questions[0].id]=answers[source.questions[0].id][0];
  const done=await api('POST','/api/exam-session/finish',{testId,submissionId:v.submissionId,deviceId:v.ownerId,fence:v.fence,expectedRevision:r.document.revision,requestId:uuid(),checkpoint:{answers:selected,index:49,exitCount:0}},s.token);
  assert.equal(done.completion.result.correct,37);assert.equal(done.completion.result.earnedPoints,74);assert.equal(done.completion.result.score,74);assert.equal(done.completion.result.passed,false);
 });
 saveEvidence('single-test-api',{date:new Date().toISOString(),syntheticOnly:true,checks});
}finally{net.close();}
