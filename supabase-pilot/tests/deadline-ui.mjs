import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import http from 'node:http';
import {createRequire} from 'node:module';
import {execFileSync} from 'node:child_process';
import {nativeStorageV2} from '../../source/tests/fixtures/native-storage-v2.mjs';
import {handleHostWindow} from '../../source/tests/fixtures/host-window.mjs';
import {transport,credentials,root,saveEvidence,C} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Deadline UI fixtures are local only.');
const {chromium}=createRequire(new URL('../../source/package.json',import.meta.url))('playwright');
const net=transport(),web=path.join(root,'build/client/web'),errors=[],missingBackups=[];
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
   if(body.path==='/api/exam-session/start'&&reply.document?.value){
    const value=reply.document.value;const deadline=reply.serverNow+2600;
    value.deadline=deadline;value.startedAt=deadline-3600000;
    // Exercise both checkbox events of the double-choice question. Only this
    // synthetic server snapshot is reordered; the generated app is unchanged.
    value.test.questions.sort((a,b)=>keyMap[b.id].length-keyMap[a.id].length);
    const snapshot="'"+JSON.stringify(value.test).replaceAll("'","''")+"'::jsonb";
    execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:`update litakova_pilot.attempts set deadline=to_timestamp(${deadline}/1000.0),started_at=to_timestamp(${value.startedAt}/1000.0),visible_test=${snapshot} where id='${value.submissionId}';`,encoding:'utf8'});
   }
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
const fixture=JSON.parse(fs.readFileSync(fixtureFile,'utf8'));
const testSource=JSON.parse(fs.readFileSync(fixture.sourceFile||path.join(root,'.private/single-test-fixture-source.json'),'utf8'));
const keyMap=Object.fromEntries(testSource.questions.map(q=>[q.id,q.answers.filter(a=>a.isCorrect).map(a=>a.id)]));
async function signIn(u){
 await page.locator('[data-role='+u.role+']').click();if(u.role==='cadet')await page.locator('[name=group]').selectOption({label:fixture.group.name});
 await page.locator('[name=username]').fill(u.username);await page.locator('[name=password]').fill(u.password);await page.locator('#auth-form button.primary').click();await page.locator('.layout').waitFor();
}

try{
 browser=await chromium.launch({headless:true,args:['--no-sandbox'],executablePath:'/usr/bin/chromium'});
 page=await browser.newPage({viewport:{width:1366,height:650},locale:'uk-UA'});page.setDefaultTimeout(15000);page.on('dialog',d=>d.accept());
 await page.goto(origin+'/?key=deadline-audit');await page.locator('#auth-form').waitFor();await signIn(fixture.users[3]);
 await page.locator('[data-action=start]').click();await page.locator('#modal button.primary').click();await page.locator('.runner').waitFor();
 const state=await page.evaluate(async()=>{const r=(await import('/app.js')).account().run;return {deadline:r.deadline,qid:r.test.questions[r.index].id};});
 assert.equal(keyMap[state.qid].length,2);
 const wait=state.deadline-Date.now()-400;if(wait>0)await page.waitForTimeout(wait);
 for(const aid of keyMap[state.qid])await page.locator('[data-run-answer="'+aid+'"]').check();
 const chosen=await page.evaluate(async()=>{const r=(await import('/app.js')).account().run;return {selected:Object.keys(r.answers).length,deadline:r.deadline,at:Date.now(),answers:r.answers};});
 assert.ok(chosen.at<chosen.deadline,'The correct choice must be made before the server deadline');assert.equal(chosen.selected,1);
 await page.locator('.assessment-result').waitFor();
 const result=await page.evaluate(async()=>(await import('/app.js')).account().results.find(r=>r.testId==='assessment-fixture'));
 const report={scenario:'pre-deadline-choice-is-counted',selectedBeforeDeadlineMs:chosen.deadline-chosen.at,locallySelectedQuestions:chosen.selected,serverCorrect:result.correct,serverEarnedPoints:result.earnedPoints,expectedEarnedPoints:2,completionObserved:true};
 assert.equal(result.correct,1);assert.equal(result.earnedPoints,2);assert.deepEqual(errors,[]);
 saveEvidence('deadline-ui',{date:new Date().toISOString(),syntheticOnly:true,...report,checks:['An answer chosen before the deadline is retained by automatic completion in the actual generated app']});console.log('PASS deadline UI '+JSON.stringify(report));

}finally{await browser?.close();server.closeAllConnections();await new Promise(r=>server.close(r));net.close();}
