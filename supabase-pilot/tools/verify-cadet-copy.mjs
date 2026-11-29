// Verification uses the private PBKDF2 verifier for HMAC, never plaintext user
// passwords. Tokens and local vault keys stay in memory and are never logged.
import fs from 'node:fs';
import path from 'node:path';
import {createHmac} from 'node:crypto';
import {fileURLToPath} from 'node:url';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const source=JSON.parse(fs.readFileSync(path.join(root,'.private/cadet-import.canonical.json'),'utf8'));
const config=JSON.parse(fs.readFileSync(path.join(root,'project.json'),'utf8'));
if(config.projectId!=='htzcazedeekoleakdvfq')throw Error('Unexpected account-copy destination');
const request=async(method,p,body={},token='')=>{
 const response=await fetch(config.endpoint,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({action:'api',method,path:p,body,token,writtenProtocol:1,choiceProtocol:2}),signal:AbortSignal.timeout(30000)});
 const value=await response.json();if(!response.ok||!value.ok)throw Object.assign(Error(value.code||'HTTP_'+response.status),{code:value.code});return value;
};
let at=0,verified=0,disabled=0;const failures=[];
await Promise.all(Array.from({length:4},async()=>{
 for(;;){const index=at++;if(index>=source.users.length)return;const u=source.users[index],group=source.groups.find(g=>g.id===u.group_id);let token='';
  try{
   const identity={username:index%2?u.username.toLocaleLowerCase('uk-UA'):u.username,groupName:group.name};
   const challenge=await request('POST','/api/challenge',identity);
   if(!u.active){disabled++;continue;}
   if(challenge.salt!==u.password_salt)throw Error('SALT_MISMATCH');
   const proof=createHmac('sha256',Buffer.from(u.password_hash,'base64')).update(challenge.nonce).digest('base64');
   const reply=await request('POST','/api/login',{...identity,nonce:challenge.nonce,proof});token=reply.token;
   if(reply.user?.id!==u.id||reply.user.role!=='cadet'||reply.user.username!==u.username||reply.user.fullName!==u.full_name||reply.user.groupName!==group.name)throw Error('IDENTITY_MISMATCH');
   const workspace=await request('GET','/api/workspace',{},token);
   if(workspace.changes.cadets||workspace.changes.results.some(r=>r.userId!==u.id)||!workspace.changes.groups.some(g=>g.id===group.id))throw Error('WORKSPACE_ISOLATION');
   const key=await request('GET','/api/local-storage/key',{},token);
   if(key.localStorageProtocol!==2||key.userId!==u.id||!/^[a-f0-9]{64}$/.test(key.key))throw Error('LOCAL_VAULT_KEY');
   verified++;
  }catch(error){failures.push({ordinal:index+1,code:error.code||error.message});}
  finally{if(token)await request('POST','/api/logout',{},token);}
 }
}));
const report={date:new Date().toISOString(),source:'Authorized Google cadet copy',destination:'Litakova Supabase pilot',sourceAccounts:source.users.length,groups:source.groups.length,credentialProofLoginsVerified:verified,inactivePreserved:disabled,storageWrappersNormalized:source.wrappedCredentials,plaintextPasswordsRead:false,verificationSessionsRevoked:true,failures};
fs.writeFileSync(path.join(root,'evidence/account-copy-live.json'),JSON.stringify(report,null,2)+'\n');
console.log(JSON.stringify(report));
if(failures.length||verified+disabled!==source.users.length)throw Error('Imported account verification did not complete');
