import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import {transport,C,uuid,saveEvidence,root} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Management mutations are local fixtures only.');
const sql=query=>execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:query,encoding:'utf8'}).trim();
const net=transport(),checks=[],prefix=uuid().slice(0,8),password='Synthetic-management-2026';
const teacherId='management-teacher-'+prefix,teacherPassword=await C.credential(password);
sql(`insert into litakova_pilot.users(id,username,full_name,role,password_salt,password_hash) values('${teacherId}','${teacherId}','Умовний інструктор','instructor','${teacherPassword.passwordSalt}','${teacherPassword.passwordHash}');update litakova_pilot.settings set catalog_enabled=true;`);
const api=async(method,path,body={},token='')=>{const r=await net.raw({...C.payload(method,path,token,body),catalogProtocol:1,managementProtocol:1});if(!r.ok)throw Object.assign(Error(r.error||r.code),{code:r.code});return r;};
const check=async(name,fn)=>{await fn();checks.push(name);console.log('PASS '+name);};
const reject=(fn,code)=>assert.rejects(fn,error=>error.code===code);
let teacher,group,other,students,learner,mixed,completion,exam;
const login=(username,groupName='')=>C.signIn(username,password,groupName,(p,b)=>api('POST',p,b));
const createTest=async(title,mode='training')=>{
 const draft={...C.newDraft(),title,mode,assignedGroups:[group.name],randomizeQuestions:false,randomizeAnswers:false,passingPercent:70,durationMinutes:10,
  questions:[{id:'0',type:'choice',text:'Умовний вибір',maxPoints:2,answers:[{id:'0',text:'Перший',isCorrect:true},{id:'0',text:'Другий',isCorrect:false}],explanation:''},{id:'0',type:'written',text:'Умовна письмова відповідь',maxPoints:3,rubric:'Приватний синтетичний зразок',answers:[],explanation:''}]};
 const made=(await api('POST','/api/instructor/tests',await C.publicationBody(draft,true),teacher.token)).test;
 return {...made,...(await api('POST','/api/instructor/tests/'+made.id+'/access',{scope:'all',open:true,expectedRevision:made.access.revision},teacher.token)).test};
};
try{
 teacher=await login(teacherId);
 await check('Instructors create distinct groups and duplicate names are rejected',async()=>{
  group=(await api('POST','/api/instructor/groups',{name:'Керування А '+prefix},teacher.token)).group;
  other=(await api('POST','/api/instructor/groups',{name:'Керування Б '+prefix},teacher.token)).group;
  await reject(()=>api('POST','/api/instructor/groups',{name:group.name.toLowerCase()},teacher.token),'ALREADY_EXISTS');
  const w=await api('GET','/api/workspace',{},teacher.token);assert.ok(w.changes.groups.some(g=>g.id===group.id));assert.ok(w.capabilities.cadetManagement&&w.capabilities.examControl&&w.capabilities.answerAmendments);
 });
 const hash=await C.credential(password),members=Array.from({length:4},(_,i)=>({fullName:'Умовний курсант '+i,username:'manage_'+prefix+'_'+i,groupName:group.name,...hash}));
 const batch={requestId:uuid(),users:members};
 await check('Excel batch creation is atomic and a lost acknowledgement safely replays',async()=>{
  const made=await api('POST','/api/instructor/users/import',batch,teacher.token);students=made.users;assert.equal(made.count,4);
  assert.deepEqual((await api('POST','/api/instructor/users/import',batch,teacher.token)).users,students);
  await reject(()=>api('POST','/api/instructor/users/import',{...batch,users:[{...members[0],fullName:'Інше ПІБ'}]},teacher.token),'REQUEST_CONFLICT');
  const name='new_'+prefix;
  await reject(()=>api('POST','/api/instructor/users/import',{requestId:uuid(),users:[{...members[0],username:name},members[1]]},teacher.token),'ALREADY_EXISTS');
  assert.equal(sql(`select count(*) from litakova_pilot.users where username='${name}'`),'0');
 });
 learner=await login(students[0].username,group.name);
 await check('Cadets and unauthenticated callers cannot administer people, progress or results',async()=>{
  for(const [method,path,body] of [['POST','/api/instructor/groups',{name:'Заборонено'}],['POST','/api/instructor/users/import',batch],['GET','/api/instructor/exam-control',{groupId:group.id,testId:'x'}],['GET','/api/instructor/results/x/amend',{}]]){
   await reject(()=>api(method,path,body,learner.token),'FORBIDDEN');await reject(()=>api(method,path,body),'SESSION_EXPIRED');
  }
 });
 await check('Archiving preserves users, blocks additions and supports revision-safe restoration',async()=>{
  const archived=(await api('POST','/api/instructor/groups/'+group.id+'/archive',{archived:true,expectedRevision:group.revision},teacher.token)).group;
  await reject(()=>api('POST','/api/instructor/users',{...members[0],username:'archive_'+prefix},teacher.token),'BAD_GROUP');
  await reject(()=>api('POST','/api/instructor/groups/'+group.id+'/archive',{archived:false,expectedRevision:group.revision},teacher.token),'REVISION_CONFLICT');
  group=(await api('POST','/api/instructor/groups/'+group.id+'/archive',{archived:false,expectedRevision:archived.revision},teacher.token)).group;
  await reject(()=>api('DELETE','/api/instructor/groups/'+group.id,{},teacher.token),'GROUP_NOT_EMPTY');
 });
 await check('Blocking revokes existing sessions immediately and preserves credentials and vault keys',async()=>{
  const before=sql(`select password_salt||':'||password_hash||':'||vault_key from litakova_pilot.users where id='${students[0].id}'`);
  await api('POST','/api/instructor/users/'+students[0].id+'/status',{active:false},teacher.token);
  await reject(()=>api('GET','/api/workspace',{},learner.token),'SESSION_EXPIRED');
  assert.equal(sql(`select password_salt||':'||password_hash||':'||vault_key from litakova_pilot.users where id='${students[0].id}'`),before);
  await api('POST','/api/instructor/users/'+students[0].id+'/status',{active:true},teacher.token);learner=await login(students[0].username,group.name);
 });
 await check('Password reset revokes sessions while preserving the private storage key',async()=>{
  const before=sql(`select vault_key from litakova_pilot.users where id='${students[0].id}'`),next=await C.credential(password);
  await api('POST','/api/instructor/users/'+students[0].id+'/password',next,teacher.token);
  await reject(()=>api('GET','/api/workspace',{},learner.token),'SESSION_EXPIRED');assert.equal(sql(`select vault_key from litakova_pilot.users where id='${students[0].id}'`),before);
  await reject(()=>api('POST','/api/instructor/users/'+teacher.user.id+'/password',next,teacher.token),'NOT_FOUND');learner=await login(students[0].username,group.name);
 });
 mixed=await createTest('Керування: письмова робота '+prefix);
 const started=await api('POST','/api/tests/'+mixed.id+'/start',{submissionId:'pc-'+uuid()},learner.token);
 await check('Transferred cadets retain old result groups and must finish active attempts first',async()=>{
  await reject(()=>api('POST','/api/instructor/users/'+students[0].id+'/group',{groupId:other.id,expectedGroupName:group.name},teacher.token),'ACTIVE_ATTEMPT');
  completion=await api('POST','/api/results',{testId:mixed.id,submissionId:started.submissionId,startPermit:started.startPermit,durationSeconds:30,
   answers:mixed.questions.map(q=>q.type==='written'?{questionId:q.id,text:'Оригінальний текст курсанта'}:{questionId:q.id,answerIds:[q.answers.find(a=>!a.isCorrect).id]})},learner.token);
  const moved=await api('POST','/api/instructor/users/'+students[0].id+'/group',{groupId:other.id,expectedGroupName:group.name},teacher.token);assert.equal(moved.user.groupName,other.name);
  assert.equal((await api('GET','/api/instructor/results/'+completion.result.id+'/review',{},teacher.token)).result.groupName,group.name);
  await reject(()=>api('GET','/api/workspace',{},learner.token),'SESSION_EXPIRED');
  await api('POST','/api/instructor/users/'+students[0].id+'/group',{groupId:group.id,expectedGroupName:other.name},teacher.token);learner=await login(students[0].username,group.name);
 });
 const resultPath='/api/instructor/results/'+completion.result.id,choice=mixed.questions[0],written=mixed.questions[1];
 const originalSnapshot=sql(`select source::text||answers::text from litakova_pilot.attempts where id='${started.submissionId}'`);
 let edit=await api('GET',resultPath+'/amend',{},teacher.token),amendBody;
 await check('Completed answers are corrected with a reason; originals and previous score remain immutable',async()=>{
  amendBody={answers:{...edit.answers,[choice.id]:[choice.answers.find(a=>a.isCorrect).id]},reason:'Уточнення синтетичної відповіді',expectedRevision:edit.expectedRevision,requestId:uuid()};
  const revised=await api('POST',resultPath+'/amend',amendBody,teacher.token);assert.equal(revised.result.correct,1);assert.equal(revised.result.earnedPoints,2);assert.equal(revised.answerRevision,1);
  assert.equal(sql(`select source::text||answers::text from litakova_pilot.attempts where id='${started.submissionId}'`),originalSnapshot);
  const history=await api('GET',resultPath+'/amendments',{},teacher.token);assert.equal(history.entries.length,1);assert.equal(history.entries[0].changedQuestions,1);assert.equal(history.entries[0].reason,amendBody.reason);
  assert.equal(sql(`select before_result->>'correct' from litakova_pilot.answer_amendments where result_id='${completion.result.id}'`),'0');
  assert.equal((await api('POST',resultPath+'/amend',amendBody,teacher.token)).answerRevision,1);
  await reject(()=>api('POST',resultPath+'/amend',{...amendBody,reason:'Інша причина'},teacher.token),'REQUEST_CONFLICT');
  await reject(()=>api('POST',resultPath+'/amend',{...amendBody,requestId:uuid()},teacher.token),'REVISION_CONFLICT');
 });
 await check('Grading leases prevent answer changes; changing written text invalidates only its old grade',async()=>{
  const lease=(await api('POST',resultPath+'/review-session',{action:'open',clientId:'management-check-pc'},teacher.token)).reviewSession;
  edit=await api('GET',resultPath+'/amend',{},teacher.token);
  await reject(()=>api('POST',resultPath+'/amend',{answers:{...edit.answers,[written.id]:'Уточнений текст'},reason:'Уточнення письмової відповіді',expectedRevision:edit.expectedRevision,requestId:uuid()},teacher.token),'REVIEW_IN_PROGRESS');
  const graded=await api('POST',resultPath+'/grade',{requestId:uuid(),expectedRevision:edit.expectedRevision,reviewLease:{clientId:'management-check-pc',leaseId:lease.leaseId},grades:[{questionId:written.id,points:3,comment:'Перевірено'}]},teacher.token);assert.equal(graded.result.score,100);
  edit=await api('GET',resultPath+'/amend',{},teacher.token);
  const corrected=await api('POST',resultPath+'/amend',{answers:{...edit.answers,[written.id]:'Уточнений текст'},reason:'Уточнення письмової відповіді',expectedRevision:edit.expectedRevision,requestId:uuid()},teacher.token);
  assert.equal(corrected.result.score,null);assert.equal(corrected.result.pendingWritten,1);assert.equal(corrected.result.earnedPoints,2);assert.equal(corrected.review.find(q=>q.type==='written').points,null);
 });
 await check('Original keys and amendment audit are never exposed before exam answer release',async()=>{
  await reject(()=>api('GET',resultPath+'/amendments',{},learner.token),'FORBIDDEN');
  assert.equal(sql("select has_table_privilege('anon','litakova_pilot.answer_amendments','select') or has_table_privilege('authenticated','litakova_pilot.admin_receipts','select') or has_table_privilege('service_role','litakova_pilot.answer_amendments','update')"),'f');
 });
 await check('Cadet cards include historical results and idempotent instructor-only notes',async()=>{
  const note={requestId:uuid(),text:'Умовна примітка інструктора'};
  const path='/api/instructor/cadets/'+students[0].id;
  await api('POST',path+'/notes',note,teacher.token);await api('POST',path+'/notes',note,teacher.token);
  const card=await api('GET',path,{},teacher.token);assert.equal(card.cadetCardProtocol,1);assert.equal(card.notes.length,1);assert.ok(card.results.some(r=>r.id===completion.result.id));
  await reject(()=>api('GET',path,{},learner.token),'FORBIDDEN');
 });
 exam=await createTest('Керування: панель іспиту '+prefix,'exam');
 await check('Exam panel tracks saved progress, expiry and completion without leaking answers',async()=>{
  const one=await login(students[1].username,group.name),two=await login(students[2].username,group.name);
  let panel=await api('GET','/api/instructor/exam-control',{groupId:group.id,testId:exam.id},teacher.token);assert.equal(panel.counts.notStarted,4);
  const active=await api('POST','/api/exam-session/start',{testId:exam.id,deviceId:'management-exam-device',requestId:uuid()},one.token);
  panel=await api('GET','/api/instructor/exam-control',{groupId:group.id,testId:exam.id},teacher.token);assert.equal(panel.counts.inProgress,1);
  sql(`update litakova_pilot.attempts set answers=jsonb_build_object('${exam.questions[0].id}',jsonb_build_array('${exam.questions[0].answers[0].id}')),revision=revision+1 where user_id='${one.user.id}' and test_id='${exam.id}'`);
  panel=await api('GET','/api/instructor/exam-control',{groupId:group.id,testId:exam.id},teacher.token);assert.equal(panel.rows.find(r=>r.userId===one.user.id).answeredCount,1);
  const unchanged=await api('GET','/api/instructor/exam-control',{groupId:group.id,testId:exam.id,knownRevision:panel.revision},teacher.token);assert.equal(unchanged.unchanged,true);assert.equal(unchanged.rows,null);
  assert.ok(!/"(?:answers|source|review|correctAnswerIds|isCorrect|passwordHash|vault_key)"/.test(JSON.stringify(panel)));
  sql(`update litakova_pilot.attempts set deadline=now()-interval '1 second' where user_id='${one.user.id}' and test_id='${exam.id}'`);
  panel=await api('GET','/api/instructor/exam-control',{groupId:group.id,testId:exam.id},teacher.token);assert.equal(panel.counts.expired,1);
  sql(`select litakova_pilot.finalize(a,60) from litakova_pilot.attempts a where user_id='${one.user.id}' and test_id='${exam.id}'`);
  panel=await api('GET','/api/instructor/exam-control',{groupId:group.id,testId:exam.id},teacher.token);assert.equal(panel.counts.completed,1);assert.equal(panel.counts.notStarted,3);
 });
 await check('Group-specific test access uses the actual learner group and keeps other cohorts closed',async()=>{
  let test=await createTest('Керування: різні групи '+prefix,'exam');
  await api('POST','/api/instructor/tests/assign',{tests:[{testId:test.id,expectedDescription:test.description}],groupIds:[group.id,other.id]},teacher.token);
  test=(await api('GET','/api/instructor/tests/'+test.id+'/access',{},teacher.token)).test;
  test=(await api('POST','/api/instructor/tests/'+test.id+'/access',{scope:'all',open:false,expectedRevision:test.access.revision},teacher.token)).test;
  test=(await api('POST','/api/instructor/tests/'+test.id+'/access',{scope:'group',groupId:other.id,open:true,expectedRevision:test.access.revision},teacher.token)).test;
  const otherUser=(await api('POST','/api/instructor/users',{fullName:'Інша група',username:'different_'+prefix,groupName:other.name,...await C.credential(password)},teacher.token)).user;
  const outside=await login(otherUser.username,other.name);
  assert.equal((await api('GET','/api/tests/'+test.id,{},outside.token)).test.access.open,true);
  assert.equal((await api('GET','/api/tests/'+test.id,{},learner.token)).test.access.open,false);
  await reject(()=>api('POST','/api/exam-session/start',{testId:test.id,deviceId:'closed-cohort-device',requestId:uuid()},learner.token),'TEST_CLOSED');
  const report=await api('GET','/api/instructor/reports/results',{groupId:other.id,testId:test.id},teacher.token);assert.equal(report.cadets.length,1);assert.equal(report.cadets[0].id,otherUser.id);
 });
 fs.writeFileSync(path.join(root,'.private/management-fixture.json'),JSON.stringify({teacher:{username:teacherId,password,role:'instructor'},group,other,students,completedId:completion.result.id,exam,mixed}),{mode:0o600});
 saveEvidence('management-api',{date:new Date().toISOString(),syntheticOnly:true,passed:checks.length,checks});
}finally{net.close();}
