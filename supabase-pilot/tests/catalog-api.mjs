import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
import {transport,C,root,uuid,credentials,saveEvidence} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Catalog mutation fixtures are local only.');
const f=JSON.parse(fs.readFileSync(path.join(root,'.private/single-test-fixture.json'))),net=transport(),checks=[];
const sql=query=>execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:query,encoding:'utf8'}).trim();
sql(`update litakova_pilot.tests set managed=true where id='assessment-fixture';update litakova_pilot.settings set catalog_enabled=true;`);
const api=async(method,p,b={},token='')=>{const r=await net.raw({...C.payload(method,p,token,b),catalogProtocol:1});if(!r.ok)throw Object.assign(Error(r.error||r.code),{code:r.code,response:r});return r;};
const sign=u=>C.signIn(u.username,u.password,u.role==='cadet'?f.group.name:'',(p,b)=>api('POST',p,b));
const check=async(name,work)=>{await work();checks.push(name);console.log('PASS '+name);};
const reject=(work,code)=>assert.rejects(work,e=>e.code===code);
const draft=(title,mode='training',written=true)=>({...C.newDraft(),title,mode,durationMinutes:60,passingPercent:75,randomizeQuestions:false,randomizeAnswers:false,assignedGroups:[f.group.name],questions:[{id:'0',type:'choice',text:'Синтетичне питання',maxPoints:2,rubric:'',explanation:'Умовне пояснення',answers:[{id:'0',text:'Перший',isCorrect:true},{id:'0',text:'Другий',isCorrect:true},{id:'0',text:'Третій',isCorrect:false}]},...(written?[{id:'0',type:'written',text:'Умовна письмова відповідь',maxPoints:3,rubric:'Закритий зразок для інструктора',explanation:'',answers:[]}]:[])]});
const create=async(d,teacher,published=true,id='')=>{const body=await C.publicationBody({...d,replacesId:id},published);return {body,...await api('POST',id?'/api/instructor/tests/'+id+'/replace':'/api/instructor/tests',body,teacher.token)};};
const access=async(t,teacher,open=true,scope='all')=>({...t,...(await api('POST','/api/instructor/tests/'+t.id+'/access',{scope,groupId:scope==='group'?f.group.id:'',open,expectedRevision:t.access.revision},teacher.token)).test});
const answers=t=>Object.fromEntries(t.questions.map(q=>[q.id,q.type==='written'?'Текст курсанта':q.answers.filter(a=>a.isCorrect).map(a=>a.id)]));
let teacher,student,training,body,opened,completed,exam,examStarted,examStudent,oldGrade;
try{
 teacher=await sign(f.teacher);student=await sign(f.users[4]);
 await check('The new catalog exposes only managed tests and the selected cohort; old clients retain one assessment',async()=>{
  const w=await api('GET','/api/workspace',{},teacher.token);assert.equal(w.capabilities.catalogManagement,true);assert.equal(w.changes.tests.length,1);assert.equal(w.changes.cadets.length,20);
  const legacy=await net.api('GET','/api/workspace',{},teacher.token);assert.equal(legacy.capabilities.singleAssessment,true);assert.equal(legacy.changes.tests.length,1);
  await reject(()=>api('POST','/api/instructor/tests',{},student.token),'FORBIDDEN');
 });
 await check('Creating a mixed test validates questions, generates stable unique IDs and starts closed',async()=>{
  const r=await create(draft('Тест створення'),teacher);training=r.test;body=r.body;assert.equal(training.questions.length,2);assert.equal(training.maxPoints,5);assert.equal(training.access.open,false);assert.equal(training.randomizeQuestions,false);
  assert.notEqual(training.questions[0].id,training.questions[1].id);assert.equal(new Set(training.questions[0].answers.map(a=>a.id)).size,3);
  assert.equal((await api('GET','/api/workspace',{},teacher.token)).changes.tests.length,2);
  await reject(()=>net.api('GET','/api/tests/'+training.id,{},student.token),'TEST_NOT_FOUND');
 });
 await check('A lost publication acknowledgement replays one test; a changed payload cannot reuse its request key',async()=>{
  assert.equal((await api('POST','/api/instructor/tests',body,teacher.token)).test.id,training.id);
  await reject(()=>api('POST','/api/instructor/tests',{...body,title:'Інша назва'},teacher.token),'REQUEST_CONFLICT');
  await reject(()=>api('POST','/api/tests/'+training.id+'/start',{submissionId:'pc-'+uuid()},student.token),'TEST_CLOSED');
 });
 await check('Group access uses revisions, rejects a foreign group and opens only the selected cohort',async()=>{
  const state=await api('GET','/api/instructor/tests/'+training.id+'/access',{},teacher.token);assert.equal(state.groups.length,1);assert.deepEqual(state.test.access.groups,{});
  await reject(()=>api('POST','/api/instructor/tests/'+training.id+'/access',{scope:'group',groupId:'foreign',open:true,expectedRevision:training.access.revision},teacher.token),'FORBIDDEN');
  training=await access(training,teacher,true,'group');assert.equal(training.access.defaultOpen,false);
  assert.equal((await api('GET','/api/tests/'+training.id,{},student.token)).test.access.open,true);
  await reject(()=>api('POST','/api/instructor/tests/'+training.id+'/access',{scope:'all',open:false,expectedRevision:1},teacher.token),'REVISION_CONFLICT');
 });
 await check('Training omits answer keys and rubrics; written work is saved as pending rather than an incorrect final grade',async()=>{
  opened=await api('POST','/api/tests/'+training.id+'/start',{submissionId:'pc-'+uuid()},student.token);assert.ok(!/"(?:isCorrect|rubric|explanation)"/.test(JSON.stringify(opened.test)));
  const selected=answers(training),submission={testId:training.id,submissionId:opened.submissionId,startPermit:opened.startPermit,durationSeconds:120,answers:training.questions.map(q=>q.type==='written'?{questionId:q.id,text:selected[q.id]}:{questionId:q.id,answerIds:selected[q.id]})};
  completed=await api('POST','/api/results',submission,student.token);C.validateResult(completed.result,student.user.id,training.id);assert.equal(completed.result.score,null);assert.equal(completed.result.passed,null);assert.equal(completed.result.pendingWritten,1);assert.equal(completed.result.earnedPoints,2);
  assert.equal((await api('POST','/api/results',submission,student.token)).result.id,completed.result.id);
  assert.equal(completed.review.find(q=>q.type==='written').rubric,undefined);
 });
 await check('Two instructor PCs cannot grade the same work concurrently; stale or missing leases are rejected',async()=>{
  const p='/api/instructor/results/'+completed.result.id+'/review-session',one=await api('POST',p,{action:'open',clientId:'instructor-pc-one'},teacher.token);
  assert.equal(one.reviewSession.state,'owned');assert.equal((await api('POST',p,{action:'open',clientId:'instructor-pc-two'},teacher.token)).reviewSession.state,'busy');
  await reject(()=>api('POST','/api/instructor/results/'+completed.result.id+'/grade',{expectedRevision:0,requestId:uuid(),grades:[]},student.token),'FORBIDDEN');
  await reject(()=>api('POST','/api/instructor/results/'+completed.result.id+'/grade',{expectedRevision:0,requestId:uuid(),grades:[]},teacher.token),'REVIEW_LEASE_EXPIRED');
  const q=training.questions.find(q=>q.type==='written'),grade={expectedRevision:0,requestId:uuid(),grades:[{questionId:q.id,points:2,comment:'Зараховано частково'}],reviewLease:{clientId:'instructor-pc-one',leaseId:one.reviewSession.leaseId}};
  const graded=await api('POST','/api/instructor/results/'+completed.result.id+'/grade',grade,teacher.token);assert.equal(graded.result.score,80);assert.equal(graded.result.earnedPoints,4);assert.equal(graded.result.pendingWritten,0);assert.equal(graded.result.gradingStatus,'graded');
  assert.equal((await api('POST','/api/instructor/results/'+completed.result.id+'/grade',grade,teacher.token)).result.gradingRevision,1);
  await reject(()=>api('POST','/api/instructor/results/'+completed.result.id+'/grade',{...grade,grades:[{questionId:q.id,points:3,comment:''}]},teacher.token),'REQUEST_CONFLICT');oldGrade=graded;
  const reopened=await api('POST',p,{action:'open',clientId:'instructor-pc-two'},teacher.token);assert.equal(reopened.reviewSession.state,'owned');
  await reject(()=>api('POST','/api/instructor/results/'+completed.result.id+'/grade',{...grade,requestId:uuid(),reviewLease:{clientId:'instructor-pc-two',leaseId:reopened.reviewSession.leaseId}},teacher.token),'REVISION_CONFLICT');
  await api('POST',p,{action:'release',clientId:'instructor-pc-two',leaseId:reopened.reviewSession.leaseId},teacher.token);
 });
 await check('A grade change invalidates cached workspace results without changing the result count',async()=>{
  const w=await api('GET','/api/workspace',{},student.token);assert.equal(w.changes.results.find(r=>r.id===completed.result.id).score,80);assert.ok(w.revisions.results.endsWith(':1'));
 });
 await check('Editing creates a fresh closed version and archives the original while preserving its accepted grade',async()=>{
  const replacement=await create(draft('Оновлена версія'),teacher,true,training.id);assert.notEqual(replacement.test.id,training.id);assert.equal(replacement.test.access.open,false);
  assert.equal((await api('POST','/api/instructor/tests/'+training.id+'/replace',replacement.body,teacher.token)).test.id,replacement.test.id);
  assert.equal((await api('GET','/api/workspace',{},teacher.token)).changes.tests.some(t=>t.id===training.id),false);
  assert.deepEqual(await api('GET','/api/results/'+completed.result.id+'/review',{},teacher.token),oldGrade);
 });
 await check('Cloud drafts remain instructor-only and cannot be opened to cadets before publication',async()=>{
  const r=await create(draft('Хмарна чернетка','exam',false),teacher,false);assert.equal(r.test.published,false);
  assert.equal((await api('GET','/api/workspace',{},student.token)).changes.tests.some(t=>t.id===r.test.id),false);
  await reject(()=>access(r.test,teacher),'TEST_CLOSED');
 });
 await check('Question-bank entries preserve both question types and are inaccessible to cadets',async()=>{
  const saved=await api('POST','/api/instructor/question-bank',{category:'Навчальна',difficulty:'medium',question:training.questions[1]},teacher.token);assert.equal(saved.question.question.type,'written');
  const bank=await api('GET','/api/instructor/question-bank',{},teacher.token);assert.equal(bank.questions.length,1);assert.equal(bank.questions[0].question.rubric,training.questions[1].rubric);
  await reject(()=>api('GET','/api/instructor/question-bank',{},student.token),'FORBIDDEN');
 });
 await check('Bulk assignment applies exact groups and rejects conflicting descriptions atomically',async()=>{
  const t=(await create(draft('Призначення','training',false),teacher)).test;
  const r=await api('POST','/api/instructor/tests/assign',{tests:[{testId:t.id,expectedDescription:t.description}],groupIds:[f.group.id]},teacher.token);assert.equal(r.assignedCount,1);
  await reject(()=>api('POST','/api/instructor/tests/assign',{tests:[{testId:t.id,expectedDescription:'Застарілий опис'}],groupIds:[f.group.id]},teacher.token),'REVISION_CONFLICT');
 });
 await check('A running exam retains its original snapshot and grading key while an instructor edits the catalog version',async()=>{
  examStudent=await sign(f.users[6]);exam=(await create(draft('Іспит версій','exam',false),teacher)).test;exam=await access(exam,teacher);
  examStarted=await api('POST','/api/exam-session/start',{testId:exam.id,deviceId:'exam-device-'+uuid(),requestId:uuid()},examStudent.token);
  const replacement=await create({...draft('Іспит версій — новий','exam',false),questions:[{...draft('q','exam',false).questions[0],text:'Оновлене питання'}]},teacher,true,exam.id);assert.notEqual(replacement.test.id,exam.id);
  const v=examStarted.document.value,done=await api('POST','/api/exam-session/finish',{testId:exam.id,submissionId:v.submissionId,deviceId:v.ownerId,fence:v.fence,expectedRevision:examStarted.document.revision,requestId:uuid(),checkpoint:{answers:answers(exam),index:0,exitCount:0}},examStudent.token);
  assert.equal(done.completion.result.score,100);assert.equal(done.completion.reviewAvailable,false);assert.deepEqual(done.completion.review,[]);
  const view=await api('GET','/api/results/'+done.completion.result.id+'/review',{},teacher.token);assert.equal(view.review[0].questionText,exam.questions[0].text);
 });
 await check('Answer publication affects one exam, cannot reopen an exposed key and leaves other exams hidden',async()=>{
  const fresh=(await api('GET','/api/tests/'+exam.id,{},teacher.token)).test;
  const r=await api('POST','/api/assessment/answers/release',{testId:exam.id,expectedRevision:fresh.access.revision},teacher.token);assert.equal(r.test.answersReleased,true);
  const done=(await api('GET','/api/workspace',{},examStudent.token)).changes.results.find(r=>r.testId===exam.id);
  assert.equal((await api('GET','/api/results/'+done.id+'/review',{},examStudent.token)).review.length,1);
  const others=(await api('GET','/api/workspace',{},teacher.token)).changes.tests.filter(t=>t.mode==='exam');assert.ok(others.every(t=>!t.answersReleased));
  let exposed=(await create(draft('Іспит закриття групи','exam',false),teacher)).test;exposed=await access(exposed,teacher,true,'group');
  const closed=await api('POST','/api/assessment/answers/release',{testId:exposed.id,expectedRevision:exposed.access.revision},teacher.token);assert.deepEqual(closed.test.access.groups,{});assert.equal(closed.test.access.defaultOpen,false);
  const newcomer=await sign(f.users[7]);await reject(()=>api('POST','/api/exam-session/start',{testId:exposed.id,deviceId:'fresh-'+uuid(),requestId:uuid()},newcomer.token),'TEST_CLOSED');
  await reject(()=>access(closed.test,teacher,true),'ANSWERS_ALREADY_RELEASED');
 });
 await check('Excel reports cover the catalog and a chosen historical test without leaking questions or credentials',async()=>{
  const report=await api('GET','/api/instructor/reports/results',{},teacher.token);assert.equal(report.cadets.length,20);assert.ok(report.tests.length>=2);assert.ok(!/"(?:isCorrect|questions|rubric|passwordHash|passwordSalt)"/.test(JSON.stringify(report)));
  const single=await api('GET','/api/assessment/report',{testId:training.id},teacher.token);assert.equal(single.test.id,training.id);assert.equal(single.results.length,1);assert.equal(single.results[0].score,80);
  await reject(()=>api('GET','/api/instructor/reports/results',{},student.token),'FORBIDDEN');
 });
 await check('Deletion hides a test while its historical result and review remain available',async()=>{
  const r=await api('DELETE','/api/instructor/tests/'+training.id,{},teacher.token);assert.equal(r.deleted,true);assert.deepEqual(await api('GET','/api/results/'+completed.result.id+'/review',{},teacher.token),oldGrade);
 });
 await check('A 200-question UTF-8 draft larger than a Sheets cell publishes as one closed, complete server version',async()=>{
  const d=draft('Великий тест','exam',false);d.questions=Array.from({length:200},(_,i)=>({...d.questions[0],text:'Питання '+i+' '+'т'.repeat(390),explanation:'п'.repeat(600)}));
  const r=await create(d,teacher,false);assert.equal(r.test.questionCount,200);assert.equal(r.test.questions.length,200);assert.equal(r.test.maxPoints,400);assert.equal(new Set(r.test.questions.map(q=>q.id)).size,200);
 });
 await check('Malformed tests cannot create partial catalog rows or bypass server-side field validation',async()=>{
  const d=draft('Некоректний','exam',false),valid=await C.publicationBody(d,true),before=sql('select count(*) from litakova_pilot.tests');
  const invalid=[{...valid,title:''},{...valid,mode:null},{...valid,passingPercent:'bad'},{...valid,questions:[]},{...valid,questions:[{...valid.questions[0],maxPoints:101}]},{...valid,questions:[{...valid.questions[0],answers:[{text:'x',isCorrect:'true'},{text:'y',isCorrect:false}]}]}];
  for(const body of invalid)await reject(()=>api('POST','/api/instructor/tests',body,teacher.token),'BAD_TEST');assert.equal(sql('select count(*) from litakova_pilot.tests'),before);
 });
 saveEvidence('catalog-api',{date:new Date().toISOString(),syntheticOnly:true,checks});
 fs.writeFileSync(path.join(root,'.private/catalog-fixture.json'),JSON.stringify({...f,catalogTests:true}),{mode:0o600});
}finally{net.close();}
