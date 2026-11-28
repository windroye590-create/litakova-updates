// Bounded test of this isolated project's synthetic accounts only.
// Never accepts a production URL or a Google Apps Script endpoint.
import assert from 'node:assert/strict';
import {transport,login,uuid,answerMap,finishBody,saveEvidence} from './support.mjs';
if(process.env.PILOT_LIVE!=='1')throw Error('Latency measurements require the real deployed pilot; local CLI times are not comparable.');
const net=transport(),{api}=net;
const summary=values=>{const a=values.toSorted((a,b)=>a-b);return {count:a.length,minMs:Math.round(a[0]),p50Ms:Math.round(a[Math.ceil(a.length*.5)-1]),p95Ms:Math.round(a[Math.ceil(a.length*.95)-1]),maxMs:Math.round(a.at(-1))};};
async function pool(items,limit,work){let at=0;const out=[];await Promise.all(Array.from({length:limit},async()=>{for(;;){const i=at++;if(i>=items.length)return;out[i]=await work(items[i],i);}}));return out;}
async function phase(items,work){const started=performance.now(),first=net.requests.length;const results=await Promise.allSettled(items.map(work));const records=net.requests.slice(first);const failed=results.filter(r=>r.status==='rejected');return {results,report:{...summary(records.map(r=>r.ms)),wallMs:Math.round(performance.now()-started),errors:failed.map(r=>({code:r.reason.code,message:r.reason.message})),server:records.every(r=>Number.isFinite(r.serverMs))?summary(records.map(r=>r.serverMs)):null}};}
const report={date:new Date().toISOString(),backend:'Supabase Edge Function + PostgreSQL',syntheticDataOnly:true,origin:'Codex cloud execution environment; not a measurement from the user’s PC',phases:[]};
try{
 const sessions=await pool(Array.from({length:50},(_,i)=>i+8),5,index=>login(api,index));
 for(const [testId,mode,count] of [['pilot-training-50','training',50],['pilot-exam-50','exam',50],['pilot-training-200','training',200],['pilot-exam-200','exam',200]]){
  const started=await phase(sessions,s=>mode==='training'?api('POST','/api/tests/'+testId+'/start',{submissionId:'pc-'+uuid()},s.token):api('POST','/api/exam-session/start',{testId,deviceId:'load-device-'+uuid(),requestId:uuid()},s.token));
  const attempts=started.results.map((r,i)=>({s:sessions[i],value:r.status==='fulfilled'?r.value:null})).filter(v=>v.value);
  assert.ok(attempts.length>0,'All starts failed');
  const finished=await phase(attempts,({s,value})=>{
   if(mode==='training')return api('POST','/api/results',finishBody(value),s.token);
   const d=value.document,v=d.value;return api('POST','/api/exam-session/finish',{testId,submissionId:v.submissionId,deviceId:v.ownerId,fence:v.fence,expectedRevision:d.revision,requestId:uuid(),checkpoint:{answers:answerMap(v.test),index:count-1,exitCount:0}},s.token);
  });
  for(const item of finished.results)if(item.status==='fulfilled'){
   const r=mode==='exam'?item.value.completion?.result:item.value.result;assert.equal(r?.score,100);assert.equal(r?.total,count);
  }
  const row={testId,questions:count,concurrentCadets:50,start:started.report,finish:finished.report};report.phases.push(row);console.log(JSON.stringify(row));
 }
 const duplicate=await phase(sessions,s=>api('GET','/api/workspace',{},s.token));
 for(const item of duplicate.results)if(item.status==='fulfilled')assert.equal(new Set(item.value.changes.results.map(r=>r.testId)).size,item.value.resultTotal);
 report.resultRead=duplicate.report;report.requestCount=net.requests.length;report.failures=net.requests.filter(r=>!r.ok).length;
 saveEvidence('live-load',report);
 assert.equal(report.failures,0,'The pilot did not handle the entire class without errors; inspect the evidence before recommending it.');
}finally{net.close();}
