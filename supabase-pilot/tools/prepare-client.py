#!/usr/bin/env python3
"""Make a separate pilot client. This script never rewrites source/ or updates.txt."""
import json,pathlib,re,shutil,sys
ROOT=pathlib.Path(__file__).resolve().parents[1]
SOURCE=ROOT.parent/'source'
DEST=ROOT/'build/client'
config_file=ROOT/'.private/project.json'
if not config_file.exists():config_file=ROOT/'project.json'
if not config_file.exists() and '--local-fixture' not in sys.argv:
    raise SystemExit('No live pilot project configured. Use --local-fixture only for local integration/packaging checks.')
config=json.loads(config_file.read_text()) if config_file.exists() else {'endpoint':'https://local-pilot.supabase.co/functions/v1/pilot-api'}
endpoint=config['endpoint']
assert re.fullmatch(r'https://[a-z-]+\.supabase\.co/functions/v1/pilot-api',endpoint)
host=endpoint.split('/')[2]
if DEST.exists():shutil.rmtree(DEST)
shutil.copytree(SOURCE,DEST,ignore=shutil.ignore_patterns('build','node_modules','verification','__pycache__','.git'))
def change(file,old,new):
    location=DEST/file;text=location.read_text();assert old in text,(str(file),old[:70]);location.write_text(text.replace(old,new))
package=json.loads((DEST/'package.json').read_text());package.update(version='0.0.1',versionCode=1,executableName='Litakova-Supabase-Pilot.exe')
(DEST/'package.json').write_text(json.dumps(package,indent=2)+'\n')
change('build_windows.py',"assert EXE_NAME=='Litakova-Komisiia-PC.exe'","assert EXE_NAME=='Litakova-Supabase-Pilot.exe'")
change('web/core.js',"APP_VERSION='1.2.48'","APP_VERSION='0.0.1'")
core=DEST/'web/core.js';core.write_text(re.sub(r"export const CLOUD_URL='[^']+';",f"export const CLOUD_URL='{endpoint}';",core.read_text()))
change('native/update_protocol.h','#define PC_VERSION_CODE 172u','#define PC_VERSION_CODE 1u')
change('native/update_protocol.h','#define PC_VERSION_NAME "1.2.48"','#define PC_VERSION_NAME "0.0.1"')
# A separate fixed port gives the browser separate local/session storage too.
change('native/main.c','18747','18757')
change('native/main.c','LitakovaKomisiiaPC','LitakovaSupabasePilot')
change('native/main.c','Літакова Комісія — ПК','Літакова — Supabase пілот')
change('native/main.c','L"script.google.com"',f'L"{host}"')
main=DEST/'native/main.c';main.write_text(re.sub(r'L"/macros/s/[^"\n]+/exec"','L"/functions/v1/pilot-api"',main.read_text()))
# save_blob was used only by the removed updater's restart hand-off. Private
# profile/object persistence continues to use storage_files.h with flushing.
main.write_text(re.sub(r'static BOOL save_blob\(.*?\n}\n(?=static void load_blob)', '',main.read_text(),flags=re.S))
change('native/main.c','#include "updater.h"','#include "pilot_no_updates.h"')
change('native/main.c','DeleteFileW(update_failed);','')
change('native/main.c','Google обмежив доступ до сервера. Перевірте чинне розгортання.','Сервер пілота відхилив доступ. Перевірте підключення.')
(DEST/'native/pilot_no_updates.h').write_text('''/* Pilot cannot download, install or replace a production executable. */
#include "icon_cache.h"
static volatile LONG update_busy,update_closing,update_applying,update_restart_requested;
static QWORD update_checked_at;
static void update_init(void){}
static int update_helper(int argc,WCHAR**argv){(void)argc;(void)argv;return 0;}
static int update_resume(int argc,WCHAR**argv){(void)argc;(void)argv;return 0;}
static int update_apply_on_start(void){return 0;}
static void update_start(void){update_checked_at=GetTickCount64();}
static void update_status(SOCKET s){json(s,"{\\"ok\\":true,\\"state\\":2,\\"currentCode\\":1,\\"currentVersion\\":\\"0.0.1\\",\\"message\\":\\"Окремий пілот Supabase. Автооновлення вимкнено.\\"}");}
static void update_apply_now(SOCKET s){update_status(s);}
''')
change('web/index.html','<title>Літакова Комісія | ПК</title>','<title>Літакова | Supabase пілот</title>')
change('web/index.html','<body>','<body><aside id="pilot-note" role="note">ПІЛОТ SUPABASE · Умовні дані · Початок, проходження та завершення тестів</aside>')
with (DEST/'web/style.css').open('a') as out:out.write('\n#pilot-note{position:sticky;top:0;z-index:100;background:#fff3c4;color:#402d00;padding:9px 20px;text-align:center;font:600 13px system-ui}.auth-switch{display:none}\n')
change('web/app.js',"const leaseKey='lk-pc-window'","const leaseKey='lk-supabase-pilot-window'")
# Startup recovery must never offer the stable production EXE as the pilot.
boot=DEST/'web/boot.js';boot.write_text(re.sub(r"download\.href = '[^']+';","download.href = '#';",boot.read_text()))
# The copied release server is excluded from the runnable artifact and cannot
# be mistaken for a migration or deployed by this pilot tooling.
(DEST/'Code.gs').unlink(missing_ok=True)
print('Prepared isolated client: port18757, profile LitakovaSupabasePilot, stable updater absent.')
