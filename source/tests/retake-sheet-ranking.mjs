// Regression for the managed ranking sheet. No connection to a live Google file.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {audit,model} from './storage-recovery/support.mjs';
import {buildRanking} from '../web/results.js';

const {api,check,finish}=audit('retake-sheet-ranking');
const {context,instructorToken:teacher,credential,regressionTest,regressionBody}=model;
const [oldFormula,newFormula]=JSON.parse(execFileSync('python3',['-c',
 'import json,ranking_sheet as r;print(json.dumps([r.summary_formula(legacy=True),r.summary_formula()]))'
],{cwd:new URL('../release-tools/',import.meta.url),encoding:'utf8'}));
const group=api('POST','/api/instructor/groups',teacher,{name:'Синтетична група рейтингу'}).group;
const cadet=api('POST','/api/register','',{username:'sheet-ranking-cadet',fullName:'Синтетичний Курсант',
 groupId:group.id,...credential('synthetic-only-ranking')});
const source=regressionTest('Тест 50',50);
function submit(test,correct){
 const submissionId='pc-'+crypto.randomUUID();
 const {startPermit}=api('POST','/api/tests/'+test.id+'/start',cadet.token,{submissionId});
 const answers=regressionBody(api('GET','/api/tests/'+test.id,teacher).test,submissionId);
 for(const answer of answers.answers.slice(correct))answer.answerId='0';
 return api('POST','/api/results',cadet.token,{...answers,startPermit}).result;
}
const original=submit(source,33);
const copy=api('POST','/api/instructor/tests/'+source.id+'/individual-retake',teacher,{
 userId:String(cadet.user.id),requestId:crypto.randomUUID()
}).test;
const retake=submit(copy,39);
const book=context.publicResultsSpreadsheet_(false),sheet=context.publicResultsSheet_();
const ranking=book.insertSheet('Рейтинг');
ranking.insertColumnsAfter(1,20);
const anchor=ranking.getRange(5,7);
sheet.insertColumnsAfter(sheet.getMaxColumns(),32-sheet.getMaxColumns());
for(const [name,column] of [['_ID тесту',32],['_Ключ тесту',30]]){
 const from=sheet.rows[0].indexOf(name)+1;
 sheet.moveColumns(sheet.getRange(1,from,sheet.getMaxRows(),1),column);
}
context.publicLayouts_=[];
const header=sheet.rows[0],key=header.indexOf('_Ключ тесту'),testId=header.indexOf('_ID тесту'),resultId=header.indexOf('_ID результату');
const row=r=>sheet.rows.find(v=>String(v[resultId])===String(r.id));
const initialize=()=>api('GET','/api/groups','',{initializeReports:true});
const ready=()=>JSON.parse(context.doGet().text).individualRetakeRankingReady;
const previous=()=>anchor.getFormulas()[0][0];
context.CacheService.getScriptCache().remove('LK_ATTEMPT_TRAFFIC_V1');
for(let i=0;i<20;i++)if(api('GET','/api/public-table-sync',teacher).publicTableSync?.pendingCount===0)break;
await check('Automatic sync marks only individual retakes and keeps real IDs and both scores',()=>{
 assert.equal(row(retake)[key],'retake:'+copy.id);
 assert.equal(String(row(original)[key]),String(source.id));
 assert.equal(String(row(retake)[testId]),String(copy.id));
 assert.deepEqual([row(original)[9],row(retake)[9]],[33,39]);
});
row(retake)[key]=String(copy.id); // already synced by a 1.2.70 server
const snapshot=JSON.stringify(sheet.rows);
await check('A custom formula is never overwritten and no ordinary call initializes reports',()=>{
 anchor.setFormula('=1+2');api('GET','/api/groups');
 assert.equal(ready(),false);
 assert.throws(initialize,e=>e.code==='RANKING_FORMULA_CHANGED');
 assert.equal(previous(),'=1+2');assert.equal(JSON.stringify(sheet.rows),snapshot);assert.equal(ready(),false);
});
await check('A partial migration can resume after losing the formula write acknowledgement',()=>{
 anchor.setFormula(oldFormula);
 const proto=Object.getPrototypeOf(anchor),set=proto.setFormula;
 proto.setFormula=function(value){
  const result=set.call(this,value);
  if(this.sheet===ranking&&value===newFormula)throw Error('Synthetic interrupted formula update');
  return result;
 };
 try{assert.throws(initialize);}finally{proto.setFormula=set;}
 assert.equal(previous(),newFormula);assert.equal(ready(),false);
 initialize();assert.equal(ready(),true);
 assert.equal(row(retake)[key],'retake:'+copy.id);
 const expected=JSON.parse(snapshot);
 expected.find(r=>String(r[resultId])===String(retake.id))[key]='retake:'+copy.id;
 assert.equal(JSON.stringify(sheet.rows),JSON.stringify(expected));
});
await check('33/50 plus an individual 39/50 yields 33 in the app and under the sheet filter',()=>{
 const results=api('GET','/api/my-results',cadet.token).results;
 const tests=api('GET','/api/tests',cadet.token).tests;
 const app=buildRanking({results,tests,cadets:[cadet.user]},group.name);
 const summary=app.rows.find(r=>r.userId===String(cadet.user.id));
 assert.equal(summary.total,33);assert.equal(summary.completed,1);
 const filter='LEFT(TO_TEXT(keys),7)<>"retake:",';
 assert.equal(previous().replace(filter,''),oldFormula);
 assert.ok(previous().indexOf(filter)>0&&previous().indexOf(filter)<previous().indexOf('latest,SORTN'));
 const eligible=[row(original),row(retake)].filter(r=>String(r[key]).slice(0,7)!=='retake:');
 assert.equal(eligible.reduce((sum,r)=>sum+r[9],0),summary.total);
 assert.equal(results.length,2);
});
await check('Reinitializing reports and rebuilding from history keep the exclusion and formula',()=>{
 const after=JSON.stringify(sheet.rows);
 initialize();assert.equal(JSON.stringify(sheet.rows),after);
 context.repairPublicResults_();
 assert.equal(row(retake)[key],'retake:'+copy.id);assert.equal(previous(),newFormula);
 assert.equal(String(row(original)[key]),String(source.id));
});
finish();
