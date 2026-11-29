import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const {assessmentReportModel}=await import('../build/client/web/assessment-excel.js');
const {xlsxBytes}=await import('../build/client/web/excel-report.js');
const checks=[];
const cadets=Array.from({length:4},(_,i)=>({id:'u'+i,fullName:i===2?'=1+1':i<2?'Однакове ПІБ':'Без спроби',role:'cadet',groupName:'Пробна група'}));
const test={id:'selected',title:'Пробний іспит — 50 питань',questionCount:50,durationMinutes:60,maxPoints:100,passingPercent:75};
const results=[37,38,0].map((correct,i)=>({id:'r'+i,userId:'u'+i,testId:test.id,total:50,correct,score:correct*2,earnedPoints:correct*2,maxPoints:100,passed:correct>=38,durationSeconds:1205,completedAt:'2026-11-29T10:15:30Z',gradingStatus:'graded'}));
const data={reportProtocol:1,attemptStatusProtocol:1,attempts:[],userId:'teacher',test,cadets,results,generatedAt:'2026-11-29T11:00:00Z'};
const before=JSON.stringify(data),model=assessmentReportModel(data,{timezoneOffsetMinutes:-180});
assert.deepEqual(model.sheets.map(s=>s.name),['Відомість','Підсумки','Параметри']);
assert.equal(model.sheets[0].rows.length,4);const rows=model.sheets[0].rows;
assert.deepEqual(rows.filter(r=>r[1]==='Однакове ПІБ').map(r=>r[5]).sort((a,b)=>a-b),[74,76]);
const zero=rows.find(r=>r[1]==='=1+1');assert.equal(zero[6].v,0);assert.equal(zero[9].v,'Не складено');
const missing=rows.find(r=>r[1]==='Без спроби');assert.equal(missing[6],'');assert.equal(missing[9].v,'Не розпочинав');
checks.push('Stable user IDs distinguish namesakes; zero and missing results are different');
const summary=model.sheets[1].rows.at(-1);assert.deepEqual(summary.slice(1,6),[4,3,1,2,1]);assert.equal(summary[6].v,.5);assert.equal(summary[7].v,1/3);
checks.push('Weighted grade boundaries, cohort counts and completed-only averages are exact');
for(const [status,label] of [['active','Проходить'],['expired','Час вичерпано — очікує завершення']]){
 const m=assessmentReportModel({...data,attempts:[{userId:'u3',testId:test.id,status}]});assert.equal(m.sheets[0].rows.find(r=>r[1]==='Без спроби')[9].v,label);
 assert.equal(m.sheets[0].rows.find(r=>r[1]==='Без спроби')[5],'');
}
const legacy={...data};delete legacy.attemptStatusProtocol;delete legacy.attempts;
assert.equal(assessmentReportModel(legacy).sheets[0].rows.find(r=>r[1]==='Без спроби')[9].v,'Немає результату');
checks.push('Active, expired and untouched attempts remain distinct; an older server does not invent an untaken status');
assert.equal(JSON.stringify(data),before);
assert.throws(()=>assessmentReportModel({...data,results:[...results,results[0]]}));
assert.throws(()=>assessmentReportModel({...data,results:[{...results[0],testId:'other'}]}));
for(const attempts of [[{userId:'unknown',testId:test.id,status:'active'}],[{userId:'u3',testId:'other',status:'active'}],[{userId:'u3',testId:test.id,status:'invalid'}],[{userId:'u0',testId:test.id,status:'active'}]])assert.throws(()=>assessmentReportModel({...data,attempts}));
assert.throws(()=>assessmentReportModel({...data,attempts:null}));
checks.push('The model rejects duplicate or foreign results without mutating its input');
const output=path.join(root,'.private/assessment-export-check.xlsx');fs.writeFileSync(output,xlsxBytes(model));
const python=`import sys,openpyxl,datetime,zipfile
w=openpyxl.load_workbook(sys.argv[1],data_only=False)
assert w.sheetnames==['Відомість','Підсумки','Параметри']
assert w['Відомість'].page_setup.fitToHeight==1
rows=list(w['Відомість'].iter_rows(min_row=4,values_only=True))
assert len(rows)==4
zero=next(r for r in rows if r[1]=='=1+1')
assert zero[5]==0 and zero[6]==0 and zero[9]=='Не складено'
for row in w['Відомість'].iter_rows(min_row=4):
 assert row[8].value in [None,''] or row[8].value==datetime.datetime(2026,11,29,13,15,30)
 for c in row:assert c.data_type!='f'
assert all(c.data_type!='f' for sh in w for row in sh for c in row)
assert len(w._external_links)==0
with zipfile.ZipFile(sys.argv[1]) as z:assert not any('vbaProject' in n for n in z.namelist())
`;
execFileSync('python3',['-c',python,output],{stdio:'pipe'});
checks.push('Openpyxl reads the generated workbook, typed percentages/dates and literal formula-like names; no macros or external links');
fs.writeFileSync(path.join(root,'evidence/assessment-excel.json'),JSON.stringify({date:new Date().toISOString(),syntheticOnly:true,checks},null,2)+'\n');
checks.forEach(s=>console.log('PASS '+s));
