"""Execute this exact pilot PE on Windows, without production credentials."""
import hashlib,json,os,pathlib,re,subprocess,time,urllib.request
assert os.name=='nt'
ROOT=pathlib.Path(__file__).resolve().parents[1]
exe=pathlib.Path(os.environ['PILOT_EXE']).resolve()
local=pathlib.Path(os.environ['LOCALAPPDATA'])
mode=json.loads((ROOT/'project.json').read_text()).get('client',{'profileDirectory':'LitakovaSupabasePilot','port':18757,'version':'0.0.1'})
pilot=local/mode['profileDirectory'];production=local/'LitakovaKomisiiaPC'
production.mkdir(exist_ok=True);canary=production/'pilot-isolation-canary.txt'
canary.write_text('untouched-production-fixture',encoding='utf8')
before={p.name:p.read_bytes() for p in production.iterdir() if p.is_file()}
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
process=subprocess.Popen([str(exe)])
checks=[]
try:
    launch=pilot/'launch.txt';end=time.monotonic()+30
    while not launch.exists():
        if process.poll() is not None:raise RuntimeError('Pilot host exited before startup')
        if time.monotonic()>end:raise TimeoutError('No isolated pilot launch file')
        time.sleep(.1)
    url=launch.read_text(encoding='utf-16le').rstrip('\x00')
    match=re.fullmatch(r'http://127\.0\.0\.1:'+str(mode['port'])+r'/\?key=([a-f0-9]{64})',url)
    assert match,'Unexpected pilot origin'
    key=match.group(1);origin='http://127.0.0.1:'+str(mode['port'])
    def call(route,body=None):
        request=urllib.request.Request(origin+route,data=None if body is None else json.dumps(body).encode(),headers={'X-LK-Key':key,'Content-Type':'application/json'},method='GET' if body is None else 'POST')
        with opener.open(request,timeout=60) as reply:return json.load(reply)
    clock=call('/clock');assert clock['storageProtocol']==2
    checks.append('Actual Windows x64 EXE starts on isolated port'+str(mode['port'])+' with native storage protocol2')
    window='01234567-89ab-4cde-8123-456789abcdef';assert call('/window/open',{'windowId':window})['ok']
    update=call('/updates/check',{});assert update['currentVersion']==mode['version']
    if mode.get('autoUpdates'):
        assert update['state'] in (1,2,4)
        assert 'вимкнено' not in update['message'].lower()
        checks.append('Native updater is enabled and reports the isolated Supabase version')
    else:
        assert update['state']==2 and 'вимкнено' in update['message'].lower()
        checks.append('Historical pilot updater is disabled')
    reply=call('/rpc',{'action':'api','method':'GET','path':'/api/groups','body':{}})
    assert reply['ok'] and reply['pilot'] and reply['groups'] and all(group.get('id') for group in reply['groups'])
    checks.append('Native WinHTTP HTTPS relay reaches the deployed Supabase Edge Function')
    denied=call('/rpc',{'action':'api','method':'GET','path':'/api/workspace','body':{}})
    assert denied['code']=='SESSION_EXPIRED';checks.append('Native relay preserves server authentication failures')
    assert {p.name:p.read_bytes() for p in production.iterdir() if p.is_file()}==before
    checks.append('Production directory canary and all existing files remain unchanged')
    report={'date':time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime()),'sha256':hashlib.sha256(exe.read_bytes()).hexdigest(),'checks':checks}
    destination=ROOT/'evidence/windows-native.json';destination.parent.mkdir(exist_ok=True);destination.write_text(json.dumps(report,indent=2)+'\n')
    for check in checks:print('PASS '+check)
finally:
    subprocess.run(['taskkill','/PID',str(process.pid),'/T','/F'],capture_output=True)
