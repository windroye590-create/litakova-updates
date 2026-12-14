// Isolated Apps Script, PC account sync and real editor publication handler.
import assert from 'node:assert/strict';
import {audit,C,model,install} from './storage-recovery/support.mjs';
import {createAccountSync} from '../web/account-sync.js';

const {api,check,finish}=audit('edited-training');
const {context,instructorToken:teacher,credential,regressionTest,regressionBody}=model;
const group=api('POST','/api/instructor/groups',teacher,{name:'Перевірка збережених версій'}).group;
const register=username=>api('POST','/api/register','',{
 username,groupId:group.id,fullName:'Синтетичний Курсант',...credential('synthetic-only-edit-training')
});
const owner=register('edit-training-owner'),other=register('edit-training-other');
const path=test=>'/api/instructor/tests/'+test.id+'/replace';
const startPath=test=>'/api/tests/'+test.id+'/start';
const begin=test=>api('POST',startPath(test),owner.token,{submissionId:'pc-'+crypto.randomUUID()});
const replace=(test,title)=>api('POST',path(test),teacher,{
 title,mode:'training',requestId:crypto.randomUUID(),published:true,accessProtocol:1,
 questions:[{text:'Інше запитання',answers:[{text:'Варіант 1',isCorrect:false},{text:'Варіант 2',isCorrect:true}]}]
}).test;
const reject=(fn,code)=>assert.throws(fn,e=>e.code===code);
const original=regressionTest('Початкове тренування',50);
const run=begin(original);
const completed={...regressionBody(original,run.submissionId),startPermit:run.startPermit};
const resume={resumeProtocol:1,submissionId:run.submissionId,startPermit:run.startPermit};
const readDraft=()=>api('GET','/api/account-state/document',teacher,{key:'test-draft'}).document;
const editorUser=api('GET','/api/workspace',teacher).user;
function editor(draft){
 const a={draft,capabilities:{chunkedTests:true,writtenTests:true,testAccess:true}};
 const S={session:{token:teacher,user:editorUser}};
 const captured=[],calls=[];
 const box=install({S,C,structuredClone,account:()=>a,instructor:()=>true,id:C.id,page:'editor',working:false,
  render:()=>{},toast:t=>captured.push(t),persist:async()=>{},refresh:async()=>{},cloudRenderNeeded:false,
  rpc:async(m,p,b,t)=>{calls.push(p);return api(m,p,t,b);}
 },['publish','accountDocuments','applyAccountDocument']);
 const sync=box.accountSync=createAccountSync({session:()=>S.session,account:()=>a,snapshot:box.accountDocuments,
  apply:box.applyAccountDocument,rpc:(...args)=>box.rpc(...args),persist:box.persist});
 return {a,box,sync,captured,calls};
}
const draft=C.draftFrom(original,String(original.id));draft.title='Редагування';
const first=editor(draft),second=editor(null);
try{
 await check('An old draft request cannot archive a published test or add a new test',()=>{
  const n=context.listTests_(false).length;
  reject(()=>api('POST',path(original),teacher,C.draftAPI(draft,false)),'UPDATE_REQUIRED');
  assert.equal(context.listTests_(false).length,n);
  assert.equal(context.isArchivedTest_(context.getTestById_(original.id)),false);
 });
 await check('An offline save retains the edit and cannot report success',async()=>{
  const send=first.box.rpc;
  first.box.rpc=async()=>{throw Object.assign(Error('offline'),{code:'NETWORK'});};
  await assert.rejects(first.box.publish(false),/offline/);
  first.box.rpc=send;assert.equal(first.captured.length,0);assert.equal(first.a.draft,draft);
  assert.equal(first.box.page,'editor');assert.equal(first.box.working,false);
 });
 await check('A lost acknowledgement is recoverable and the next PC keeps the original publication link',async()=>{
  const send=first.box.rpc;let dropped=false;
  first.box.rpc=async(...args)=>{
   const reply=await send(...args);
   if(!dropped&&args[0]==='POST'){dropped=true;throw Object.assign(Error('lost reply'),{code:'NETWORK'});}
   return reply;
  };
  await assert.rejects(first.box.publish(false),/lost reply/);
  assert.ok(dropped);assert.equal(first.captured.length,0);
  const revision=readDraft().revision;
  first.box.rpc=send;await first.box.publish(false);await second.sync.sync(true);
  assert.equal(readDraft().revision,revision);assert.equal(first.captured.length,1);
  assert.deepEqual(second.a.draft,draft);assert.equal(first.calls.some(p=>p.includes('/instructor/tests')),false);
  assert.equal(api('GET','/api/tests/'+original.id,other.token).test.title,original.title);
 });
 await check('Concurrent edits remain in conflict without changing the public catalog',async()=>{
  first.a.draft.title='Локальне редагування';second.a.draft.title='Віддалене редагування';
  await second.box.publish(false);
  await assert.rejects(first.box.publish(false),/іншому ПК/);
  assert.equal(first.a.draft.title,'Локальне редагування');assert.equal(readDraft().value.title,second.a.draft.title);
  assert.equal(first.captured.length,1);assert.equal(context.isArchivedTest_(context.getTestById_(original.id)),false);
 });
 await check('Only explicit publication replaces a test, including edits saved on another PC',async()=>{
  await second.box.publish(true);assert.equal(second.a.draft,null);
  assert.equal(second.calls.filter(p=>p===path(original)).length,1);
  assert.ok(context.isArchivedTest_(context.getTestById_(original.id)));
  const edited=context.listTests_(false).find(t=>t.replacesId===String(original.id));
  assert.equal(edited.title,'Віддалене редагування');assert.ok(edited.published);
  replace(edited,'Третя версія');
 });
}finally{first.sync.reset();second.sync.reset();}
await check('No new attempt, normal question download or unsigned submission can use the old version',()=>{
 reject(()=>begin(original),'TEST_NOT_FOUND');
 reject(()=>api('GET','/api/tests/'+original.id,owner.token),'TEST_NOT_FOUND');
 reject(()=>api('POST','/api/results',owner.token,{...completed,startPermit:undefined}),'TEST_NOT_FOUND');
 reject(()=>api('POST','/api/results',other.token,completed),'INVALID_START_PERMIT');
 reject(()=>api('POST',startPath(original),other.token,resume),'INVALID_START_PERMIT');
 reject(()=>api('POST',startPath(original),owner.token,{...resume,submissionId:'pc-'+crypto.randomUUID()}),'INVALID_START_PERMIT');
});
await check('Account checkpoints and a confirmed resume work across multiple replacements without disclosing answer keys',()=>{
 const value={...run,answers:{[original.questions[0].id]:original.questions[0].answers[0].id}};
 const body={key:'training',value,expectedRevision:0,requestId:crypto.randomUUID()};
 reject(()=>api('POST','/api/account-state/document',other.token,body),'INVALID_START_PERMIT');
 assert.deepEqual(api('POST','/api/account-state/document',owner.token,body).document.value,value);
 const saved=api('POST',startPath(original),owner.token,resume);
 assert.equal(saved.replacedTraining,true);assert.equal(saved.startPermit,run.startPermit);
 assert.equal(saved.test.questions.length,50);assert.equal(saved.test.questions[0].id,original.questions[0].id);
 assert.doesNotMatch(JSON.stringify(saved.test),/isCorrect|explanation|rubric/);
});
await check('A queued completion is scored against the original 50 questions exactly once',()=>{
 const submit=()=>api('POST','/api/results',owner.token,completed);
 const r=submit().result;assert.equal(r.correct,50);assert.equal(r.total,50);
 assert.equal(submit().result.id,r.id);assert.equal(api('GET','/api/my-results',owner.token).results.length,1);
 reject(()=>api('POST',startPath(original),owner.token,resume),'ALREADY_COMPLETED');
});
await check('A deleted test cannot be resumed, checkpointed or submitted with its old permit',()=>{
 const t=regressionTest('Видалений тест'),w=begin(t);replace(t,'Заміна перед видаленням');
 api('DELETE','/api/instructor/tests/'+t.id,teacher);
 reject(()=>api('POST',startPath(t),owner.token,{...w,resumeProtocol:1}),'TEST_NOT_FOUND');
 reject(()=>api('POST','/api/results',owner.token,{...regressionBody(t,w.submissionId),startPermit:w.startPermit}),'TEST_NOT_FOUND');
 reject(()=>api('POST','/api/account-state/document',owner.token,{key:'training',value:{...w,answers:{}},requestId:crypto.randomUUID(),expectedRevision:1}),'NOT_FOUND');
});
await check('A running timed exam still grades its original 50 answers after publication',()=>{
 const originalExam=api('POST','/api/instructor/tests',teacher,{
  title:'Іспит 50',mode:'exam',durationMinutes:60,questions:original.questions,published:true
 }).test;
 const deviceId=crypto.randomUUID();
 const exam=(action,body)=>api('POST','/api/exam-session/'+action,other.token,{
  examPauseProtocol:1,examSyncProtocol:1,deviceId,requestId:crypto.randomUUID(),...body
 });
 const {document}=exam('start',{testId:originalExam.id});
 replace(originalExam,'Нова версія після старту');
 const answers=Object.fromEntries(originalExam.questions.map(q=>[q.id,q.answers[0].id]));
 const response=exam('finish',{submissionId:document.value.submissionId,expectedRevision:document.revision,
  fence:document.value.fence,pauseRevision:document.value.pauseRevision,checkpoint:{answers,index:49,exitCount:0}});
 assert.equal(response.completion.result.correct,50);
 assert.equal(response.completion.result.total,50);
});
finish();
