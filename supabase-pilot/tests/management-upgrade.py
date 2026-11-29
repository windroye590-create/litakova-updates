"""Verify the additive migration against real local Postgres, including rollback."""
import datetime,hashlib,json,pathlib,subprocess
ROOT=pathlib.Path(__file__).resolve().parents[1]
def sql(query,check=True):
    r=subprocess.run(['docker','exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],input=query,text=True,capture_output=True)
    if check and r.returncode:raise RuntimeError(r.stderr[-1600:])
    return r
snapshot="""select jsonb_build_object(
 'users',(select md5(jsonb_agg(jsonb_build_array(id,username,full_name,role,group_id,password_salt,password_hash,vault_key,active,created_at) order by id)::text) from litakova_pilot.users),
 'groups',(select md5(jsonb_agg(jsonb_build_array(id,name,revision) order by id)::text) from litakova_pilot.groups),
 'tests',(select md5(jsonb_agg(to_jsonb(t) order by id)::text) from litakova_pilot.tests t),
 'attempts',(select md5(jsonb_agg(to_jsonb(a)-'last_contact_at' order by id)::text) from litakova_pilot.attempts a),
 'results',(select md5(jsonb_agg(to_jsonb(r)-'answer_revision' order by id)::text) from litakova_pilot.results r),
 'documents',(select md5(jsonb_agg(to_jsonb(d) order by user_id,key)::text) from litakova_pilot.documents d));"""
migration=sorted((ROOT/'supabase/migrations').glob('*_instructor_management.sql'))[-1].read_text()
before=sql(snapshot).stdout.strip();checks=[]
for name in ['Additive migration preserves users, credentials, vault keys, tests, accepted results and drafts','Repeating the migration preserves all existing data']:
    sql('begin;\n'+migration+'\ncommit;');assert sql(snapshot).stdout.strip()==before;checks.append(name)
blocked=sql("begin;create or replace function litakova_pilot.route(request jsonb) returns jsonb language sql security invoker set search_path='' as $$select '{}'::jsonb$$;\n"+migration+'\ncommit;',False)
assert blocked.returncode and 'Unexpected deployed function' in blocked.stderr
assert sql(snapshot).stdout.strip()==before
checks.append('An unknown deployed function aborts the transaction without changing records')
assert sql("select has_function_privilege('anon','public.litakova_pilot_api(jsonb)','execute') or has_function_privilege('authenticated','litakova_pilot.manage_people(jsonb,litakova_pilot.users)','execute') or has_table_privilege('service_role','litakova_pilot.answer_amendments','update') or has_table_privilege('service_role','litakova_pilot.admin_audit','delete');").stdout.strip()=='f'
checks.append('Private RPC permissions and append-only amendment/audit tables are preserved')
assert sql("select bool_and(relrowsecurity) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='litakova_pilot' and c.relname in ('admin_audit','admin_receipts','answer_amendments','cadet_notes');").stdout.strip()=='t'
checks.append('RLS is enabled on every new table')
report={'date':datetime.datetime.now(datetime.timezone.utc).isoformat(),'syntheticOnly':True,'passed':len(checks),'checks':checks,'migrationSHA256':hashlib.sha256(migration.encode()).hexdigest()}
(ROOT/'evidence/management-upgrade.json').write_text(json.dumps(report,indent=2)+'\n')
for check in checks:print('PASS '+check)
