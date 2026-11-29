import assert from 'node:assert/strict';
import {createExamSession} from '../client/exam-session.js';
import {saveEvidence} from './support.mjs';

const checks=[];
const check=async(name,work)=>{await work();checks.push(name);console.log('PASS '+name);};
function computer(remaining=20000){
 let time=1000,server=100000,revision=1,failDisk=false,failNetwork=false,hold=null;
 const session={token:'test-session',user:{id:'student',role:'cadet'}},account={},calls=[],durable=[];
 let remote={test:{id:'test',mode:'exam',questions:[{id:'q',answers:[{id:'a'},{id:'b'}]}]},submissionId:'attempt',status:'active',ownerId:'device-123',fence:1,startedAt:server+remaining-3600000,deadline:server+remaining,answers:{},index:0,exitCount:0};
 const reply=()=>({examProtocol:1,userId:'student',serverNow:server+time-1000,document:{revision,value:structuredClone(remote)}});
 const controller=createExamSession({session:()=>session,account:()=>account,deviceId:()=>remote.ownerId,now:()=>time,random:()=>0,uuid:()=>crypto.randomUUID(),
  persist:async()=>{if(failDisk)throw Error('disk unavailable');durable.push(structuredClone(account));},
  rpc:async(method,path,body)=>{
   if(path.endsWith('/start'))return reply();
   calls.push({path,body:structuredClone(body)});
   if(failNetwork)throw Object.assign(Error('offline'),{code:'NETWORK'});
   if(path.endsWith('/save')){
    assert.deepEqual(durable.at(-1).examRequest.checkpoint,body.checkpoint,'The exact request must be durable before RPC');
    remote={...remote,...structuredClone(body.checkpoint)};revision++;
   }
   const value=reply();if(hold)await hold;return value;
  }});
 return {account,calls,controller,advance:ms=>time+=ms,network:value=>failNetwork=value,disk:value=>failDisk=value,hold:value=>hold=value};
}
await check('An answer selected 225 ms before the deadline is sent immediately after durable saving',async()=>{
 const c=computer(225);await c.controller.start('test');c.account.run.answers={q:['a']};
 await c.controller.checkpointChanged();assert.equal(c.calls.length,1);assert.ok(c.calls[0].path.endsWith('/save'));assert.deepEqual(c.calls[0].body.checkpoint.answers,{q:['a']});
 c.advance(226);assert.equal(c.controller.editable(),false);
});
await check('Edits during an in-flight save drain the newest full checkpoint without concurrent requests',async()=>{
 const c=computer();await c.controller.start('test');let release;c.hold(new Promise(r=>release=r));
 c.account.run.answers={q:['a']};const first=c.controller.checkpointChanged();
 while(!c.calls.length)await new Promise(r=>setImmediate(r));
 c.account.run.answers={q:['a','b']};const second=c.controller.checkpointChanged();c.hold(null);release();await Promise.all([first,second]);
 assert.equal(c.calls.length,2);assert.deepEqual(c.calls.at(-1).body.checkpoint.answers,{q:['a','b']});assert.equal(c.controller.status().pending,false);
});
await check('A busy discovery cannot swallow the urgent save queued behind it',async()=>{
 const c=computer();await c.controller.start('test');let release;c.hold(new Promise(r=>release=r));const discovering=c.controller.discover();
 while(!c.calls.length)await new Promise(r=>setImmediate(r));
 c.account.run.answers={q:['a']};const saving=c.controller.checkpointChanged();c.hold(null);release();await Promise.all([discovering,saving]);
 assert.deepEqual(c.calls.at(-1).body.checkpoint.answers,{q:['a']});
});
await check('Ordinary edits keep batching and expired attempts do not enqueue new answer saves',async()=>{
 const c=computer(60000);await c.controller.start('test');c.account.run.answers={q:['a']};await c.controller.checkpointChanged();assert.equal(c.calls.length,0);
 c.advance(60001);assert.equal(c.controller.editable(),false);await c.controller.checkpointChanged();assert.equal(c.calls.length,0);
});
await check('A failed disk save prevents network submission of an unrecorded request',async()=>{
 const c=computer();await c.controller.start('test');c.account.run.answers={q:['a']};c.disk(true);
 await assert.rejects(()=>c.controller.checkpointChanged(),error=>error.localSave===true);assert.equal(c.calls.length,0);
});
await check('Offline edits retain the latest answers, respect backoff and recover without duplicating flights',async()=>{
 const c=computer();await c.controller.start('test');c.account.run.answers={q:['a']};c.network(true);
 await assert.rejects(()=>c.controller.checkpointChanged(),error=>error.code==='NETWORK');
 c.account.run.answers={q:['a','b']};await Promise.all(Array.from({length:20},()=>c.controller.checkpointChanged()));assert.equal(c.calls.length,1);
 c.network(false);c.advance(6000);await c.controller.checkpointChanged();assert.deepEqual(c.calls.at(-1).body.checkpoint.answers,{q:['a','b']});assert.equal(c.controller.status().pending,false);
});
saveEvidence('deadline-sync',{date:new Date().toISOString(),syntheticOnly:true,checks});
