import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import http from 'node:http';
import {createRequire} from 'node:module';
import {nativeStorageV2} from '../../source/tests/fixtures/native-storage-v2.mjs';
import {handleHostWindow} from '../../source/tests/fixtures/host-window.mjs';
import {transport,credentials,root,saveEvidence} from './support.mjs';
const {chromium}=createRequire(new URL('../../source/package.json',import.meta.url))('playwright');
const net=transport(),web=path.join(root,'build/client/web'),errors=[],missingBackups=[],checks=[],timings=[];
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
async function check(name,work){try{await work();}catch(error){console.error('UI_FAILURE '+name+'\n'+(await page.locator('body').innerText()).slice(-2500)+'\n'+JSON.stringify(net.requests.slice(-12)));throw error;}checks.push(name);console.log('PASS '+name);}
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
try{
 browser=await chromium.launch({headless:true,args:['--no-sandbox'],executablePath:process.env.LITAKOVA_CHROMIUM_EXECUTABLE||'/usr/bin/chromium'});
 page=await browser.newPage({viewport:{width:1440,height:1040},locale:'uk-UA'});page.setDefaultTimeout(45000);page.on('pageerror',e=>errors.push(e.message));page.on('dialog',d=>d.accept());
 await check('The real pilot app logs in and opens an encrypted protocol-2 vault',async()=>{
  await page.goto(origin+'/?key=pilot-ui');await page.locator('#auth-form').waitFor();assert.match(await page.locator('#pilot-note').innerText(),/ПІЛОТ SUPABASE/);
  await page.locator('[data-role=cadet]').click();await page.locator('[name=group]').selectOption({label:credentials.group.name});
  await page.locator('[name=username]').fill(credentials.users[1].username);await page.locator('[name=password]').fill(credentials.users[1].password);
  await page.locator('#auth-form button.primary').click();await page.locator('.layout').waitFor();
  await page.locator('.nav [data-page=tests]').click();await page.locator('[data-action=start][data-id="pilot-training-50"]').waitFor();
  assert.equal(native.profile.storageProtocol,2);assert.ok(native.profile.accounts['pilot-cadet']);assert.ok(!JSON.stringify(native.snapshot()).includes(credentials.users[1].password));
 });
 await check('One start RPC displays question one; all 50 real answer selections persist',async()=>{
  await start('pilot-training-50');assert.deepEqual(timings.at(-1).rpc,['/api/tests/pilot-training-50/start']);
  for(let i=0;i<50;i++){
   await page.locator('.question-nav [data-q="'+i+'"].current').waitFor();await page.locator('[data-run-answer]').first().check();
   if(i<49){await page.locator('[data-action=next]').click();}
  }
  await task("await app.persist();if(Object.keys(app.account().run.answers).length!==50)throw Error('Missing local answers');");
  await page.screenshot({path:path.join(root,'evidence/pilot-training-50.png'),fullPage:true});
 });
 await check('Offline finish retains the complete work; reconnect uploads it once',async()=>{
  outage=true;await page.locator('[data-action=finish]').click();await page.locator('#modal button.primary').click();await page.locator('.result-card').waitFor();
  await task("if(app.account().pending.length!==1)throw Error('Result was not queued');");
  outage=false;const started=performance.now();await task('await app.syncQueue(true);');timings.push({action:'finish after reconnect',test:'pilot-training-50',ms:Math.round(performance.now()-started)});
  await task("if(app.account().pending.length)throw Error('Delivery still pending');const r=app.account().results.find(r=>r.testId==='pilot-training-50');if(r?.score!==100)throw Error('Incorrect grade');");
 });
 await check('The server exam starts through the same current application controller',async()=>{
  await start('pilot-exam-50');assert.deepEqual(timings.at(-1).rpc,['/api/exam-session/start']);
  await task("const r=app.account().run;if(!r.deadline||r.examProtocol!==1)throw Error('No server attempt');for(const q of r.test.questions)r.answers[String(q.id)]=q.answers[0].id;await app.persist();");
 });
 await check('Losing the committed finish reply keeps the attempt; retry restores the same result',async()=>{
  loseFinishReply=true;await page.locator('[data-action=finish]').click();await page.locator('#modal button.primary').click();
  await until(()=>droppedFinish);await page.locator('#modal[open]').waitFor({state:'detached'});
  await page.waitForFunction(()=>document.body.innerText.includes('Очікуємо підтвердження сервера'));
  assert.ok(droppedFinish);await task("if(!app.account().run?.finishRequested)throw Error('Finish intent lost');");
  outage=false;const started=performance.now();await task('await app.finishRun();');await page.locator('.result-card').waitFor();timings.push({action:'finish retry after lost acknowledgement',test:'pilot-exam-50',ms:Math.round(performance.now()-started)});
  await task("const rs=app.account().results.filter(r=>r.testId==='pilot-exam-50');if(rs.length!==1||rs[0].score!==100)throw Error('Duplicate or wrong result');");
  assert.ok(!(await page.locator('body').innerText()).includes('Відповідь недоступна'));
  await page.screenshot({path:path.join(root,'evidence/pilot-exam-result.png'),fullPage:true});
 });
 await check('A cold page reload restores the private account and accepted results',async()=>{
  await page.reload();await page.locator('.layout').waitFor();await task("const rs=app.account().results;if(!rs.some(r=>r.testId==='pilot-training-50')||!rs.some(r=>r.testId==='pilot-exam-50'))throw Error('Results lost after reload');");
 });
 assert.deepEqual(errors,[]);saveEvidence(process.env.PILOT_LIVE==='1'?'live-ui':'local-ui',{date:new Date().toISOString(),backend:process.env.PILOT_LIVE==='1'?'Supabase Edge + PostgreSQL':'local PostgreSQL 17',latencyComparableToProduction:process.env.PILOT_LIVE==='1',checks,timings,pageErrors:errors,expectedMissingBackupProbes:missingBackups,encryptedLocalStorage:true});
}finally{await browser?.close();server.closeAllConnections();await new Promise(r=>server.close(r));net.close();}
