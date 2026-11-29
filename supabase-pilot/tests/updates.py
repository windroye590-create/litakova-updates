"""Exercise real RSA signatures, the generated C parser and channel publication."""
import base64,ctypes,hashlib,importlib.util,json,os,pathlib,subprocess,tempfile
from unittest.mock import patch
from cryptography.hazmat.primitives import hashes,serialization
from cryptography.hazmat.primitives.asymmetric import padding,rsa

ROOT=pathlib.Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('update_release',ROOT/'tools/update-release.py')
release=importlib.util.module_from_spec(spec);spec.loader.exec_module(release)
checks=[]
def check(name,condition):
    assert condition,name
    checks.append(name);print('PASS '+name)
def fails(fn):
    try:fn()
    except Exception:return True
    return False
key=rsa.generate_private_key(public_exponent=65537,key_size=3072)
pem=key.public_key().public_bytes(serialization.Encoding.PEM,serialization.PublicFormat.SubjectPublicKeyInfo)
raw=b'MZ'+b'Verified update fixture'*100
meta=release.metadata(7,'0.0.7','Litakova-Komisiia-Supabase-0.0.7.exe',len(raw),hashlib.sha256(raw).hexdigest())
wire=release.make_catalog(key,meta)
with tempfile.TemporaryDirectory(prefix='lk-supabase-updates-') as temporary:
    temp=pathlib.Path(temporary);public=temp/'public.pem';public.write_bytes(pem)
    release.PUBLIC_KEY=public
    harness=r'''
#include <stdint.h>
#include <string.h>
#include <openssl/pem.h>
#include <openssl/evp.h>
typedef unsigned char BYTE;typedef unsigned int DWORD,UINT;typedef unsigned long long SIZE_T;
static SIZE_T slen(const char*s){return strlen(s);}
static int same(const char*a,const char*b){return strcmp(a,b)==0;}
static char*append(char*p,const char*s){while(*s)*p++=*s++;*p=0;return p;}
#include "update_protocol.h"
static int update_verify_signature(const BYTE*d,DWORD n,const BYTE*s,DWORD sn){
 BIO*b=BIO_new_mem_buf(TEST_PEM,-1);EVP_PKEY*k=PEM_read_bio_PUBKEY(b,0,0,0);EVP_MD_CTX*c=EVP_MD_CTX_new();
 int ok=k&&c&&EVP_DigestVerifyInit(c,0,EVP_sha256(),0,k)==1&&EVP_DigestVerifyUpdate(c,d,n)==1&&EVP_DigestVerifyFinal(c,s,sn)==1;
 EVP_MD_CTX_free(c);EVP_PKEY_free(k);BIO_free(b);return ok;
}
int check_manifest(const BYTE*d,DWORD n){UPDATE_RELEASE r;return update_parse(d,n,&r);}
'''.replace('TEST_PEM',json.dumps(pem.decode()))
    source=temp/'test.c';source.write_text(harness);lib=temp/'test.so'
    subprocess.run(['gcc','-shared','-fPIC','-Wall','-Wextra','-Werror','-O2','-I'+str(ROOT/'build/client/native'),str(source),'-o',str(lib),'-lcrypto'],check=True)
    native=ctypes.CDLL(str(lib));native.check_manifest.argtypes=[ctypes.c_char_p,ctypes.c_uint]
    native.check_manifest.restype=ctypes.c_int
    valid=lambda data:bool(native.check_manifest(data,len(data)))
    check('Actual native C parser accepts a correctly signed Supabase catalog',valid(wire))
    check('Python verifier reads the same signed version',release.verify_catalog(wire)==meta)
    payload=wire.split(b'\n',2)[2]
    def signed(value):return b'LKUPDATE1\n'+base64.b64encode(key.sign(value,padding.PKCS1v15(),hashes.SHA256()))+b'\n'+value
    vectors={
        'Stable Google catalog signed by the same owner is rejected':payload.replace(b'channel=litakova-supabase\n',b''),
        'Another signed commission channel is rejected':payload.replace(b'litakova-supabase',b'fpv-supabase'),
        'Duplicate signed channel is rejected':payload.replace(b'channel=litakova-supabase\n',b'channel=litakova-supabase\nchannel=litakova-supabase\n'),
        'Unexpected signed URL field is rejected':payload+b'url=https://example.com/update.exe\n',
        'Oversized signed executable is rejected':payload.replace(('windows.size='+str(len(raw))).encode(),b'windows.size=67108865'),
        'Signed path traversal is rejected':payload.replace(meta['file'].encode(),b'../evil.exe'),
    }
    for name,value in vectors.items():check(name,not valid(signed(value)) and fails(lambda:release.verify_catalog(signed(value))))
    check('A modified payload fails signature verification',not valid(wire[:-2]+b'X\n') and fails(lambda:release.verify_catalog(wire[:-2]+b'X\n')))
    for length in (0,10,522,523,16385):check('Invalid catalog length '+str(length),not valid(b'A'*length))
    bundle=temp/'bundle';bundle.mkdir();(bundle/'updates.txt').write_bytes(wire);(bundle/meta['file']).write_bytes(raw)
    check('Bundle hash and executable bytes match the signature',release.verify_bundle(bundle)[0]==meta)
    (bundle/meta['file']).write_bytes(raw+b'corrupted')
    check('Corrupted bundle cannot be published',fails(lambda:release.verify_bundle(bundle)))
    (bundle/meta['file']).write_bytes(raw)

    class GitHub:
        def __init__(self):self.assets=[];self.bodies=[];self.channel=None;self.broken=False
        def latest(self):return {'id':17,'tag_name':'v1.2.48'}
        def find(self,tag):assert tag=='supabase-updates';return self.channel
        def request(self,method,path,data=None):
            self.bodies.append((method,path,data))
            assert path!='/releases/17'
            if method=='POST':self.channel={'id':18,'draft':True};return self.channel
            if method=='GET':return self.assets
            assert method=='PATCH' and data['make_latest']=='false'
            self.channel.update(data);return self.channel
        def upload(self,release_id,name,data):
            assert release_id==18
            asset={'id':len(self.assets)+1,'name':name,'raw':data};self.assets.append(asset);return asset
        def download(self,asset):return asset['raw']+b'bad' if self.broken and asset['name'].endswith('.exe') else asset['raw']
        def delete_asset(self,asset):self.assets.remove(asset)
    env={'GITHUB_REPOSITORY':release.REPOSITORY,'GITHUB_REF':'refs/heads/pilot/supabase','GITHUB_SHA':'a'*40}
    with patch.dict(os.environ,env):
        # Redirect only the generated publication receipt to this temporary tree.
        oldroot=release.ROOT;release.ROOT=temp;(temp/'evidence').mkdir()
        client=GitHub();release.publish(bundle,client)
        check('Publication verifies assets before exposing the separate channel',client.channel['draft'] is False and len(client.assets)==2)
        check('Stable latest is preserved and every publication explicitly disables latest',all(body['make_latest']=='false' for method,_,body in client.bodies if method in ('POST','PATCH')))
        release.publish(bundle,client);check('Identical publication is safely repeatable',len(client.assets)==2)
        lower={**meta,'code':6};(bundle/'updates.txt').write_bytes(release.make_catalog(key,lower))
        check('A lower version cannot replace the published channel',fails(lambda:release.publish(bundle,client)))
        changed={**meta,'sha256':hashlib.sha256(raw+b'changed').hexdigest(),'size':len(raw+b'changed')}
        (bundle/'updates.txt').write_bytes(release.make_catalog(key,changed));(bundle/meta['file']).write_bytes(raw+b'changed')
        check('Different executable requires a new version code',fails(lambda:release.publish(bundle,client)))
        (bundle/'updates.txt').write_bytes(wire);(bundle/meta['file']).write_bytes(raw)
        broken=GitHub();broken.broken=True
        check('Failed EXE readback never publishes a manifest',fails(lambda:release.publish(bundle,broken)) and all(a['name']!='updates.txt' for a in broken.assets) and broken.channel['draft'])
        with patch.dict(os.environ,{'GITHUB_REF':'refs/heads/main'}):check('Stable branch cannot publish this channel',fails(lambda:release.publish(bundle,client)))
        release.ROOT=oldroot
report={'passed':len(checks),'checks':checks,'cryptography':'real RSA-3072 SHA-256','parser':'generated native/update_protocol.h'}
(ROOT/'evidence/updates.json').write_text(json.dumps(report,indent=2)+'\n')
