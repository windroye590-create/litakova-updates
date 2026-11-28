import fs from 'node:fs';
import path from 'node:path';
import {spawn} from 'node:child_process';
import readline from 'node:readline';
import {randomUUID,webcrypto} from 'node:crypto';
import {fileURLToPath} from 'node:url';
import * as C from '../../source/web/core.js';
export const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
export const credentials=JSON.parse(fs.readFileSync(path.join(root,'.private/credentials.json'),'utf8'));
globalThis.crypto??=webcrypto;
export const uuid=randomUUID;
export {C};
export function transport(){
 const configFile=fs.existsSync(path.join(root,'.private/project.json'))?path.join(root,'.private/project.json'):path.join(root,'project.json');
 let closed=false,bridge=null;const requests=[];
 let send;
 if(process.env.PILOT_LIVE==='1'){
  const config=JSON.parse(fs.readFileSync(configFile,'utf8'));
  if(!/^https:\/\/[a-z]+\.supabase\.co\/functions\/v1\/pilot-api$/.test(config.endpoint))throw Error('Unexpected pilot URL');
  send=async payload=>{const response=await fetch(config.endpoint,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload),signal:AbortSignal.timeout(40000)});const value=await response.json();return value;};
 }else{
  bridge=spawn('python3',[path.join(root,'tools/local-db.py')],{stdio:['pipe','pipe','inherit']});
  const pending=[];
  readline.createInterface({input:bridge.stdout}).on('line',line=>{
   const request=pending.shift();try{request.resolve(JSON.parse(line));}catch(error){request.reject(error);}
  });
  bridge.on('exit',()=>{for(const p of pending)p.reject(Error('Local PostgreSQL bridge stopped'));});
  send=payload=>new Promise((resolve,reject)=>{pending.push({resolve,reject});bridge.stdin.write(JSON.stringify(payload)+'\n');});
 }
 const raw=async payload=>{if(closed)throw Error('Transport closed');const started=performance.now(),value=await send(payload);requests.push({path:payload.path,method:payload.method,ms:Math.round((performance.now()-started)*10)/10,serverMs:value.serverMs,ok:value.ok,code:value.code});return value;};
 const api=async(method,path,body={},token='')=>{const value=await raw(C.payload(method,path,token,body));if(!value.ok)throw Object.assign(Error(value.error||value.code),{code:value.code,response:value});return value;};
 return {raw,api,requests,close(){closed=true;bridge?.stdin.end();}};
}
export async function login(api,index=1){const user=credentials.users[index];return C.signIn(user.username,user.password,user.role==='cadet'?credentials.group.name:'',(path,body)=>api('POST',path,body,''));}
export const answerMap=test=>Object.fromEntries(test.questions.map(q=>[q.id,q.answers[0].id]));
export const finishBody=(started,wrong=false)=>({testId:started.test.id,submissionId:started.submissionId,startPermit:started.startPermit,durationSeconds:60,answers:started.test.questions.map(q=>({questionId:q.id,answerId:q.answers[wrong?1:0].id}))});
export function saveEvidence(name,value){fs.mkdirSync(path.join(root,'evidence'),{recursive:true});fs.writeFileSync(path.join(root,'evidence',name+'.json'),JSON.stringify(value,null,2));}
