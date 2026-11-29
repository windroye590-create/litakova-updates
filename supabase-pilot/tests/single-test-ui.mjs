import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import http from 'node:http';
import {createRequire} from 'node:module';
import {execFileSync} from 'node:child_process';
import {nativeStorageV2} from '../../source/tests/fixtures/native-storage-v2.mjs';
import {handleHostWindow} from '../../source/tests/fixtures/host-window.mjs';
import {transport,credentials,root,saveEvidence} from './support.mjs';
const {chromium}=createRequire(new URL('../../source/package.json',import.meta.url))('playwright');
const net=transport(),web=path.join(root,'build/client/web'),errors=[],missingBackups=[],checks=[],timings=[];
const live=process.env.PILOT_LIVE==='1';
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
if(live&&!fixture.temporaryAccountsOnly)throw Error('Live assessment checks require dedicated temporary accounts.');
const testSource=JSON.parse(fs.readFileSync(fixture.sourceFile||path.join(root,'.private/single-test-fixture-source.json'),'utf8'));
const keyMap=Object.fromEntries(testSource.questions.map(q=>[q.id,q.answers.filter(a=>a.isCorrect).map(a=>a.id)]));
async function signIn(u){
 await page.locator('[data-role='+u.role+']').click();if(u.role==='cadet')await page.locator('[name=group]').selectOption({label:fixture.group.name});
 await page.locator('[name=username]').fill(u.username);await page.locator('[name=password]').fill(u.password);await page.locator('#auth-form button.primary').click();await page.locator('.layout').waitFor();
}
async function choose(from,to){
 for(let i=from;i<to;i++){
  await page.waitForFunction(async i=>(await import('/app.js')).account().run.index===i,i);
  const qid=await page.evaluate(async i=>(await import('/app.js')).account().run.test.questions[i].id,i);
  for(const aid of keyMap[qid])await page.locator('[data-run-answer="'+aid+'"]').check();
  if(i<49)await page.locator('[data-action=next]').click();
 }
}
try{
 browser=await chromium.launch({headless:true,args:['--no-sandbox'],executablePath:process.env.LITAKOVA_CHROMIUM_EXECUTABLE||'/usr/bin/chromium'});
 page=await browser.newPage({viewport:{width:1366,height:650},locale:'uk-UA'});page.setDefaultTimeout(45000);page.on('pageerror',e=>errors.push(e.message));page.on('dialog',d=>d.accept());
 await check('The focused app opens one exam, with exactly three supported menu items',async()=>{
  await page.goto(origin+'/?key=single-test-ui');await page.locator('#auth-form').waitFor();await signIn(fixture.users[0]);await page.locator('[data-action=start]').waitFor();
  assert.equal(await page.locator('.nav [data-page]').count(),3);assert.equal(await page.locator('[data-action=new-test]').count(),0);assert.equal(await page.locator('[data-action=start]').count(),1);
  assert.ok((await page.locator('.assessment-metrics').innerText()).includes('100'));
  await page.screenshot({path:path.join(screenshotDirectory,'single-test-home.png'),fullPage:true});
 });
 await check('The actual exam starts once and retains 25 selected answers across a reload',async()=>{
  await page.locator('[data-action=start]').click();await page.locator('#modal button.primary').click();await page.locator('.runner').waitFor();
  assert.ok(await page.locator('.run-answers').evaluate(el=>[...el.querySelectorAll('.answer')].every(a=>{const r=a.getBoundingClientRect();return r.top>=0&&r.bottom<=innerHeight;})),'All four answers must be visible before any scrolling');
  await choose(0,25);await page.locator('[data-action=sync-exam]').click();await task('await app.persist();');
  await page.reload();await page.waitForFunction(()=>document.querySelector('.runner')||document.querySelector('[data-action=resume]'));
  if(!await page.locator('.runner').count())await page.locator('[data-action=resume]').first().click();await page.locator('.runner').waitFor();
  await task("if(Object.values(app.account().run.answers).filter(v=>Array.isArray(v)?v.length>0:v&&v!=='0').length!==25)throw Error('Checkpoint missing');");
  await page.locator('.runner-navigation summary').click();await page.locator('[data-action=question][data-q="25"]').click();
 });
 await check('All 50 UI answers, including the two-answer question, yield 100/100',async()=>{
  await choose(25,50);loseFinishReply=true;await page.locator('[data-action=finish]').click();await page.locator('#modal button.primary').click();
  await until(()=>droppedFinish);await page.locator('#modal[open]').waitFor({state:'detached'});await task("if(!app.account().run?.finishRequested)throw Error('Finish intent lost');");
  outage=false;await page.locator('.assessment-result').waitFor();
  const body=await page.locator('.assessment-result').innerText();assert.match(body,/100\/100/);assert.match(body,/50\/50/);assert.match(body,/СКЛАДЕНО/);
  await page.locator('.assessment-review-locked').waitFor();assert.equal(await page.locator('.assessment-answer').count(),0);
  await page.screenshot({path:path.join(screenshotDirectory,'single-test-result.png'),fullPage:true});
 });
 await check('Cadet CSV downloads with the weighted score and the completed exam cannot restart',async()=>{
  await task("await app.navigate('results');");const [file]=await Promise.all([page.waitForEvent('download'),page.locator('[data-action=assessment-csv]').click()]);
  const csv=fs.readFileSync(await file.path(),'utf8');assert.ok(csv.includes('"100";"100";'));await task("await app.navigate('home');");assert.equal(await page.locator('[data-action=start]').count(),0);assert.equal(await page.locator('[data-action=assessment-review]').count(),1);
 });
 await check('The instructor sees the selected cohort and can open the completed work',async()=>{
  await page.locator('[data-action=logout]').click();await page.locator('#auth-form').waitFor();await signIn(fixture.teacher);await page.locator('.assessment-roster tbody tr').first().waitFor();assert.equal(await page.locator('.assessment-roster tbody tr').count(),fixture.expectedCadets||20);
  await page.locator('.nav [data-page=results]').click();await page.locator('.assessment-roster [data-action=assessment-review]').first().click();await page.locator('.assessment-result').waitFor();
  await task("await app.navigate('more');");await page.getByRole('heading',{name:'Мій профіль'}).waitFor();
  assert.ok(!net.requests.some(r=>r.code==='PILOT_SCOPE'));
 });
 await check('One click downloads a complete Excel statement from one fresh server report',async()=>{
  await task("await app.navigate('results');");const before=net.requests.filter(r=>r.path==='/api/assessment/report').length;
  const [file]=await Promise.all([page.waitForEvent('download'),page.locator('[data-action=export-xlsx]').click()]);assert.ok(file.suggestedFilename().endsWith('.xlsx'));
  assert.equal(net.requests.filter(r=>r.path==='/api/assessment/report').length,before+1);
  const saved=path.join(screenshotDirectory,'downloaded-statement.xlsx');await file.saveAs(saved);
  execFileSync('python3',['-c',`import sys,openpyxl
w=openpyxl.load_workbook(sys.argv[1],data_only=True)
assert w.sheetnames==['Відомість','Підсумки','Параметри']
rows=list(w['Відомість'].iter_rows(min_row=4,values_only=True))
assert len(rows)==int(sys.argv[2])
assert any(r[5]==100 and r[6]==1 for r in rows)
assert any(r[9]=='Не розпочинав' and r[5] is None for r in rows)
assert all(c.data_type!='f' for s in w for row in s for c in row)
`,saved,String(fixture.expectedCadets||20)],{stdio:'pipe'});
 });
 if(!live)await check('The teacher publishes keys after confirmation; cadets see keys and new admission closes',async()=>{
  await page.locator('[data-action=assessment-release]').click();await page.locator('#modal[open]').waitFor();await page.locator('#modal button.primary').click();
  await page.getByRole('heading',{name:'Правильні відповіді відкриті'}).waitFor();
  await page.locator('[data-action=logout]').click();await page.locator('#auth-form').waitFor();await signIn(fixture.users[0]);
  await page.locator('[data-action=assessment-review]').click();await page.locator('.assessment-result').waitFor();assert.equal(await page.locator('.assessment-answer').count(),50);assert.equal(await page.locator('.assessment-review-locked').count(),0);
  await task("await app.navigate('home');");await page.locator('[data-action=logout]').click();await page.locator('#auth-form').waitFor();await signIn(fixture.users[4]);
  assert.equal(await page.locator('[data-action=start]').count(),0);assert.ok((await page.locator('.assessment-intro').innerText()).includes('Нові спроби закриті'));
 });
 await check('The single-test layout fits a narrow viewport without page overflow',async()=>{
  await task("await app.navigate('home');");await page.setViewportSize({width:390,height:844});await page.waitForTimeout(100);
  assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));await page.screenshot({path:path.join(screenshotDirectory,'single-test-mobile.png'),fullPage:true});
 });
 assert.deepEqual(errors,[]);saveEvidence(live?'live-single-test-ui':'single-test-ui',{date:new Date().toISOString(),syntheticOnly:!live,temporaryAccountsOnly:live,cohortCount:fixture.expectedCadets||20,checks,pageErrors:errors});
}finally{await browser?.close();server.closeAllConnections();await new Promise(r=>server.close(r));net.close();}
