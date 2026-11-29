import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import http from 'node:http';
import {createRequire} from 'node:module';
import {nativeStorageV2} from '../../source/tests/fixtures/native-storage-v2.mjs';
import {handleHostWindow} from '../../source/tests/fixtures/host-window.mjs';
import {transport,C,root,saveEvidence} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Profile synchronization tests use local synthetic records only.');
const {chromium}=createRequire(new URL('../../source/package.json',import.meta.url))('playwright');
const fixture=JSON.parse(fs.readFileSync(path.join(root,'.private/sync-fix-fixture.json'),'utf8'));
const net=transport(),web=path.join(root,'build/client/web'),errors=[],checks=[];
let outage=false;
const api=async(method,p,b={},token='')=>{const r=await net.raw({...C.payload(method,p,token,b),catalogProtocol:1,managementProtocol:1});if(!r.ok)throw Object.assign(Error(r.error||r.code),{code:r.code});return r;};
const teacher=await C.signIn(fixture.teacher.username,fixture.teacher.password,'',(p,b)=>api('POST',p,b));
const native=nativeStorageV2({rememberedSessions:true,authorize:async(uid,token)=>(await api('GET','/api/local-storage/key',{},token)).userId===uid});
const mime={'.js':'text/javascript','.mjs':'text/javascript','.css':'text/css','.html':'text/html','.png':'image/png','.ttf':'font/ttf','.wasm':'application/wasm'};
const server=http.createServer(async(req,res)=>{
 try{
  if(handleHostWindow(req,res))return;
  const route=new URL(req.url,'http://local').pathname;res.setHeader('Cache-Control','no-store');
  const json=value=>{res.setHeader('Content-Type','application/json');res.end(JSON.stringify(value));};
  let body;if(req.method==='POST'){const chunks=[];for await(const part of req)chunks.push(part);body=JSON.parse(Buffer.concat(chunks));}
  if(route==='/rpc')return json(outage&&body.path?.startsWith('/api/account-state')?{ok:false,code:'NETWORK',error:'Умовна втрата мережі.'}:await net.raw(body));
  if(route.startsWith('/updates/'))return json({ok:true,state:2,currentCode:10,currentVersion:'0.0.10',message:'Установлено актуальну версію.'});
  if(route==='/clock')return json({...await native.local(route),uptime:10000+performance.now()});
  if(/^\/(storage|vault|legacy)\//.test(route))return json(await native.local(route,body,req.headers['x-lk-vault']?{'X-LK-Vault':req.headers['x-lk-vault']}:{}));
  if(route==='/ping')return json({ok:true});
  const file=path.resolve(web,route==='/'?'index.html':route.slice(1));if(!file.startsWith(web+path.sep)||!fs.existsSync(file)){res.statusCode=404;res.end();return;}
  res.setHeader('Content-Type',mime[path.extname(file)]||'application/octet-stream');res.end(fs.readFileSync(file));
 }catch(error){res.setHeader('Content-Type','application/json');res.end(JSON.stringify({ok:false,code:error.code||'FIXTURE_ERROR',error:error.message}));}
});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
let browser,page;
const origin='http://127.0.0.1:'+server.address().port;
const nav=name=>page.locator('.nav [data-page='+name+']').click();
const doc=()=>api('GET','/api/account-state/document',{key:'test-draft'},teacher.token).then(r=>r.document);
async function check(name,fn){
 try{await fn();checks.push(name);console.log('PASS '+name);}
 catch(error){fs.writeFileSync(path.join(root,'.private/profile-sync-failure.txt'),String(error.stack||error)+'\n'+await page.locator('body').innerText());await page.screenshot({path:path.join(root,'.private/profile-sync-failure.png'),fullPage:true});throw error;}
}
try{
 browser=await chromium.launch({headless:true,args:['--no-sandbox'],executablePath:'/usr/bin/chromium'});
 page=await browser.newPage({viewport:{width:1920,height:1080},locale:'uk-UA'});page.setDefaultTimeout(20000);page.on('pageerror',error=>errors.push(error.message));
 await page.goto(origin+'/?key=profile-sync-ui');await page.locator('[data-role=instructor]').click();await page.locator('[name=username]').fill(fixture.teacher.username);await page.locator('[name=password]').fill(fixture.teacher.password);await page.locator('#auth-form button.primary').click();await page.locator('.layout').waitFor();
 await check('An incomplete editor draft synchronizes through real JSONB without the screenshot warning',async()=>{
  await nav('more');await page.locator('.profile-sync-summary').filter({hasText:'Чернетки синхронізовано'}).waitFor();await nav('tests');
  await page.locator('[data-action=new-test]').click();await page.locator('[data-draft=title]').fill('Чернетка для перевірки синхронізації');await nav('more');
  await page.locator('.profile-sync-summary').filter({hasText:'Чернетки синхронізовано'}).waitFor();
  assert.equal((await doc()).value.title,'Чернетка для перевірки синхронізації');assert.equal(await page.getByText('Сервер не підтвердив збереження чернетки.',{exact:false}).count(),0);
 });
 await check('Profile cards have one update status, compact controls and no duplicate theme action',async()=>{
  assert.equal(await page.locator('#update-message').count(),1);assert.equal(await page.locator('#profile-sync-state').count(),1);assert.equal(await page.locator('.profile-identity [data-action=theme]').count(),0);
  const button=await page.locator('.profile-updates [data-action=check-update]').boundingBox(),panel=await page.locator('.profile-updates').boundingBox();assert.ok(button.width<panel.width-60);
  assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));
  await page.screenshot({path:path.join(root,'evidence/profile-sync-desktop.png'),fullPage:true});
 });
 await check('An offline change is preserved and both visible retry controls recover synchronization',async()=>{
  outage=true;await nav('tests');await page.locator('[data-action=new-test]').click();await page.locator('[data-draft=title]').fill('Правка під час втрати мережі');await nav('more');await page.locator('#profile-sync-state [data-action=refresh]').click();
  await page.locator('.profile-sync-error').filter({hasText:'Умовна втрата мережі'}).waitFor();
  assert.equal(await page.locator('#durability-status [data-action=refresh]').count(),1);
  const saved=await page.evaluate(async()=>(await import('/app.js')).account().draft.title);assert.equal(saved,'Правка під час втрати мережі');
  outage=false;await page.locator('#profile-sync-state [data-action=refresh]').click();await page.locator('.profile-sync-summary').filter({hasText:'Чернетки синхронізовано'}).waitFor();assert.equal((await doc()).value.title,saved);
 });
 await check('A genuine second-PC conflict remains visible and choosing local preserves the other copy',async()=>{
  outage=true;await nav('tests');await page.locator('[data-action=new-test]').click();await page.locator('[data-draft=title]').fill('Версія на цьому ПК');await nav('more');
  const remote=await doc();await api('POST','/api/account-state/document',{key:'test-draft',expectedRevision:remote.revision,requestId:crypto.randomUUID(),value:{...remote.value,title:'Версія другого ПК'}},teacher.token);
  outage=false;await page.locator('#profile-sync-state [data-action=refresh]').click();await page.locator('#profile-sync-state [data-action=sync-conflicts]').waitFor();
  await page.locator('#profile-sync-state [data-action=sync-conflicts]').click();await page.locator('#modal [data-action=sync-use-local]').click();await page.locator('#modal[open]').waitFor({state:'hidden'});await page.locator('.profile-sync-summary').filter({hasText:'Чернетки синхронізовано'}).waitFor();
  assert.equal((await doc()).value.title,'Версія на цьому ПК');const backup=await page.evaluate(async()=>(await import('/app.js')).account().syncBackups[0].value.title);assert.equal(backup,'Версія другого ПК');
 });
 await check('Profile remains readable on laptop and mobile widths with no page overflow',async()=>{
  for(const width of [1366,390]){await page.setViewportSize({width,height:900});assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));await page.locator('.profile-updates button').scrollIntoViewIfNeeded();}
  await page.screenshot({path:path.join(root,'evidence/profile-sync-mobile.png'),fullPage:true});
 });
 assert.deepEqual(errors,[]);saveEvidence('profile-sync-ui',{date:new Date().toISOString(),syntheticOnly:true,passed:checks.length,checks,pageErrors:errors,browser:await browser.version()});
}finally{await browser?.close();await new Promise(resolve=>server.close(resolve));net.close();}
