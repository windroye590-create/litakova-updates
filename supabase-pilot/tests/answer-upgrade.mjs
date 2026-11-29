import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
import {root,saveEvidence} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Upgrade rehearsals reset only the dedicated local Docker fixture.');
const sql=text=>execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:text,encoding:'utf8',stdio:['pipe','pipe','pipe']}).trim();
// A committed, known pre-policy version makes this replay independent of HEAD.
const previous=execFileSync('git',['show','089f812:supabase-pilot/db/schema.sql'],{cwd:path.join(root,'..'),encoding:'utf8'});
sql('drop function if exists public.litakova_pilot_api(jsonb);drop schema if exists litakova_pilot cascade;');
sql(previous);sql(fs.readFileSync(path.join(root,'.private/seed.sql'),'utf8'));
sql(`update litakova_pilot.settings set assessment_test_id='pilot-exam-50',assessment_group_id='pilot-group';
insert into litakova_pilot.attempts(id,user_id,test_id,source,visible_test,mode,deadline)
select 'upgrade-preserved-attempt','pilot-cadet',id,source,litakova_pilot.test_for(t,'cadet',true),'exam',now()+interval '30 minutes' from litakova_pilot.tests t where id='pilot-exam-50';
select (litakova_pilot.finalize(a,120)).id from litakova_pilot.attempts a where id='upgrade-preserved-attempt';`);
const fingerprint=()=>sql(`select jsonb_build_object('users',(select count(*) from litakova_pilot.users),'tests',(select count(*) from litakova_pilot.tests),'results',(select count(*) from litakova_pilot.results),'grade',(select encode(extensions.digest(result::text||review::text,'sha256'),'hex') from litakova_pilot.results where attempt_id='upgrade-preserved-attempt'))`);
const before=fingerprint(),upgrade=fs.readFileSync(path.join(root,'db/upgrade-answer-release.sql'),'utf8');
sql('begin;\n'+upgrade+'\ncommit;');assert.equal(fingerprint(),before);
assert.equal(sql("select answers_released from litakova_pilot.tests where id='pilot-exam-50'"),'f');
assert.equal(sql("select jsonb_array_length(litakova_pilot.review_reply(r,'cadet')->'review') from litakova_pilot.results r where attempt_id='upgrade-preserved-attempt'"),'0');
sql("update litakova_pilot.tests set answers_released=true,open=false where id='pilot-exam-50'");
sql('begin;\n'+upgrade+'\ncommit;');assert.equal(fingerprint(),before);
assert.equal(sql("select answers_released and not open from litakova_pilot.tests where id='pilot-exam-50'"),'t');
const checks=['The guarded upgrade preserves all accounts, exams and the immutable existing grade/review','The selected assessment starts with hidden cadet keys','Repeating the upgrade preserves an already published/closed exam'];
saveEvidence('answer-upgrade',{date:new Date().toISOString(),syntheticOnly:true,checks});checks.forEach(s=>console.log('PASS '+s));
