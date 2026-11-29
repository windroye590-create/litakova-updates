import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import {execFileSync} from 'node:child_process';
import {root,saveEvidence} from './support.mjs';
if(process.env.PILOT_LIVE==='1')throw Error('Migration rehearsals are local only.');
const sql=query=>execFileSync('docker',['exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],{input:query,encoding:'utf8',stdio:['pipe','pipe','pipe']}).trim();
const previous=execFileSync('git',['show','d7e878c:supabase-pilot/db/schema.sql'],{cwd:path.join(root,'..'),encoding:'utf8'});
sql('drop function if exists public.litakova_pilot_api(jsonb);drop schema if exists litakova_pilot cascade;');sql(previous);sql(fs.readFileSync(path.join(root,'.private/seed.sql'),'utf8'));
sql(`update litakova_pilot.settings set assessment_test_id='pilot-exam-50',assessment_group_id='pilot-group';
update litakova_pilot.tests set source=jsonb_set(source,'{title}','"Пробний іспит «Наявний»"') where id='pilot-exam-50';
insert into litakova_pilot.attempts(id,user_id,test_id,source,visible_test,mode,deadline)
select 'catalog-existing-attempt','pilot-cadet',id,source,litakova_pilot.test_for(t,'cadet',true),'exam',now()+interval '30 minutes' from litakova_pilot.tests t where id='pilot-exam-50';
select (litakova_pilot.finalize(a,120)).id from litakova_pilot.attempts a where id='catalog-existing-attempt';`);
const fingerprint=()=>sql(`select jsonb_build_object(
 'credentials',(select md5(string_agg((to_jsonb(u)-'full_name')::text,',' order by id)) from litakova_pilot.users u),
 'cadetNames',(select md5(string_agg(full_name,',' order by id)) from litakova_pilot.users where role='cadet'),
 'questions',(select md5(string_agg(id||':'||(source->'questions')::text,',' order by id)) from litakova_pilot.tests),
 'attempts',(select md5(string_agg(to_jsonb(a)::text,',' order by id)) from litakova_pilot.attempts a),
 'grades',(select md5(string_agg(jsonb_build_array(id,user_id,test_id,attempt_id,result,review,created_at)::text,',' order by id)) from litakova_pilot.results))`);
const before=fingerprint(),migration=fs.readFileSync(path.join(root,'supabase/migrations/20261129153556_exam_catalog_management.sql'),'utf8');
sql('begin;\n'+migration+'\ncommit;');assert.equal(fingerprint(),before);
assert.equal(sql("select source->>'title' from litakova_pilot.tests where id='pilot-exam-50'"),'Іспит «Наявний»');
assert.equal(sql('select count(*) from litakova_pilot.tests where managed'),'1');assert.equal(sql('select catalog_enabled from litakova_pilot.settings'),'t');
assert.equal(sql("select full_name from litakova_pilot.users where username='pilot-instructor'"),'Розробник');
sql('begin;\n'+migration+'\ncommit;');assert.equal(fingerprint(),before);
assert.equal(sql("select has_function_privilege('anon','public.litakova_pilot_api(jsonb)','execute') or has_function_privilege('authenticated','litakova_pilot.route(jsonb)','execute')"),'f');
assert.equal(sql("select jsonb_array_length(litakova_pilot.review_reply(r,'cadet')->'review') from litakova_pilot.results r where attempt_id='catalog-existing-attempt'"),'0');
sql("create or replace function litakova_pilot.route(request jsonb) returns jsonb language sql security invoker set search_path='' as $$ select '{}'::jsonb $$;");
assert.throws(()=>sql('begin;\n'+migration+'\ncommit;'),/Unexpected route version/);assert.equal(fingerprint(),before);
const checks=['The guarded upgrade preserves credentials, vault keys, question bodies, active snapshots and immutable grades','Only the real assessment becomes managed; its trial title and the legacy developer label are removed','Repeating the migration preserves data, private RPC grants and hidden cadet keys','An unknown deployed router stops the migration before changing data'];
saveEvidence('catalog-upgrade',{date:new Date().toISOString(),syntheticOnly:true,checks});checks.forEach(c=>console.log('PASS '+c));
