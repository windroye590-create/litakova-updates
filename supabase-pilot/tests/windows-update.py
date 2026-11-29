"""Verify real Windows CryptoAPI rejection and automatic EXE replacement."""
import hashlib,json,os,pathlib,re,shutil,subprocess,time,urllib.request
assert os.name=='nt'
ROOT=pathlib.Path(__file__).resolve().parents[1]
fixture=pathlib.Path(os.environ['UPDATE_FIXTURE_EXE']).resolve()
bundle=pathlib.Path(os.environ['UPDATE_BUNDLE']).resolve()
mode=json.loads((ROOT/'project.json').read_text())['client']
wire=(bundle/'updates.txt').read_bytes()
fields=dict(line.split('=',1) for line in wire.split(b'\n',2)[2].decode().splitlines())
new=(bundle/fields['windows.file']).read_bytes()
expected=hashlib.sha256(new).hexdigest();assert expected==fields['windows.sha256']
temp=pathlib.Path(os.environ['RUNNER_TEMP'])/'litakova-automatic-update';temp.mkdir(exist_ok=True)
profile=temp/mode['profileDirectory'];profile.mkdir(exist_ok=True)
updates=profile/'updates';updates.mkdir(exist_ok=True)
production=temp/'LitakovaKomisiiaPC';production.mkdir(exist_ok=True)
(production/'unchanged.bin').write_bytes(b'Unchanged stable commission')
canary=profile/'preserved-private-data.bin';canary.write_bytes(os.urandom(1024));before=canary.read_bytes()
target=temp/'Supabase-Update-Verification.exe'
shutil.copyfile(fixture,target)
env={**os.environ,'LOCALAPPDATA':str(temp)}
opener=urllib.request.build_opener(urllib.request.ProxyHandler({}))
checks=[]
def call(url,route,body=None):
    key=url.split('?key=')[1]
    request=urllib.request.Request(url.split('/?')[0]+route,data=None if body is None else json.dumps(body).encode(),headers={'X-LK-Key':key,'Content-Type':'application/json'})
    with opener.open(request,timeout=10) as reply:return json.load(reply)
def launch():
    launchfile=profile/'launch.txt';launchfile.unlink(missing_ok=True)
    process=subprocess.Popen([str(target)],env=env)
    deadline=time.monotonic()+75
    while time.monotonic()<deadline:
        if launchfile.exists():
            url=launchfile.read_text(encoding='utf-16le').rstrip('\x00')
            if re.fullmatch(r'http://127\.0\.0\.1:'+str(mode['port'])+r'/\?key=[a-f0-9]{64}',url):
                try:return process,url,call(url,'/updates/status')
                except (OSError,ValueError):pass
        time.sleep(.1)
    raise TimeoutError('Updated Windows host did not start')
def stop():
    subprocess.run(['taskkill','/IM',target.name,'/T','/F'],capture_output=True)
    time.sleep(1)
try:
    if os.environ.get('UPDATE_FROM_CHANNEL')=='1':
        process,url,status=launch();assert status['currentCode']==6
        deadline=time.monotonic()+200;retries=0
        while status['state']!=3 and time.monotonic()<deadline:
            if status['state']==4 and retries<2:
                call(url,'/updates/check',{});retries+=1
            time.sleep(1);status=call(url,'/updates/status')
        assert status['state']==3 and status['code']==mode['versionCode'],'Public GitHub channel did not provide the expected signed update'
        assert hashlib.sha256((updates/'update.exe').read_bytes()).hexdigest()==expected
        checks.append('Actual Windows WinHTTP downloads and verifies the new EXE from the public Supabase GitHub channel')
        stop()
    else:
        (updates/'release.txt').write_bytes(wire)
        (updates/'update.exe').write_bytes(new[:-1]+bytes([new[-1]^1]))
        process,url,status=launch()
        assert status['currentCode']==6 and target.read_bytes()==fixture.read_bytes()
        checks.append('Real Windows SHA-256 rejects a corrupted staged EXE and retains version6')
        stop()
        (updates/'release.txt').write_bytes(wire);(updates/'update.exe').write_bytes(new)
    process,url,status=launch()
    assert status['currentCode']==mode['versionCode'] and status['currentVersion']==mode['version']
    assert hashlib.sha256(target.read_bytes()).hexdigest()==expected
    checks.append('Signed staged release is installed automatically on next startup by actual Windows helper')
    assert target.with_name(target.name+'.previous').read_bytes()==fixture.read_bytes()
    checks.append('Previous executable remains available as a verified rollback copy')
    assert canary.read_bytes()==before and (production/'unchanged.bin').read_bytes()==b'Unchanged stable commission'
    checks.append('Existing profile data and stable commission files remain unchanged')
    report={'date':time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime()),'version':mode['version'],'sha256':expected,'checks':checks}
    report['publicGitHubDownloadVerified']=os.environ.get('UPDATE_FROM_CHANNEL')=='1'
    filename='windows-update-network.json' if report['publicGitHubDownloadVerified'] else 'windows-update.json'
    (ROOT/'evidence'/filename).write_text(json.dumps(report,indent=2)+'\n')
    for check in checks:print('PASS '+check)
finally:stop()
