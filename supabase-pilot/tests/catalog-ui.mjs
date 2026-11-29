import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import http from 'node:http';
import {createRequire} from 'node:module';
import {execFileSync} from 'node:child_process';
import {nativeStorageV2} from '../../source/tests/fixtures/native-storage-v2.mjs';
import {handleHostWindow} from '../../source/tests/fixtures/host-window.mjs';
import {transport,credentials,root,saveEvidence} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Catalog UI fixtures are local only.');
const {chromium}=createRequire(new URL('../../source/package.json',import.meta.url))('playwright');
const net=transport(),web=path.join(root,'build/client/web'),errors=[],missingBackups=[],checks=[],timings=[];
const live=false;
const fixtureFile=process.env.PILOT_ASSESSMENT_FIXTURE||path.join(root,'.private/single-test-fixture.json');
const screenshotDirectory=path.join(root,live?'.private/single-test-screenshots':'evidence');
fs.mkdirSync(screenshotDirectory,{recursive:true,mode:0o700});
const mime={'.js':'text/javascript','.mjs':'text/javascript','.css':'text/css','.html':'text/html','.png':'image/png','.ttf':'font/ttf','.wasm':'application/wasm'};
let outage=false,loseFinishReply=false,droppedFinish=false;
const native=nativeStorageV2({rememberedSessions:true,authorize:async(uid,token)=>{
 const reply=await net.api('GET','/api/local-storage/key',{},token);return reply.userId===uid;
}});
const server=http.createServer(async(req,res)=>{
 try{
  if(handleHostWindow(req,res))return;
  const route=new URL(req.url,'http://local').pathname;
  res.setHeader('Cache-Control','no-store');
  const json=value=>{res.setHeader('Content-Type','application/json');res.end(JSON.stringify(value));};
  let body;if(req.method==='POST'){const chunks=[];for await(const c of req)chunks.push(c);body=JSON.parse(Buffer.concat(chunks));}
  if(route==='/rpc'){
   if(outage)return json({ok:false,code:'NETWORK',error:'Умовна втрата мережі під час перевірки.'});
   const reply=await net.raw(body);
   if(loseFinishReply&&body.path==='/api/exam-session/finish'&&reply.completion){loseFinishReply=false;droppedFinish=true;outage=true;return json({ok:false,code:'NETWORK',error:'Умовна втрата підтвердження; сервер уже зберіг роботу.'});}
   return json(reply);
  }
  if(route.startsWith('/updates/'))return json({ok:true,state:2,currentCode:1,currentVersion:'0.0.1',message:'Пілот. Оновлення вимкнено.'});
  if(route==='/clock')return json({...await native.local(route),uptime:10000+performance.now()});
  if(/^\/(storage|vault|legacy)\//.test(route))return json(await native.local(route,body,req.headers['x-lk-vault']?{'X-LK-Vault':req.headers['x-lk-vault']}:{}));
  if(route==='/state'||route==='/journal')return json({ok:false,code:'FORBIDDEN'});
  if(route==='/ping')return json({ok:true});
  const file=path.resolve(web,route==='/'?'index.html':route.slice(1));
  if(!file.startsWith(web+path.sep)||!fs.existsSync(file)) {res.statusCode=404;res.end();return;}
  res.setHeader('Content-Type',mime[path.extname(file)]||'application/octet-stream');res.end(fs.readFileSync(file));
 }catch(error){
  const route=new URL(req.url,'http://local').pathname,backup=route.match(/^\/storage\/profile\/backup\/(\d)$/);
  if(backup&&error.code==='STORAGE_READ'&&!native.backups[Number(backup[1])-1])missingBackups.push(route);
  else errors.push('host: '+route+' '+error.message);
  res.setHeader('Content-Type','application/json');res.end(JSON.stringify({ok:false,code:error.code||'SERVER_ERROR',error:error.message}));
 }
});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
let browser,page;
const origin='http://127.0.0.1:'+server.address().port;
async function check(name,work){try{await work();}catch(error){
 const diagnostic='UI_FAILURE '+name+'\n'+(await page.locator('body').innerText()).slice(-2500)+'\n'+String(error.stack||error)+'\n'+JSON.stringify(net.requests.slice(-12));
 if(live){fs.writeFileSync(path.join(screenshotDirectory,'failure.txt'),diagnostic,{mode:0o600});throw Error('Live UI check failed: '+name+'; private diagnostic saved.');}
 console.error(diagnostic);throw error;
}checks.push(name);console.log('PASS '+name);}
async function until(test){const end=Date.now()+30000;while(!test()){if(Date.now()>end)throw Error('The expected transport event did not occur');await new Promise(r=>setTimeout(r,25));}}
async function task(code){
 await page.evaluate(code=>{globalThis.__pilotTask={done:false,error:''};import('/app.js').then(app=>new Function('app',`return (async()=>{${code}})()`)(app)).then(()=>globalThis.__pilotTask.done=true,error=>{globalThis.__pilotTask.error=String(error.stack||error);globalThis.__pilotTask.done=true;});},code);
 await page.waitForFunction(()=>globalThis.__pilotTask?.done);assert.equal(await page.evaluate(()=>globalThis.__pilotTask.error),'');
}
async function start(test){
 await task("await app.navigate('tests');");await page.locator('[data-action=start][data-id="'+test+'"]').click();await page.locator('#modal[open]').waitFor();const calls=net.requests.length,started=performance.now();
 await page.locator('#modal button.primary').click();await page.locator('.runner').waitFor();
 timings.push({action:'start',test,ms:Math.round(performance.now()-started),rpc:net.requests.slice(calls).filter(r=>r.method==='POST').map(r=>r.path)});
}
const fixture=JSON.parse(fs.readFileSync(fixtureFile,'utf8'));
execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:"update litakova_pilot.tests set managed=true,source=jsonb_set(source,'{title}','\"Іспит — 50 питань\"') where id='assessment-fixture';update litakova_pilot.settings set catalog_enabled=true;",encoding:'utf8'});
const testSource=JSON.parse(fs.readFileSync(fixture.sourceFile||path.join(root,'.private/single-test-fixture-source.json'),'utf8'));
const keyMap=Object.fromEntries(testSource.questions.map(q=>[q.id,q.answers.filter(a=>a.isCorrect).map(a=>a.id)]));
async function signIn(u){
 await page.locator('[data-role='+u.role+']').click();if(u.role==='cadet')await page.locator('[name=group]').selectOption({label:fixture.group.name});
 await page.locator('[name=username]').fill(u.username);await page.locator('[name=password]').fill(u.password);await page.locator('#auth-form button.primary').click();await page.locator('.layout').waitFor();
}
let createdId,completedId;
const card=title=>page.locator('.test-card').filter({has:page.getByRole('heading',{name:title,exact:true})});
const route=async name=>{await task(`await app.navigate(${JSON.stringify(name)});`);};
try{
 browser=await chromium.launch({headless:true,args:['--no-sandbox'],executablePath:'/usr/bin/chromium'});
 page=await browser.newPage({viewport:{width:1366,height:768},locale:'uk-UA'});page.setDefaultTimeout(20000);page.on('pageerror',e=>errors.push(e.message));page.on('dialog',d=>d.accept());
 await check('The app opens the standard test catalog with authoring controls and no trial banner',async()=>{
  await page.goto(origin+'/?key=catalog-ui');await page.locator('#auth-form').waitFor();await signIn(fixture.teacher);
  await page.getByRole('heading',{name:'Тести',exact:true}).waitFor();assert.equal(await page.locator('[data-action=new-test]').count(),1);assert.equal(await page.locator('#pilot-note').count(),0);assert.equal(await page.title(),'Літакова Комісія | ПК');
  assert.equal(await page.locator('.nav [data-page]').count(),4);
 });
 await check('The editor creates choice and written questions with weighted points and saves to the question bank',async()=>{
  await page.locator('[data-action=new-test]').click();await page.locator('[data-draft=title]').fill('Чернетка редактора');
  await page.locator('[data-draft=mode]').selectOption('exam');await page.locator('[data-draft=durationMinutes]').fill('60');await page.locator('[data-draft=passingPercent]').fill('75');
  await page.locator('[data-draft=randomizeQuestions]').uncheck();await page.locator('[data-draft=randomizeAnswers]').uncheck();
  await page.locator('[data-question="0"][data-prop=text]').fill('Умовне питання з редактора');await page.locator('[data-question="0"][data-prop=maxPoints]').fill('2');
  const fields=page.locator('[data-answer="0"]');
  for(let count=await fields.count();count<4;count++){await page.locator('[data-action=add-answer][data-q="0"]').click();await page.waitForFunction(count=>document.querySelectorAll('[data-answer="0"]').length===count+1,count);}
  assert.equal(await fields.count(),4);
  for(let i=0;i<4;i++)await fields.nth(i).fill(['Перший','Другий','Третій','Четвертий'][i]);
  await page.locator('[data-correct="0"][data-a="0"]').check();await page.locator('[data-correct="0"][data-a="1"]').check();
  await page.locator('[data-action=add-question]').click();await page.locator('[data-question-type="1"]').selectOption('written');
  await page.locator('[data-question="1"][data-prop=text]').fill('Поясніть умовне правило');await page.locator('[data-question="1"][data-prop=rubric]').fill('Закритий еталон викладача');await page.locator('[data-question="1"][data-prop=maxPoints]').fill('3');
  await page.locator('[data-action=bank-save][data-q="1"]').click();await page.locator('#modal input[name=category]').fill('Умовна категорія');await page.locator('#modal button.primary').click();await page.locator('#modal[open]').waitFor({state:'hidden'});
  await route('bank');await page.getByRole('heading',{name:'Поясніть умовне правило',exact:true}).waitFor();await page.locator('[data-action=edit-draft]').click();
  await task("const C=await import('/core.js');const error=C.validateDraft(app.account().draft);if(error)throw Error(error);");
  await page.screenshot({path:path.join(root,'.private/catalog-editor.png'),fullPage:true});
 });
 await check('A cloud draft can be reopened and published as a fresh closed version',async()=>{
  await page.locator('[data-action=cloud-draft]').click();await card('Чернетка редактора').waitFor();
  await card('Чернетка редактора').locator('[data-action=edit-test]').click();await page.waitForFunction(()=>document.querySelector('[data-draft=title]')||document.querySelector('#modal[open]'));
  if(await page.locator('#modal[open]').count())await page.locator('#modal button.primary').click();
  await page.locator('[data-draft=title]').fill('Іспит редактора');await page.locator('[data-action=publish-test]').click();await card('Іспит редактора').waitFor();
  assert.equal(await card('Чернетка редактора').count(),0);createdId=await card('Іспит редактора').locator('[data-action=test-access]').getAttribute('data-id');
  await card('Іспит редактора').locator('[data-action=test-access]').click();await page.locator('#modal select[name=accessState]').selectOption('open');await page.locator('#modal button.primary').click();await page.locator('#modal[open]').waitFor({state:'hidden'});
 });
 await check('DOCX import retains the review gate and publishes all recognized questions',async()=>{
  await page.locator('[data-action=import]').first().click();await page.locator('#modal[open]').waitFor();
  const [chooser]=await Promise.all([page.waitForEvent('filechooser'),page.locator('#modal button.primary').click()]);
  await chooser.setFiles(path.join(root,'../source/tests/fixtures/office/sample.docx'));await page.locator('[data-draft=importReviewed]').waitFor();
  assert.equal(await page.locator('[data-question-type]').count(),3);await page.locator('[data-draft=title]').fill('Імпорт Word');assert.equal(await page.locator('[data-action=publish-test]').isDisabled(),true);
  await page.locator('[data-draft=importReviewed]').check();await page.locator('[data-action=publish-test]').click();await card('Імпорт Word').waitFor();
 });
 await check('A cadet sees the managed catalog, completes a mixed exam and receives an honest pending grade',async()=>{
  await page.locator('[data-action=logout]').click();await page.locator('#auth-form').waitFor();await signIn(fixture.users[0]);await card('Іспит редактора').waitFor();assert.equal(await page.locator('[data-action=new-test]').count(),0);
  await card('Іспит редактора').locator('[data-action=start]').click();await page.locator('#modal button.primary').click();await page.locator('.runner').waitFor();
  await page.locator('[data-run-answer]').nth(0).check();await page.locator('[data-run-answer]').nth(1).check();await page.locator('[data-action=next]').click();await page.locator('[data-run-written]').fill('Відповідь курсанта збережена');
  assert.ok(!(await page.locator('body').innerText()).includes('Закритий еталон викладача'));
  await page.locator('[data-action=finish]').click();await page.locator('#modal button.primary').click();await page.locator('.assessment-result .grading-pending').waitFor();assert.equal(await page.locator('.assessment-result .score').count(),0);
  completedId=await page.evaluate(async()=>{const a=(await import('/app.js')).account();return a.results.find(r=>r.testTitle==='Іспит редактора').id;});
 });
 await check('The normal result list opens locked cadet work without falsely calling its details unavailable',async()=>{
  await route('results');await page.locator('[data-action=review-result][data-id="'+completedId+'"]').click();await page.locator('.assessment-review-locked').waitFor();
  assert.ok((await page.locator('.assessment-result').innerText()).includes('Очікує перевірки викладачем'));
 });
 await check('The instructor opens the actual grading screen, acquires a lease and saves the weighted final score',async()=>{
  await route('tests');await page.locator('[data-action=logout]').click();await page.locator('#auth-form').waitFor();await signIn(fixture.teacher);await route('results');
  await page.locator('[data-action=grade-result][data-id="'+completedId+'"]').click();await page.locator('[data-grade-prop=points]').waitFor();await page.locator('[data-grade-prop=points]').fill('2');await page.locator('[data-grade-prop=comment]').fill('Частково правильно');
  await page.locator('[data-action=save-grades]').click();await page.getByRole('heading',{name:'Результати та перевірка',exact:true}).waitFor();
  await task("if(app.account().results.find(r=>r.id==='"+completedId+"').score!==80)throw Error('Incorrect written grade');");
 });
 await check('One-exam and catalog Excel exports contain fresh grades and accurate untouched-attempt labels',async()=>{
  await page.locator('[data-action=results-view][data-view=compact]').count();
  await task("app.account().resultsView='compact';await app.navigate('results');");
  await page.locator('#shared-test').selectOption(createdId);
  const [one]=await Promise.all([page.waitForEvent('download'),page.locator('[data-action=export-xlsx]').click()]);const single=path.join(root,'.private/catalog-single.xlsx');await one.saveAs(single);
  await page.locator('#shared-test').selectOption('');
  const [all]=await Promise.all([page.waitForEvent('download'),page.locator('[data-action=export-xlsx]').click()]);const catalog=path.join(root,'.private/catalog-all.xlsx');await all.saveAs(catalog);
  execFileSync('python3',['-c',`import openpyxl,sys
a=openpyxl.load_workbook(sys.argv[1],data_only=True);b=openpyxl.load_workbook(sys.argv[2],data_only=True)
assert a.sheetnames==['Відомість','Підсумки','Параметри']
rows=list(a['Відомість'].iter_rows(min_row=4,values_only=True));assert len(rows)==20
assert any(r[6]==.8 and r[9]=='Складено' for r in rows)
assert any(r[9]=='Не розпочинав' for r in rows)
assert b.sheetnames==['Результати','Відомість групи','Зведення']
assert any(c.value=='Не розпочинав' for row in b['Відомість групи'] for c in row)
assert not any(c.value=='Не проходив' for row in b['Відомість групи'] for c in row)
`,single,catalog],{stdio:'pipe'});
 });
 await check('Per-exam answer publication works from the catalog and exposes the final grade and feedback to its cadet',async()=>{
  await route('tests');await card('Іспит редактора').locator('[data-action=assessment-release]').click();await page.locator('#modal button.primary').click();await page.locator('#modal[open]').waitFor({state:'hidden'});
  await page.locator('[data-action=logout]').click();await page.locator('#auth-form').waitFor();await signIn(fixture.users[0]);await route('results');await page.locator('[data-action=review-result][data-id="'+completedId+'"]').click();
  await page.locator('.assessment-review').waitFor();assert.equal(await page.locator('.assessment-answer').count(),2);assert.ok((await page.locator('.assessment-result').innerText()).includes('80'));await page.locator('.assessment-review summary').click();await page.getByText('Коментар викладача: Частково правильно',{exact:true}).waitFor();
 });
 assert.deepEqual(errors,[]);saveEvidence('catalog-ui',{date:new Date().toISOString(),syntheticOnly:true,checks,pageErrors:errors});
}finally{await browser?.close();server.closeAllConnections();await new Promise(r=>server.close(r));net.close();}
