#!/usr/bin/env python3
"""Make a separate pilot client. This script never rewrites source/ or updates.txt."""
import importlib.util,json,pathlib,re,shutil,sys
ROOT=pathlib.Path(__file__).resolve().parents[1]
SOURCE=ROOT.parent/'source'
DEST=ROOT/'build/client'
public=ROOT/'project.json';private=ROOT/'.private/project.json'
if not public.exists() and not private.exists() and '--local-fixture' not in sys.argv:
    raise SystemExit('No live pilot project configured. Use --local-fixture only for local integration/packaging checks.')
config=json.loads(public.read_text()) if public.exists() else {'endpoint':'https://local-pilot.supabase.co/functions/v1/pilot-api'}
if private.exists():config.update(json.loads(private.read_text()))
mode=config.get('client',{'mode':'pilot','version':'0.0.1','versionCode':1,'executable':'Litakova-Supabase-Pilot.exe','profileDirectory':'LitakovaSupabasePilot','port':18757})
if '--catalog-fixture' in sys.argv:mode={'mode':'pilot','version':'0.0.1','versionCode':1,'executable':'Litakova-Supabase-Pilot.exe','profileDirectory':'LitakovaSupabasePilot','port':18757}
if '--update-fixture' in sys.argv:
    mode={**mode,'version':'0.0.6','versionCode':6}
assert mode['mode'] in ('pilot','single-exam','catalog') and mode['port'] in (18757,18758)
updates=mode.get('autoUpdates',False)
assert not updates or mode['mode']=='catalog'
version,code,exe,profile=mode['version'],mode['versionCode'],mode['executable'],mode['profileDirectory']
assert re.fullmatch(r'0\.0\.\d+',version) and re.fullmatch(r'Litakova-[A-Za-z-]+\.exe',exe) and re.fullmatch(r'[A-Za-z]+',profile)
endpoint=config['endpoint']
assert re.fullmatch(r'https://[a-z-]+\.supabase\.co/functions/v1/pilot-api',endpoint)
host=endpoint.split('/')[2]
if DEST.exists():shutil.rmtree(DEST)
shutil.copytree(SOURCE,DEST,ignore=shutil.ignore_patterns('build','node_modules','verification','__pycache__','.git'))
(DEST/'verification').mkdir(exist_ok=True)
def change(file,old,new):
    location=DEST/file;text=location.read_text();assert old in text,(str(file),old[:70]);location.write_text(text.replace(old,new))
package=json.loads((DEST/'package.json').read_text());package.update(version=version,versionCode=code,executableName=exe)
(DEST/'package.json').write_text(json.dumps(package,indent=2)+'\n')
change('build_windows.py',"assert EXE_NAME=='Litakova-Komisiia-PC.exe'",f"assert EXE_NAME=='{exe}'")
change('web/core.js',"APP_VERSION='1.2.48'",f"APP_VERSION='{version}'")
core=DEST/'web/core.js';core.write_text(re.sub(r"export const CLOUD_URL='[^']+';",f"export const CLOUD_URL='{endpoint}';",core.read_text()))
change('native/update_protocol.h','#define PC_VERSION_CODE 172u',f'#define PC_VERSION_CODE {code}u')
change('native/update_protocol.h','#define PC_VERSION_NAME "1.2.48"',f'#define PC_VERSION_NAME "{version}"')
# A separate fixed port gives the browser separate local/session storage too.
change('native/main.c','18747',str(mode['port']))
change('native/main.c','LitakovaKomisiiaPC',profile)
change('native/main.c','Літакова Комісія — ПК','Літакова Комісія — ПК' if mode['mode']=='catalog' else 'Літакова — Іспит' if mode['mode']=='single-exam' else 'Літакова — Supabase пілот')
change('native/main.c','L"script.google.com"',f'L"{host}"')
main=DEST/'native/main.c';main.write_text(re.sub(r'L"/macros/s/[^"\n]+/exec"','L"/functions/v1/pilot-api"',main.read_text()))
if updates:
    # A signed channel field prevents accepting the stable Google release even
    # though both applications trust the owner's original release certificate.
    change('native/update_protocol.h','/releases/latest/download/','/releases/download/supabase-updates/')
    change('native/update_protocol.h','char schema[8];UPDATE_RELEASE android;','char schema[8],channel[32];')
    change('native/update_protocol.h','update_release_fields(&p,end,"android",&android,".apk")',
           'update_field(&p,end,"channel",channel,32)&&same(channel,"litakova-supabase")')
    change('native/updater.h','Натисніть «Перевірити оновлення», щоб установити його й перезапустити застосунок.',
           'Установимо під час наступного запуску. Для встановлення зараз натисніть «Перевірити оновлення».')
    change('web/updater.js','Оновлення перевіряються й завантажуються автоматично.',
           'Оновлення завантажуються автоматично й установлюються під час наступного запуску.')
    change('tests/update_native_model.c',
           'schema=1\\nandroid.code=66\\nandroid.name=3.1.15\\nandroid.file=Litakova-Komisiia-3.1.15.apk\\nandroid.size=6\\nandroid.sha256=%s\\n',
           'schema=1\\nchannel=litakova-supabase\\n')
    change('tests/update_native_model.c','",zeros,code,zeros);','",code,zeros);')
