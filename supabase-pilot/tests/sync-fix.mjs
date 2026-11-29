// Exercise the generated desktop synchronization module against real Postgres.
// No real user, draft, result, or online project is used by this suite.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';
import {createAccountSync} from '../build/client/web/account-sync.js';
import {transport,C,uuid,saveEvidence,root} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Synchronization fixtures are local only.');
const sql=query=>execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:query,encoding:'utf8'}).trim();
const net=transport(),checks=[],controllers=[];
const username='sync-fix-'+uuid(),password='Synthetic-sync-password',credential=await C.credential(password);
sql(`insert into litakova_pilot.users(id,username,full_name,role,password_salt,password_hash) values('${username}','${username}','Synthetic sync instructor','instructor','${credential.passwordSalt}','${credential.passwordHash}');`);
const api=async(method,path,body={},token='')=>{const r=await net.raw({...C.payload(method,path,token,body),catalogProtocol:1,managementProtocol:1});if(!r.ok)throw Object.assign(Error(r.error||r.code),{code:r.code});return r;};
const teacher=await C.signIn(username,password,'',(p,b)=>api('POST',p,b));
const copy=x=>JSON.parse(JSON.stringify(x));
const check=async(name,fn)=>{await fn();checks.push(name);console.log('PASS '+name);};
function computer(state={},hook=null){
 const account={draft:null,...state};let current={...teacher},intercept=hook;
 const sync=createAccountSync({session:()=>current,account:()=>account,snapshot:a=>({'test-draft':a.draft}),apply:(key,value,a)=>{a.draft=value;},persist:async()=>{},delay:60000,pollInterval:30000,now:()=>100000,
  rpc:async(m,p,b,t)=>intercept?intercept(m,p,b,t):api(m,p,b,t)});
 controllers.push(sync);return {account,sync,hook:value=>{intercept=value;},logout:()=>{current=null;sync.reset();}};
}
const getDoc=()=>api('GET','/api/account-state/document',{key:'test-draft'},teacher.token).then(r=>r.document);
const local={title:'Synthetic ordered draft',description:'Синтетичний текст',published:false,questions:[{text:'Питання',id:'q1',maxPoints:2,answers:[{text:'Перший',id:'a1',isCorrect:true},{text:'Другий',id:'a2',isCorrect:false}]}]};
const one=computer({draft:copy(local)}),two=computer();
try{
 await check('A real JSONB acknowledgement with reordered nested keys is accepted',async()=>{
  await one.sync.sync(true);assert.equal(one.sync.status().error,'');assert.equal(one.sync.status().pending,0);
  const stored=await getDoc();assert.notEqual(JSON.stringify(stored.value),JSON.stringify(local));assert.deepEqual(stored.value,local);
 });
 await check('A second PC restores exactly the same draft without a phantom pending change',async()=>{
  await two.sync.sync(true);assert.deepEqual(two.account.draft,local);assert.equal(two.sync.status().pending,0);assert.equal(two.sync.status().conflicts.length,0);
  const revision=(await getDoc()).revision;await two.sync.sync(true);assert.equal((await getDoc()).revision,revision);
 });
 await check('Existing state left by the old false-acknowledgement error recovers without clearing the draft',async()=>{
  const stored=await getDoc(),recovery=computer({draft:copy(local),pcSync:{revisions:{},shadow:{},requests:{'test-draft':{expectedRevision:0,requestId:stored.requestId,digest:'legacy-order-dependent-digest'}},conflicts:{},cursor:'0'}});
  await recovery.sync.sync(true);assert.equal(recovery.sync.status().error,'');assert.equal(recovery.sync.status().pending,0);assert.deepEqual(recovery.account.draft,local);assert.equal((await getDoc()).revision,stored.revision);
 });
 await check('Unsaved edits bypass the clean polling cooldown while unchanged polling remains throttled',async()=>{
  const revision=(await getDoc()).revision;one.account.draft.title='A new edit during the polling cooldown';await one.sync.sync();assert.equal((await getDoc()).revision,revision+1);assert.equal(one.sync.status().pending,0);
  const count=net.requests.length;await one.sync.sync();assert.equal(net.requests.length,count);
 });
 await check('Typing during an upload leaves newer text pending instead of falsely acknowledging it',async()=>{
  let release,entered;const gate=new Promise(r=>release=r),started=new Promise(r=>entered=r);
  one.account.draft.title='Uploaded snapshot';one.hook(async(m,p,b,t)=>{if(m==='POST'){entered();await gate;}return api(m,p,b,t);});
  const flight=one.sync.sync(true);await started;one.account.draft.title='Typed while uploading';release();await flight;
  assert.equal((await getDoc()).value.title,'Uploaded snapshot');assert.equal(one.sync.status().pending,1);
  one.hook(null);await one.sync.sync(true);assert.equal((await getDoc()).value.title,'Typed while uploading');assert.equal(one.sync.status().pending,0);
 });
 await check('A lost acknowledgement plus newer local typing replays safely without a false conflict',async()=>{
  const revision=(await getDoc()).revision;one.account.draft.title='Committed but unacknowledged';let dropped=false;
  one.hook(async(m,p,b,t)=>{const reply=await api(m,p,b,t);if(m==='POST'&&!dropped){dropped=true;throw Object.assign(Error('Synthetic lost acknowledgement'),{code:'NETWORK'});}return reply;});
  await one.sync.sync(true);one.account.draft.title='Newer local text after lost acknowledgement';one.hook(null);await one.sync.sync(true);
  assert.equal(one.sync.status().error,'');assert.equal(one.sync.status().conflicts.length,0);assert.equal(one.sync.status().pending,0);assert.equal((await getDoc()).value.title,one.account.draft.title);assert.equal((await getDoc()).revision,revision+2);
 });
 await check('A real edit from a second PC still creates a conflict and preserves both versions',async()=>{
  await two.sync.sync(true);one.account.draft.title='Version A';two.account.draft.title='Version B';await one.sync.sync(true);await two.sync.sync(true);
  assert.equal(two.account.draft.title,'Version B');assert.equal((await getDoc()).value.title,'Version A');assert.equal(two.sync.status().conflicts.length,1);
  await two.sync.resolve('test-draft','local');assert.equal((await getDoc()).value.title,'Version B');assert.equal(two.account.syncBackups[0].value.title,'Version A');await one.sync.sync(true);
 });
 await check('A genuinely changed acknowledgement payload is rejected and remains recoverable',async()=>{
  one.account.draft.title='Value that must not be replaced';one.hook(async(m,p,b,t)=>{const reply=await api(m,p,b,t);if(m==='POST')reply.document.value.title='Synthetic corrupted acknowledgement';return reply;});
  await one.sync.sync(true);assert.match(one.sync.status().error,/не підтвердив/);assert.equal(one.account.draft.title,'Value that must not be replaced');assert.equal(one.sync.status().pending,1);
  one.hook(null);await one.sync.sync(true);assert.equal(one.sync.status().pending,0);assert.equal(one.account.draft.title,'Value that must not be replaced');
 });
 await check('Question and answer array order remains significant',async()=>{
  const revision=(await getDoc()).revision;one.account.draft.questions[0].answers.reverse();await one.sync.sync(true);assert.equal((await getDoc()).revision,revision+1);assert.equal((await getDoc()).value.questions[0].answers[0].id,'a2');
 });
 await check('Deletion and null values synchronize without phantom rewrites',async()=>{
  one.account.draft=null;await one.sync.sync(true);await two.sync.sync(true);assert.equal((await getDoc()).value,null);assert.equal(two.account.draft,null);assert.equal(one.sync.status().pending,0);
 });
 saveEvidence('sync-fix',{date:new Date().toISOString(),syntheticOnly:true,passed:checks.length,checks,backend:'actual PostgreSQL JSONB',client:'generated Supabase account-sync.js'});
 fs.writeFileSync(path.join(root,'.private/sync-fix-fixture.json'),JSON.stringify({teacher:{username,password,role:'instructor'}}),{mode:0o600});
}finally{for(const c of controllers)c.reset();net.close();}
