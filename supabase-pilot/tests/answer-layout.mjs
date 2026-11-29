import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import http from 'node:http';
import {createRequire} from 'node:module';
import {fileURLToPath} from 'node:url';
import * as C from '../../source/web/core.js';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const web=path.join(root,'build/client/web');
const {chromium}=createRequire(new URL('../../source/package.json',import.meta.url))('playwright');
const privateFile=process.env.PILOT_LAYOUT_EXAM;
let test;
if(privateFile){
 const file=path.resolve(privateFile);
 if(!file.startsWith(path.join(root,'.private')+path.sep))throw Error('Real exam input must stay in .private');
 const source=JSON.parse(fs.readFileSync(file,'utf8'));
 test={...source,questions:source.questions.map(q=>({id:q.id,type:'choice',text:q.text,maxPoints:q.maxPoints,answers:q.answers.map(a=>({id:a.id,text:a.text}))}))};
}else{
 test={id:'layout-check',title:'Пробний іспит — перевірка відображення',mode:'exam',questions:Array.from({length:50},(_,i)=>({id:'q-'+i,type:'choice',text:'Уважно прочитайте запитання й порівняйте чотири наведені варіанти. Яка відповідь найточніше відповідає наведеній умові завдання?',answers:Array.from({length:4},(_,j)=>({id:'a-'+i+'-'+j,text:'Варіант '+(j+1)+'. '+('Повний текст відповіді має залишатися видимим та доступним для вибору. ').repeat(2)}))}))};
}
const app=fs.readFileSync(path.join(web,'app.js'),'utf8');
const source=app.match(/^function runner\(\)\{.*$/m)?.[0];assert.ok(source);
const r={test,index:0,answers:{},examProtocol:1};
const person={fullName:'Умовний курсант · Перевірка',groupName:'Пробна група'};
const notice=()=>'<div id="exam-state" class="sync-status" role="status"><span>Спробу збережено в акаунті. Можна продовжити з іншого ПК.</span><button data-action="sync-exam">Зберегти зараз</button></div>';
const render=new Function('C','account','user','examSession','examNotice','storageNotice','e','id',`return (${source});`)(C,()=>({run:r}),()=>person,{editable:()=>true},notice,()=>'',C.esc,C.id);
const server=http.createServer((req,res)=>{
 const url=new URL(req.url,'http://local');res.setHeader('Cache-Control','no-store');
 if(url.pathname==='/style.css'){res.setHeader('Content-Type','text/css');res.end(fs.readFileSync(path.join(web,'style.css')));return;}
 r.index=Number(url.searchParams.get('question')||0);
 res.setHeader('Content-Type','text/html; charset=utf-8');
 res.end('<!doctype html><html lang="uk"><meta name="viewport" content="width=device-width,initial-scale=1"><link rel="stylesheet" href="/style.css"><body class="assessment-running"><aside id="pilot-note">Пробне тестування · Один іспит</aside><main id="app">'+render()+'</main></body></html>');
});
await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
let browser;
const sweeps=[],screenshots=path.join(root,privateFile?'.private/answer-layout':'evidence');fs.mkdirSync(screenshots,{recursive:true});
try{
 browser=await chromium.launch({headless:true,args:['--no-sandbox'],executablePath:process.env.LITAKOVA_CHROMIUM_EXECUTABLE||'/usr/bin/chromium'});
 const page=await browser.newPage({locale:'uk-UA'});
 for(const size of [{width:1920,height:960},{width:1366,height:650},{width:1024,height:600},{width:910,height:512}]){
  await page.setViewportSize(size);let bottom=0;
  for(let q=0;q<test.questions.length;q++){
   if(q===0)await page.goto('http://127.0.0.1:'+server.address().port+'/?question=0');
   else{r.index=q;await page.locator('#app').evaluate((el,html)=>{el.innerHTML=html;scrollTo(0,0);},render());}
   const layout=await page.locator('.run-answers').evaluate(el=>({
    answers:[...el.querySelectorAll('.answer')].map(a=>{const r=a.getBoundingClientRect(),s=a.querySelector('span');return {top:r.top,bottom:r.bottom,unclipped:s.scrollHeight<=s.clientHeight+1};}),
    horizontalOverflow:document.documentElement.scrollWidth>innerWidth+1,scrollY
   }));
   assert.equal(layout.answers.length,4);assert.equal(layout.horizontalOverflow,false);assert.equal(layout.scrollY,0);
   assert.ok(layout.answers.every(a=>a.top>=0&&a.bottom<=size.height&&a.unclipped),`Four full choices must fit at ${size.width}x${size.height}, question ${q+1}`);
   bottom=Math.max(bottom,...layout.answers.map(a=>a.bottom));
  }
  await page.screenshot({path:path.join(screenshots,`answers-${size.width}x${size.height}.png`),fullPage:true});
  sweeps.push({...size,questions:test.questions.length,maxAnswerBottom:Math.ceil(bottom)});
 }
 const last=page.locator('[data-run-answer]').last();await last.focus();await page.keyboard.press('Space');assert.equal(await last.isChecked(),true);
 await page.locator('.runner-navigation summary').click();assert.equal(await page.locator('.question-nav button').count(),test.questions.length);assert.equal(await page.locator('.question-nav button').first().isVisible(),true);
 await page.setViewportSize({width:390,height:844});await page.reload();
 assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1));
 assert.equal(await page.locator('.answer').count(),4);
 const report={date:new Date().toISOString(),realQuestionTextPublished:false,privateQuestionInput:Boolean(privateFile),sweeps,checks:['Four complete answers stay in the initial viewport for every question','Fourth choice can be selected with the keyboard','All question numbers remain accessible in the expandable index','Narrow screens retain all answer text without horizontal page overflow']};
 fs.writeFileSync(path.join(root,'evidence',privateFile?'answer-layout-real.json':'answer-layout.json'),JSON.stringify(report,null,2)+'\n');
 console.log(JSON.stringify(report));
}finally{await browser?.close();server.closeAllConnections();await new Promise(resolve=>server.close(resolve));}
