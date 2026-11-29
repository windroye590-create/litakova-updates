#!/usr/bin/env python3
"""A local real PostgreSQL adapter; it does not emulate SQL or Google Sheets."""
import json,pathlib,subprocess,sys
ROOT=pathlib.Path(__file__).resolve().parents[1]
def sql(query):
    result=subprocess.run(['docker','exec','-i','litakova-pilot-postgres','psql','-X','-At','-v','ON_ERROR_STOP=1','-U','postgres'],input=query,text=True,capture_output=True)
    if result.returncode: raise RuntimeError(result.stderr)
    return result.stdout.strip()
if '--initialize' in sys.argv:
    sql("do $$ begin if not exists(select 1 from pg_roles where rolname='anon') then create role anon; create role authenticated; create role service_role bypassrls; end if; end $$;")
    # Only the Docker fixture is reset. This command never accepts a remote URL.
    sql('drop function if exists public.litakova_pilot_api(jsonb); drop schema if exists litakova_pilot cascade;')
    sql((ROOT/'db/schema.sql').read_text())
    if (ROOT/'db/catalog.sql').exists():sql((ROOT/'db/catalog.sql').read_text())
    if (ROOT/'db/management.sql').exists():sql((ROOT/'db/management.sql').read_text())
    sql((ROOT/'.private/seed.sql').read_text())
    print('Local PostgreSQL 17 pilot initialized; no remote data touched.')
else:
    for line in sys.stdin:
        try:
            request=json.loads(line)
            literal=json.dumps(request,ensure_ascii=False).replace("'","''")
            result=sql("set role service_role; select public.litakova_pilot_api('"+literal+"'::jsonb);")
            print(result.splitlines()[-1],flush=True)
        except Exception as error:
            print(json.dumps({'ok':False,'code':'LOCAL_SQL_ERROR','error':str(error)},ensure_ascii=False),flush=True)
