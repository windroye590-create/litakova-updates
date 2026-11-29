// Account-copy regression tests use generated fixtures in local PostgreSQL only.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {execFileSync,spawnSync} from 'node:child_process';
import {transport,login,root,C} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Account-copy fixture tests must not modify a live project.');
const net=transport(),{api}=net,checks=[];
const fixture=path.join(root,'.private/account-copy-fixture.json'),sqlFile=path.join(root,'.private/account-copy-fixture.sql');
const runSql=sql=>execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:sql,encoding:'utf8'}).trim();
async function check(name,work){await work();checks.push(name);console.log('PASS '+name);}
try{
 const teacher=await login(api,0),before=await api('GET','/api/workspace',{},teacher.token);
 const salt=Buffer.from('0123456789abcdef').toString('base64'),hash=Buffer.from(await C.keyFor('Fixture-password-123',salt)).toString('base64');
 const source={timeZone:'Europe/Kiev',groups:[{id:'fixture-group',name:'Група Перевірки',revision:1,archived:false}],cadets:[
  {id:'fixture-1',username:'Курсант_ІЇЄҐ',fullName:'Умовний Курсант',role:'cadet',groupName:'Група Перевірки',passwordHash:'b64:'+hash,passwordSalt:'b64:'+salt,active:true,createdAt:45292.5},
  {id:'fixture-2',username:'Inactive_Fixture',fullName:'Вимкнений Курсант',role:'cadet',groupName:'Група Перевірки',passwordHash:hash,passwordSalt:salt,active:false,createdAt:45292.5}
 ]};
 fs.writeFileSync(fixture,JSON.stringify(source),{mode:0o600});
 const prepare=()=>execFileSync('python3',[path.join(root,'tools/import-cadets.py'),fixture,sqlFile],{encoding:'utf8'});
 await check('Verifiers copy without plaintext passwords and unwrap the b64 storage marker',async()=>{
  const report=JSON.parse(prepare());assert.equal(report.storageWrappersNormalized,1);assert.equal(report.plaintextPasswordsRead,false);runSql(fs.readFileSync(sqlFile,'utf8'));
 });
 let cadet;
 await check('The original password logs in with preserved mixed Ukrainian case and folded input',async()=>{
  const sign=(name,group)=>C.signIn(name,'Fixture-password-123',group,(p,b)=>api('POST',p,b,''));
  cadet=await sign(source.cadets[0].username,source.cadets[0].groupName);assert.equal(cadet.user.username,source.cadets[0].username);
  assert.equal((await sign('курсант_іїєґ','група перевірки')).user.id,cadet.user.id);
  await assert.rejects(()=>C.signIn(source.cadets[0].username,'wrong-password',source.cadets[0].groupName,(p,b)=>api('POST',p,b,'')),e=>e.code==='BAD_CREDENTIALS');
 });
 await check('Inactive accounts stay inactive and cannot authenticate',async()=>{
  await assert.rejects(()=>C.signIn(source.cadets[1].username,'Fixture-password-123',source.cadets[1].groupName,(p,b)=>api('POST',p,b,'')),e=>e.code==='BAD_CREDENTIALS');
 });
 await check('Cached instructor workspaces receive the newly copied group and cadets',async()=>{
  const next=await api('GET','/api/workspace',{known:before.revisions},teacher.token);
  assert.notEqual(next.revisions.groups,before.revisions.groups);assert.notEqual(next.revisions.cadets,before.revisions.cadets);
  assert.ok(next.changes.groups.some(g=>g.id==='google-group-fixture-group'));assert.ok(next.changes.cadets.some(c=>c.id===cadet.user.id));
 });
 await check('Repeating an identical copy preserves the vault key and does not duplicate users',async()=>{
  const key=(await api('GET','/api/local-storage/key',{},cadet.token)).key;runSql(fs.readFileSync(sqlFile,'utf8'));
  assert.equal((await api('GET','/api/local-storage/key',{},cadet.token)).key,key);
  assert.equal(runSql("select count(*) from litakova_pilot.users where id like 'google-cadet-fixture-%'"),'2');
 });
 await check('A login collision aborts the whole batch, including its newly inserted group',async()=>{
  const changed=structuredClone(source);changed.groups=[{...source.groups[0],id:'conflict-group',name:'Нова група конфлікту'}];changed.cadets=[{...source.cadets[0],id:'conflict',username:'PILOT-CADET',groupName:'Нова група конфлікту'}];fs.writeFileSync(fixture,JSON.stringify(changed),{mode:0o600});prepare();
  const r=spawnSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:fs.readFileSync(sqlFile,'utf8'),encoding:'utf8'});assert.notEqual(r.status,0);assert.match(r.stderr,/Username conflict/);
  assert.equal(runSql("select count(*) from litakova_pilot.groups where id='google-group-conflict-group'"),'0');
 });
 fs.writeFileSync(path.join(root,'evidence/account-copy-local.json'),JSON.stringify({date:new Date().toISOString(),syntheticFixturesOnly:true,checks},null,2)+'\n');
}finally{net.close();}