else:
    # The historical synthetic pilot fixture remains unable to install updates.
    main.write_text(re.sub(r'static BOOL save_blob\(.*?\n}\n(?=static void load_blob)', '',main.read_text(),flags=re.S))
    change('native/main.c','#include "updater.h"','#include "pilot_no_updates.h"')
    change('native/main.c','DeleteFileW(update_failed);','')
change('native/main.c','Google обмежив доступ до сервера. Перевірте чинне розгортання.','Сервер відхилив доступ. Перевірте підключення.')
status=json.dumps({'ok':True,'state':2,'currentCode':code,'currentVersion':version,'message':'Автооновлення вимкнено.'},ensure_ascii=False,separators=(',',':'))
if not updates:(DEST/'native/pilot_no_updates.h').write_text('''/* Pilot cannot download, install or replace a production executable. */
#include "icon_cache.h"
static volatile LONG update_busy,update_closing,update_applying,update_restart_requested;
static QWORD update_checked_at;
static void update_init(void){}
static int update_helper(int argc,WCHAR**argv){(void)argc;(void)argv;return 0;}
static int update_resume(int argc,WCHAR**argv){(void)argc;(void)argv;return 0;}
static int update_apply_on_start(void){return 0;}
static void update_start(void){update_checked_at=GetTickCount64();}
static void update_status(SOCKET s){json(s,STATUS_JSON);}
static void update_apply_now(SOCKET s){update_status(s);}
'''.replace('STATUS_JSON',json.dumps(status,ensure_ascii=False)))
change('web/index.html','<title>Літакова Комісія | ПК</title>','<title>Літакова Комісія | ПК</title>' if mode['mode']=='catalog' else '<title>Літакова | Іспит</title>')
banner='Пробне тестування · Один іспит' if mode['mode']=='single-exam' else 'ПІЛОТ SUPABASE · Умовні дані · Початок, проходження та завершення тестів'
if mode['mode']!='catalog':change('web/index.html','<body>','<body><aside id="pilot-note" role="note">'+banner+'</aside>')
with (DEST/'web/style.css').open('a') as out:out.write('\n#pilot-note{position:sticky;top:0;z-index:100;background:#fff3c4;color:#402d00;padding:9px 20px;text-align:center;font:600 13px system-ui}.auth-switch{display:none}\n')
change('web/app.js',"const leaseKey='lk-pc-window'","const leaseKey='lk-single-test-window'" if mode['mode'] in ('single-exam','catalog') else "const leaseKey='lk-supabase-pilot-window'")
if mode['mode'] in ('single-exam','catalog'):
    spec=importlib.util.spec_from_file_location('single_client',ROOT/'tools/single-client.py');module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);module.apply(DEST,catalog=mode['mode']=='catalog')
if updates:
    change('web/app.js','function more(){return singleProfile(account(),user());}',
           '''function more(){return singleProfile(account(),user())+`<section class="panel settings-grid"><h2>Оновлення застосунку</h2><p>Windows · версія ${e(C.APP_VERSION)}</p><p id="update-message" role="status" aria-live="polite">${e(updateInfo.message||'Оновлення завантажуються автоматично й установлюються під час наступного запуску.')}</p><button data-action="check-update" ${updater.requested||updater.applying?'disabled':''}>Перевірити оновлення</button></section>`;}''')
if mode['mode']=='catalog':change('web/core.js',"return {action:'api',method,path,token,body,","return {action:'api',catalogProtocol:1,method,path,token,body,")
if mode['mode']=='catalog':
    spec=importlib.util.spec_from_file_location('management_client',ROOT/'tools/management-client.py');module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);module.apply(DEST)
    change('web/core.js',"catalogProtocol:1,method,path,token,body,","catalogProtocol:1,managementProtocol:1,method,path,token,body,")
    spec=importlib.util.spec_from_file_location('sync_client',ROOT/'tools/sync-client.py');module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module);module.apply(DEST)
(DEST/'client-mode.json').write_text(json.dumps(mode,indent=2)+'\n')
# Startup recovery must never offer the stable production EXE as the pilot.
boot=DEST/'web/boot.js'
recovery='https://github.com/windroye590-create/litakova-updates/releases/download/supabase-updates/Litakova-Komisiia-Supabase-'+version+'.exe' if updates else '#'
boot.write_text(re.sub(r"download\.href = '[^']+';","download.href = '"+recovery+"';",boot.read_text()))
# The copied release server is excluded from the runnable artifact and cannot
# be mistaken for a migration or deployed by this pilot tooling.
(DEST/'Code.gs').unlink(missing_ok=True)
print(f"Prepared isolated {mode['mode']} client: port{mode['port']}, profile {profile}, Supabase updates {'enabled' if updates else 'disabled'}.")
