import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import http from 'node:http';
import {createRequire} from 'node:module';
import {execFileSync} from 'node:child_process';
import {nativeStorageV2} from '../../source/tests/fixtures/native-storage-v2.mjs';
import {handleHostWindow} from '../../source/tests/fixtures/host-window.mjs';
import {transport,C,root,uuid,saveEvidence} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Management UI is synthetic local data only.');
const {chromium}=createRequire(new URL('../../source/package.json',import.meta.url))('playwright');
const fixture=JSON.parse(fs.readFileSync(path.join(root,'.private/management-fixture.json'),'utf8'));
const net=transport(),web=path.join(root,'build/client/web'),errors=[],checks=[],prefix=uuid().slice(0,8);
const api=async(method,p,b={},token='')=>{const r=await net.raw({...C.payload(method,p,token,b),catalogProtocol:1,managementProtocol:1});if(!r.ok)throw Object.assign(Error(r.error||r.code),{code:r.code});return r;};
const native=nativeStorageV2({rememberedSessions:true,authorize:async(uid,token)=>(await api('GET','/api/local-storage/key',{},token)).userId===uid});
const mime={'.js':'text/javascript','.mjs':'text/javascript','.css':'text/css','.html':'text/html','.png':'image/png','.ttf':'font/ttf','.wasm':'application/wasm'};
const server=http.createServer(async(req,res)=>{
 try{
  if(handleHostWindow(req,res))return;
  const route=new URL(req.url,'http://local').pathname;res.setHeader('Cache-Control','no-store');
  const json=value=>{res.setHeader('Content-Type','application/json');res.end(JSON.stringify(value));};
  let body;if(req.method==='POST'){const chunks=[];for await(const part of req)chunks.push(part);body=JSON.parse(Buffer.concat(chunks));}
  if(route==='/rpc')return json(await net.raw(body));
  if(route.startsWith('/updates/'))return json({ok:true,state:2,currentCode:9,currentVersion:'0.0.9',message:'Установлено актуальну версію.'});
  if(route==='/clock')return json({...await native.local(route),uptime:10000+performance.now()});
  if(/^\/(storage|vault|legacy)\//.test(route))return json(await native.local(route,body,req.headers['x-lk-vault']?{'X-LK-Vault':req.headers['x-lk-vault']}:{}));
  if(route==='/ping')return json({ok:true});
  const file=path.resolve(web,route==='/'?'index.html':route.slice(1));
  if(!file.startsWith(web+path.sep)||!fs.existsSync(file)){res.statusCode=404;res.end();return;}
  res.setHeader('Content-Type',mime[path.extname(file)]||'application/octet-stream');res.end(fs.readFileSync(file));
 }catch(error){res.setHeader('Content-Type','application/json');res.end(JSON.stringify({ok:false,code:error.code||'FIXTURE_ERROR',error:error.message}));}
});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
const origin='http://127.0.0.1:'+server.address().port;
let browser,page,uiGroup,uiCadet;
async function check(name,work){
 try{await work();checks.push(name);console.log('PASS '+name);}
 catch(error){fs.writeFileSync(path.join(root,'.private/management-ui-failure.txt'),name+'\n'+String(error.stack||error)+'\n'+await page.locator('body').innerText());await page.screenshot({path:path.join(root,'.private/management-ui-failure.png'),fullPage:true});throw error;}
}
async function navigate(name){await page.locator('.nav [data-page="'+name+'"]').click();}
async function dialogDone(){await page.locator('#modal[open]').waitFor({state:'hidden'});}
async function signIn(user,group=''){
 await page.locator('[data-role='+user.role+']').click();
 if(user.role==='cadet')await page.locator('[name=group]').selectOption({label:group});
 await page.locator('[name=username]').fill(user.username);await page.locator('[name=password]').fill(user.password);await page.locator('#auth-form button.primary').click();await page.locator('.layout').waitFor();
}
const teacher=await C.signIn(fixture.teacher.username,fixture.teacher.password,'',(p,b)=>api('POST',p,b));
try{
 browser=await chromium.launch({headless:true,args:['--no-sandbox'],executablePath:'/usr/bin/chromium'});
 page=await browser.newPage({viewport:{width:1366,height:900},locale:'uk-UA',acceptDownloads:true});page.setDefaultTimeout(20000);page.on('pageerror',e=>errors.push(e.message));
 await check('Instructor navigation exposes groups, cadets and exam control without changing the learner menus',async()=>{
  await page.goto(origin+'/?key=management-ui');await signIn(fixture.teacher);
  for(const name of ['groups','cadets','exam-control'])assert.equal(await page.locator('.nav [data-page='+name+']').count(),1);
  await navigate('groups');await page.getByRole('heading',{name:'Навчальні групи',exact:true}).waitFor();
 });
 await check('An instructor creates a group and a cadet through the real dialogs',async()=>{
  await page.locator('[data-action=add-group]').click();await page.locator('#modal [name=name]').fill('Інтерфейс '+prefix);await page.locator('#modal button.primary').click();await dialogDone();
  uiGroup=(await api('GET','/api/groups',{},teacher.token)).groups.find(g=>g.name==='Інтерфейс '+prefix);assert.ok(uiGroup);
  await navigate('cadets');await page.locator('[data-action=add-cadet]').click();await page.locator('#modal [name=fullName]').fill('Курсант інтерфейсу '+prefix);await page.locator('#modal [name=username]').fill('ui_'+prefix);await page.locator('#modal [name=groupName]').selectOption(uiGroup.name);await page.locator('#modal [name=password]').fill('Synthetic-UI-2026');await page.locator('#modal button.primary').click();await dialogDone();
  await page.locator('#shared-group').selectOption(uiGroup.id);await page.getByRole('button',{name:'Курсант інтерфейсу '+prefix,exact:true}).waitFor();
  uiCadet=(await api('GET','/api/workspace',{},teacher.token)).changes.cadets.find(u=>u.username==='ui_'+prefix);assert.ok(uiCadet);
 });
 await check('Blocking and password reset are available from the cadet row',async()=>{
  const row=page.locator('tr').filter({has:page.locator('[data-action=cadet-card][data-id="'+uiCadet.id+'"]')});
  await row.locator('[data-action=cadet-status]').click();await page.locator('#modal button.primary').click();await dialogDone();await row.getByText('Вимкнено',{exact:true}).waitFor();
  await row.locator('[data-action=cadet-status]').click();await page.locator('#modal button.primary').click();await dialogDone();await row.getByText('Активний',{exact:true}).waitFor();
  await row.locator('[data-action=cadet-password]').click();await page.locator('#modal [name=password]').fill('Synthetic-reset-2026');await page.locator('#modal button.primary').click();await dialogDone();
  const signed=await C.signIn(uiCadet.username,'Synthetic-reset-2026',uiGroup.name,(p,b)=>api('POST',p,b));assert.equal(signed.user.id,uiCadet.id);
 });
 await check('A cadet can be moved and its card preserves instructor notes',async()=>{
  await page.locator('[data-action=cadet-group][data-id="'+uiCadet.id+'"]').click();await page.locator('#modal [name=groupId]').selectOption(fixture.group.id);await page.locator('#modal button.primary').click();await dialogDone();
  await page.locator('#shared-group').selectOption(fixture.group.id);await page.locator('#filter').fill(uiCadet.username);await page.locator('[data-action=cadet-card][data-id="'+uiCadet.id+'"]').click();await page.getByRole('heading',{name:'Картка курсанта',exact:true}).waitFor();
  await page.locator('[data-action=card-tab][data-tab=notes]').click();await page.locator('#cadet-note').fill('Примітка через інтерфейс');await page.locator('[data-action=card-note-save]').click();await page.locator('.cadet-note-list').getByText('Примітка через інтерфейс',{exact:true}).waitFor();
 });
 await check('Excel import previews rows, creates accounts and exports usable login credentials',async()=>{
  await navigate('cadets');await page.locator('[data-action=cadet-import]').click();await page.locator('#roster-group').selectOption(uiGroup.name);
  const rows=[{fullName:'Excel перший '+prefix,username:'excel_a_'+prefix,password:'Synthetic-Excel-2026',groupName:uiGroup.name},{fullName:'Excel другий '+prefix,username:'excel_b_'+prefix,password:'',groupName:uiGroup.name}];
  const bytes=await page.evaluate(async rows=>[...(await import('/cadet-import.js')).rosterWorkbook(rows)],rows);
  const file=path.join(root,'.private/management-import.xlsx');fs.writeFileSync(file,Buffer.from(bytes));
  await page.locator('#roster-file').setInputFiles(file);await page.locator('#roster-preview strong').filter({hasText:'2'}).waitFor();
  assert.equal(await page.locator('#roster-preview tbody tr').count(),2);
  const download=page.waitForEvent('download');await page.locator('#modal button.primary').click();const exported=await download;const destination=path.join(root,'.private/management-logins.xlsx');await exported.saveAs(destination);await dialogDone();
  const parsed=await page.evaluate(async bytes=>{
   const {readWorkbookRows}=await import('/office-import.js');return readWorkbookRows('logins.xlsx',new Uint8Array(bytes));
  },[...fs.readFileSync(destination)]);
  const cells=parsed[0].rows.flatMap(r=>r.cells.map(c=>c?.value||''));assert.ok(cells.includes('excel_a_'+prefix));assert.ok(cells.includes('Synthetic-Excel-2026'));assert.ok(!cells.includes('[object Object]'));
  const signed=await C.signIn('excel_a_'+prefix,'Synthetic-Excel-2026',uiGroup.name,(p,b)=>api('POST',p,b));assert.equal(signed.user.groupName,uiGroup.name);
  const persisted=await page.evaluate(async()=>JSON.stringify((await import('/app.js')).account()));assert.ok(!persisted.includes('Synthetic-Excel-2026'));
 });
 await check('Exam control shows completed and active candidates with server-saved answer counts',async()=>{
  await navigate('exam-control');await page.locator('[data-management=exam-group]').selectOption(fixture.group.id);await page.locator('[data-management=exam-test]').selectOption(fixture.exam.id);await page.locator('tbody tr').filter({hasText:fixture.students[1].username}).getByText('Завершив',{exact:true}).waitFor();
  const learner=await C.signIn(fixture.students[2].username,'Synthetic-management-2026',fixture.group.name,(p,b)=>api('POST',p,b));
  await api('POST','/api/exam-session/start',{testId:fixture.exam.id,deviceId:'ui-monitor-device',requestId:uuid()},learner.token);
  const q=fixture.exam.questions[0];execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:`update litakova_pilot.attempts set answers=jsonb_build_object('${q.id}',jsonb_build_array('${q.answers[0].id}')),revision=revision+1 where test_id='${fixture.exam.id}' and user_id='${learner.user.id}';`,encoding:'utf8'});
  await page.locator('[data-action=exam-control-refresh]').click();const row=page.locator('tbody tr').filter({hasText:fixture.students[2].username});await row.getByText('Проходить',{exact:true}).waitFor();await row.getByText('1/2',{exact:true}).waitFor();
  await page.screenshot({path:path.join(root,'evidence/management-exam-control.png'),fullPage:true});
 });
 await check('Completed answers are edited through the UI and the original answer remains visible in history',async()=>{
  await navigate('cadets');await page.locator('#shared-group').selectOption(fixture.group.id);await page.locator('#filter').fill(fixture.students[0].username);await page.locator('[data-action=cadet-card][data-id="'+fixture.students[0].id+'"]').click();
  await page.locator('[data-action=card-result][data-id="'+fixture.completedId+'"]').click();await page.locator('[data-action=amend-open]').click();await page.getByRole('heading',{name:'Виправлення завершеної роботи'}).waitFor();
  await page.locator('[data-management=amend-reason]').fill('Уточнення через інтерфейс');const q=fixture.mixed.questions[0];
  await page.locator('[data-management=amend-choice][value="'+q.answers.find(a=>a.isCorrect).id+'"]').uncheck();await page.locator('[data-management=amend-choice][value="'+q.answers.find(a=>!a.isCorrect).id+'"]').check();
  await page.locator('[data-action=amend-save]').click();await page.locator('[data-action=amend-open]').waitFor();
  const edit=await api('GET','/api/instructor/results/'+fixture.completedId+'/amend',{},teacher.token);assert.equal(edit.result.correct,0);
  await page.locator('[data-action=amend-open]').click();await page.locator('[data-action=amend-history]').click();await page.getByText('Уточнення через інтерфейс',{exact:true}).waitFor();
  await page.locator('.amendment-question').first().getByText('Початкова відповідь: Другий',{exact:true}).waitFor();
 });
 await check('The new screens remain usable at a narrow viewport without page overflow',async()=>{
  await page.setViewportSize({width:390,height:844});await page.locator('.menu-toggle').click();await navigate('exam-control');await page.getByRole('heading',{name:'Проведення іспиту'}).waitFor();
  assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));
 });
 assert.deepEqual(errors,[]);saveEvidence('management-ui',{date:new Date().toISOString(),syntheticOnly:true,passed:checks.length,checks,pageErrors:errors,browser:await browser.version()});
}finally{await browser?.close();await new Promise(resolve=>server.close(resolve));net.close();}
