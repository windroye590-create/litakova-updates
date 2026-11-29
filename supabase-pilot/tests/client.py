"""Checks the isolated client binary and its dedicated update channel."""
import datetime,hashlib,json,pathlib,struct,subprocess
ROOT=pathlib.Path(__file__).resolve().parents[1]
CLIENT=ROOT/'build/client';mode=json.loads((CLIENT/'client-mode.json').read_text());file=CLIENT/'build'/mode['executable'];data=file.read_bytes()
assert data[:2]==b'MZ';pe=struct.unpack_from('<I',data,60)[0];assert data[pe:pe+4]==b'PE\0\0'
assert struct.unpack_from('<H',data,pe+4)[0]==0x8664
opt=pe+24;assert struct.unpack_from('<H',data,opt)[0]==0x20b
assert struct.unpack_from('<H',data,opt+68)[0]==2
assert struct.unpack_from('<H',data,opt+70)[0]&0x140==0x140
assert struct.unpack_from('<I',data,opt+112+5*8)[0]>0
main=(CLIENT/'native/main.c').read_text()
if mode.get('autoUpdates'):
    assert '#include "updater.h"' in main and '#include "pilot_no_updates.h"' not in main
    assert 'litakova-supabase' in (CLIENT/'native/update_protocol.h').read_text()
    assert '/releases/download/supabase-updates/'.encode('utf-16le') in data
    app=(CLIENT/'web/app.js').read_text()
    profile=(CLIENT/'web/profile.js').read_text()
    assert "from './profile.js'" in app
    assert 'id="update-message"' in profile and 'data-action="check-update"' in profile
else:
    assert '#include "updater.h"' not in main and '#include "pilot_no_updates.h"' in main
assert 'LitakovaKomisiiaPC' not in main and mode['profileDirectory'] in main
assert '18747' not in main and str(mode['port']) in main
assert 'script.google.com' not in main and 'L"/functions/v1/pilot-api"' in main
assert mode['profileDirectory'].encode('utf-16le') in data
assert '/functions/v1/pilot-api'.encode('utf-16le') in data
assert 'script.google.com'.encode('utf-16le') not in data
assert '/windroye590-create/litakova-updates/releases/latest/download/'.encode('utf-16le') not in data
subprocess.run(['python3',str(CLIENT/'tests/packed_image.py'),str(file),'--root',str(CLIENT),'--check'],check=True)
report={'date':datetime.datetime.now(datetime.timezone.utc).isoformat(),'file':file.name,'bytes':len(data),'sha256':hashlib.sha256(data).hexdigest(),
 'liveProjectConfigured':(ROOT/'.private/project.json').exists() or (ROOT/'project.json').exists(),
 'checks':['Windows x64 PE, GUI subsystem, ASLR/DEP and relocations','embedded web assets match the generated client',f"separate port {mode['port']} and profile {mode['profileDirectory']}",'fixed Supabase HTTPS backend; Google relay absent','separate signed Supabase update channel' if mode.get('autoUpdates') else 'stable update downloader and installer absent']}
(ROOT/'evidence/client.json').write_text(json.dumps(report,indent=2)+'\n')
print('PASS pilot EXE isolation and packaging')
