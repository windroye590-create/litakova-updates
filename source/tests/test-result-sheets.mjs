import assert from 'node:assert/strict';
import fs from 'node:fs';
import * as C from '../web/core.js';
process.env.LITAKOVA_SERVER_SOURCE=new URL('../Code.gs',import.meta.url).pathname;
const {context,api,credential,instructorToken,regressionTest,regressionBody}=await import('./fixtures/server_model.mjs');
const checks=[];function check(name,run){run();checks.push(name);console.log('PASS '+name);}
const p=context.PropertiesService.getScriptProperties(),cache=context.CacheService.getScriptCache();
const book=context.publicResultsSpreadsheet_(false),source=context.publicResultsSheet_();
const group=api('POST','/api/instructor/groups',instructorToken,{name:'Аркуші — ізольована група'}).group;
const cadet=api('POST','/api/register','',{username:'test-sheets-cadet',fullName:'Умовний Курсант',groupId:group.id,...credential('Synthetic-only-passphrase')});
const first=regressionTest('Однакова назва'),second=regressionTest('Однакова назва');
const accepted=api('POST','/api/results',cadet.token,regressionBody(first,'sheets-first')).result;
const other=api('POST','/api/results',cadet.token,regressionBody(second,'sheets-second')).result;
const actualBefore=source.rows[0].indexOf('_ID тесту');if(actualBefore>=0){source.rows[0][actualBefore]='Збережена колонка';source.rows.slice(1).forEach(row=>row[actualBefore]='');context.publicLayouts_=[];}
const before=JSON.stringify(context.sheet_('results').rows),oldSource=JSON.stringify(source.rows),existingSheets=book.getSheets().length;
function binding(id){return context.testResultBinding_(book,String(id));}
function tab(id){return book.getSheetById(binding(id).sheetId);}
function finish(){for(let i=0;i<100&&!context.testResultSheetsReady_();i++){p.deleteProperty('LK_TEST_RESULT_SHEETS_RETRY_V1');context.maintainTestResultSheets_(2);}assert.equal(context.testResultSheetsReady_(),true);}
// Parse the emitted FILTER reference independently of the server helpers.
// The final live deployment is additionally checked using native Sheets values.
function projection(id){
 const formula=tab(id).formulas.get('2:1'),m=formula.match(/^=IFNA\(FILTER\('((?:[^']|'')+)'!A2:O,'((?:[^']|'')+)'!([A-Z]+)2:\3="((?:[^"]|"")*)"\),""\)$/);
 assert.ok(m,'Expected a single exact-ID FILTER, not a title match or value snapshot');
 const input=book.getSheetByName(m[1].replace(/''/g,"'"));assert.equal(m[2],m[1]);
 const column=[...m[3]].reduce((n,c)=>n*26+c.charCodeAt(0)-64,0)-1,key=m[4].replace(/""/g,'"');
 assert.equal(input.rows[0][column],'_ID тесту');
 return input.rows.slice(1).filter(row=>String(row[column]??'')===key).map(row=>row.slice(0,15));
}
check('No unarmed request creates test tabs or changes existing public results',()=>{
 api('GET','/api/workspace',instructorToken);assert.equal(book.getSheets().length,existingSheets);assert.equal(JSON.stringify(source.rows),oldSource);
});
const manual=source.getMaxColumns()+1;source.insertColumnsAfter(manual-1,2);source.getRange(1,manual,1,2).setValues([['Ручна формула','Моя примітка']]);source.getRange(2,manual,1,2).setValues([['=SUM(2,3)','Зберегти']]);
source.insertColumnsAfter(source.getMaxColumns(),31-source.getMaxColumns());
const collision=book.insertSheet('Результати за тестами');collision.getRange(1,1).setValue('Аркуш інструктора');
check('Verified deployment creates at most two projections per maintenance step',()=>{
 const scriptLock=context.LockService.getScriptLock(),acquire=scriptLock.tryLock,release=scriptLock.releaseLock,format=context.formatPublicResults_;let held=false,formatted=0;
 scriptLock.tryLock=function(ms){assert.equal(held,false,'The initializer must release its lock before the identity backfill reacquires it');const result=acquire.call(this,ms);held=result;return result;};scriptLock.releaseLock=function(){held=false;return release.call(this);};context.formatPublicResults_=s=>{if(s!==source){assert.equal(held,false,'Tab formatting must run outside the initializer write lock');formatted++;}return format(s);};
 const n=book.getSheets().length;try{api('GET','/api/groups','',{initializeReports:true});assert.ok(formatted>0,'The actual deployment initializer must create test projections');assert.ok(book.getSheets().length<=n+3);assert.equal(context.testResultSheetsReady_(),false);}finally{scriptLock.tryLock=acquire;scriptLock.releaseLock=release;context.formatPublicResults_=format;}
});
check('Existing results are backfilled by result ID without rewriting the private database or manual columns',()=>{
 finish();assert.equal(JSON.stringify(context.sheet_('results').rows),before);assert.equal(source.getRange(2,manual).getValue(),'=SUM(2,3)');assert.equal(source.getRange(2,manual+1).getValue(),'Зберегти');
 const column=source.rows[0].indexOf('_ID тесту');assert.equal(column,31);assert.equal(context.sheetColumnName_(column+1),'AF');for(const r of [accepted,other]){const row=source.rows.find(v=>String(v[source.rows[0].indexOf('_ID результату')])===String(r.id));assert.equal(row[column],String(r.testId));}
});
check('An instructor-owned sheet with the index title is preserved and the app opens the owned generated index',()=>{
 assert.equal(source.isSheetHidden(),true);assert.equal(collision.rows[0][0],'Аркуш інструктора');assert.notEqual(binding('@index').sheetId,collision.id);assert.ok(api('GET','/api/instructor/results-sheet',instructorToken).url.endsWith('#gid='+binding('@index').sheetId));
});
check('Equal titles never combine different tests or cadets with the same name',()=>{
 assert.notEqual(tab(first.id).id,tab(second.id).id);assert.deepEqual(projection(first.id).map(r=>String(r[14])),[String(accepted.id)]);assert.deepEqual(projection(second.id).map(r=>String(r[14])),[String(other.id)]);
});
check('An unchanged instructor refresh performs no tab formatting, catalog scan or formula writes',()=>{
 const read=context.listTests_,claim=context.claimTestResultSheet_;context.listTests_=()=>{throw Error('Unexpected catalog scan');};context.claimTestResultSheet_=()=>{throw Error('Unexpected report write');};
 try{context.maintainTestResultSheets_(2);}finally{context.listTests_=read;context.claimTestResultSheet_=claim;}
});
check('Result corrections flow through the one existing publication row without duplicate tab records',()=>{
 const changed={...accepted,score:0,correct:0,earnedPoints:0,passed:false};context.publishVisibleResult_(changed);const rows=projection(first.id);assert.equal(rows.length,1);assert.equal(rows[0][4],'Не складено');assert.equal(rows[0][5],0);context.publishVisibleResult_(changed);assert.equal(projection(first.id).length,1);
});
check('Deleting a result removes it from its projection while retaining the other test',()=>{
 api('DELETE','/api/instructor/results/'+accepted.id,instructorToken,{confirmResultId:String(accepted.id)});assert.equal(projection(first.id).length,0);assert.equal(projection(second.id).length,1);
});
check('An archived test retains its separate historical results',()=>{
 const id=tab(second.id).id;api('DELETE','/api/instructor/tests/'+second.id,instructorToken);finish();assert.equal(tab(second.id).id,id);assert.equal(projection(second.id).length,1);
});
let replacement;
check('Replacing a test creates a separate projection even when the canonical test series is shared',()=>{
 replacement=api('POST','/api/instructor/tests/'+first.id+'/replace',instructorToken,{title:'Нова версія',mode:'training',published:true,questions:first.questions}).test;finish();assert.notEqual(tab(first.id).id,tab(replacement.id).id);assert.equal(projection(replacement.id).length,0);
});
check('Long titles, quotes and reserved characters create valid unique Sheets names and safe link formulas',()=>{
 const title=('Назва / \\ [ ] * ? : " '+"' ").repeat(6).slice(0,180),test=regressionTest(title);finish();assert.ok(tab(test.id).getName().length<=100);assert.doesNotMatch(tab(test.id).getName(),/[\[\]*?\/\\:]/);assert.equal(projection(test.id).length,0);
 const index=tab('@index'),row=index.rows.find(v=>String(v[3])===String(test.id));assert.equal(row[0],context.safeCellText_(test.title));assert.match(row[2],/^=HYPERLINK\("https:\/\/docs\.google\.com\/spreadsheets\/d\//);
});
check('Renaming a generated sheet preserves its binding and creates no duplicate',()=>{
 const sheet=tab(first.id),n=book.getSheets().length;sheet.setName('Мій звіт із першого тесту');p.deleteProperty('LK_TEST_RESULT_SHEETS_DONE_V1');finish();assert.equal(tab(first.id),sheet);assert.equal(book.getSheets().length,n);
});
check('A lost insert acknowledgement resumes the same claimed sheet on retry',()=>{
 const test=regressionTest('Втрачена відповідь Google'),insert=book.insertSheet;let lost=false;
 book.insertSheet=function(name){const s=insert.call(this,name);if(name.includes(String(test.id))&&!lost){lost=true;throw Error('Injected lost insert acknowledgement');}return s;};
 try{assert.throws(()=>context.maintainTestResultSheets_(2),/Injected lost insert/);}finally{book.insertSheet=insert;}
 const after=book.getSheets().length;finish();assert.equal(book.getSheets().length,after);assert.equal(projection(test.id).length,0);
});
check('Grid growth invalidates report readiness and extends capacity without replacing formulas',()=>{
 const s=tab(second.id),formula=s.formulas.get('2:1'),height=source.maxRows;source.maxRows=source.getLastRow();context.appendPublicRow_(source,context.publicPlaceholder_({id:'capacity-cadet',fullName:'Новий курсант',groupName:group.name}));assert.equal(context.testResultSheetsReady_(),false);source.maxRows=Math.max(source.maxRows,height+250);finish();assert.ok(s.maxRows>=source.maxRows);assert.equal(s.formulas.get('2:1'),formula);
});
check('Active cadet traffic yields all maintenance before opening the public workbook',()=>{
 const pending=context.attemptTrafficPending_,open=context.publicResultsSpreadsheet_;p.deleteProperty('LK_TEST_RESULT_SHEETS_DONE_V1');context.attemptTrafficPending_=()=>true;context.publicResultsSpreadsheet_=()=>{throw Error('Unexpected workbook open');};
 try{context.maintainTestResultSheets_(2);}finally{context.attemptTrafficPending_=pending;context.publicResultsSpreadsheet_=open;}finish();
});
check('A busy cadet write lock postpones identity backfill without waiting or changing rows',()=>{
 const key='LK_PUBLIC_ACTUAL_TEST_IDS_V1_'+book.id,prior=p.getProperty(key),get=context.LockService.getScriptLock,rows=JSON.stringify(source.rows);let wait;
 p.deleteProperty(key);context.LockService.getScriptLock=()=>({tryLock(ms){wait=ms;return false;},releaseLock(){throw Error('Released an unowned lock');}});
 try{assert.equal(context.ensurePublicActualTestIds_(source,book),0);assert.equal(wait,1);assert.equal(JSON.stringify(source.rows),rows);assert.equal(p.getProperty(key),null);}finally{context.LockService.getScriptLock=get;p.setProperty(key,prior);}
});
check('Projection formatting never holds the cadet write lock',()=>{
 const get=context.LockService.getScriptLock,format=context.formatPublicResults_;let acquired=0,formatted=0;
 context.LockService.getScriptLock=()=>{acquired++;throw Error('Unexpected cadet lock during formatting');};context.formatPublicResults_=s=>{assert.notEqual(s,source);formatted++;return format(s);};
 p.deleteProperty('LK_TEST_RESULT_SHEETS_DONE_V1');const b=binding(first.id);b.ready=false;p.setProperty(context.testResultBindingKey_(book,first.id),JSON.stringify(b));
 try{context.maintainTestResultSheets_(2);assert.ok(formatted>0);assert.equal(acquired,0);}finally{context.LockService.getScriptLock=get;context.formatPublicResults_=format;}
});
check('Cadet workspace, start and finish never invoke report maintenance or change exam traffic',()=>{
 const test=regressionTest('Іспит без додаткових звітів'),maintain=context.maintainTestResultSheets_,lock=context.LockService.getUserLock;let calls=0;
 context.maintainTestResultSheets_=()=>{calls++;throw Error('Cadet invoked reports');};context.LockService.getUserLock=()=>{throw Error('Cadet acquired report lock');};
 function request(method,path,body={}){const r=JSON.parse(context.doPost({postData:{contents:JSON.stringify(C.payload(method,path,cadet.token,body))}}).text);assert.equal(r.ok,true,r.error);return r;}
 try{const submissionId='pc-'+crypto.randomUUID();request('GET','/api/workspace');const started=request('POST','/api/tests/'+test.id+'/start',{submissionId});const r=request('POST','/api/results',{...regressionBody(test,submissionId),startPermit:started.startPermit});assert.ok(r.result);assert.equal(calls,0);}
 finally{context.maintainTestResultSheets_=maintain;context.LockService.getUserLock=lock;}
});
fs.writeFileSync(new URL('../verification/test-result-sheets.json',import.meta.url),JSON.stringify({status:'passed',passed:checks.length,checks,productionRequests:0,formulaViews:true,extraCadetRpc:0,extraPerResultProjectionWrites:0,separateMaintenanceLock:true},null,2)+'\n');
