import fs from 'node:fs';
import path from 'node:path';
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {transport,C,root,uuid,saveEvidence} from './support.mjs';
import {assessmentReportModel} from '../build/client/web/assessment-excel.js';
if(process.env.PILOT_LIVE==='1')throw Error('These synthetic regression fixtures are local only.');
const net=transport(),f=JSON.parse(fs.readFileSync(path.join(root,'.private/single-test-fixture.json'))),source=JSON.parse(fs.readFileSync(path.join(root,'.private/single-test-fixture-source.json'))),checks=[];
const sign=u=>C.signIn(u.username,u.password,u.role==='cadet'?f.group.name:'',(p,b)=>net.api('POST',p,b,''));
const sql=query=>execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:query,encoding:'utf8'}).trim();
const quote=value=>"'"+String(value).replaceAll("'","''")+"'";
try{
 const teacher=await sign(f.teacher),student=await sign(f.users[8]);
 const rows=data=>assessmentReportModel(data).sheets[0].rows;
 const status=(data,userId)=>rows(data).find(r=>r[1]===data.cadets.find(u=>u.id===userId).fullName)[9].v;
 const before=await net.api('GET','/api/assessment/report',{},teacher.token);assert.equal(status(before,student.user.id),'Не розпочинав');
 const opened=await net.api('POST','/api/exam-session/start',{testId:f.testId,deviceId:'regression-'+uuid(),requestId:uuid()},student.token),v=opened.document.value;
 const answers=Object.fromEntries(source.questions.slice(0,10).map(q=>[q.id,q.answers.filter(a=>a.isCorrect).map(a=>a.id)]));
 await net.api('POST','/api/exam-session/save',{testId:f.testId,submissionId:v.submissionId,deviceId:v.ownerId,fence:v.fence,expectedRevision:opened.document.revision,requestId:uuid(),checkpoint:{answers,index:10,exitCount:0}},student.token);
 const active=await net.api('GET','/api/assessment/report',{},teacher.token);assert.equal(active.attemptStatusProtocol,1);assert.equal(status(active,student.user.id),'Проходить');
 assert.ok(!/"(?:answers|source|visible_test|isCorrect|correctAnswerIds|passwordHash)"/.test(JSON.stringify(active)));
 checks.push('A fresh report distinguishes an untouched cadet from an active attempt without exposing answers');
 sql(`update litakova_pilot.attempts set started_at=now()-interval '61 minutes',deadline=now()-interval '1 minute' where id=${quote(v.submissionId)};`);
 const expired=await net.api('GET','/api/assessment/report',{},teacher.token);assert.equal(status(expired,student.user.id),'Час вичерпано — очікує завершення');
 const pendingRow=rows(expired).find(r=>r[1]===expired.cadets.find(u=>u.id===student.user.id).fullName);assert.equal(pendingRow[5],'');
 checks.push('An expired attempt awaits finalization with blank grades instead of being labelled untaken');
 const done=await net.api('POST','/api/exam-session/finish',{testId:f.testId,submissionId:v.submissionId,deviceId:v.ownerId,fence:v.fence,requestId:uuid()},student.token);assert.equal(done.completion.result.earnedPoints,20);
 const complete=await net.api('GET','/api/assessment/report',{},teacher.token);assert.equal(status(complete,student.user.id),'Не складено');assert.ok(!complete.attempts.some(a=>a.userId===student.user.id));
 checks.push('Finalization replaces the pending status with the committed grade without publishing answer keys');
 for(const username of [undefined,null,{},[],0,'','   ','x'.repeat(81)]){
  const reply=await net.raw(C.payload('POST','/api/challenge','',username===undefined?{}:{username}));assert.equal(reply.code,'BAD_REQUEST');
 }
 for(const groupName of [null,{},[],0,'x'.repeat(81)])assert.equal((await net.raw(C.payload('POST','/api/challenge','',{username:'valid',groupName}))).code,'BAD_REQUEST');
 checks.push('Missing, null, mistyped and oversized login fields return BAD_REQUEST rather than a database error');
 for(const key of [undefined,null,{},[],0,'','x'.repeat(81)])for(const method of ['GET','POST']){
  const reply=await net.raw(C.payload(method,'/api/account-state/document',student.token,key===undefined?{}:{key}));assert.equal(reply.code,'BAD_REQUEST');
 }
 assert.equal((await net.raw(C.payload('GET','/api/account-state/document',student.token,{key:'test-draft'}))).code,'FORBIDDEN');
 checks.push('Missing document keys are rejected and a cadet still cannot open instructor drafts');
 for(const field of ['method','path']){const request=C.payload('GET','/api/groups','',{});delete request[field];assert.equal((await net.raw(request)).code,'BAD_REQUEST');}
 checks.push('Missing request method and path are rejected at the envelope boundary');
 saveEvidence('audit-api-fixes',{date:new Date().toISOString(),syntheticOnly:true,checks});checks.forEach(s=>console.log('PASS '+s));
}finally{net.close();}
