"""Fix JSONB acknowledgement semantics only in the generated Supabase client."""
from pathlib import Path
import shutil
ROOT=Path(__file__).resolve().parents[1]

def apply(client):
    web=client/'web';module=web/'account-sync.js';text=module.read_text()
    old='const encode=value=>JSON.stringify(value??null);'
    new='''// JSONB may reorder object fields. Compare canonical JSON content while
// retaining array order, JSON types, nulls and JSON.stringify semantics.
const encode=value=>JSON.stringify(value??null,(_,item)=>item&&typeof item==='object'&&!Array.isArray(item)?Object.fromEntries(Object.keys(item).sort().map(key=>[key,item[key]])):item);'''
    assert text.count(old)==1;text=text.replace(old,new)
    old="readyToken===s.token&&now()-lastAt<pollInterval))return;"
    assert text.count(old)==1
    text=text.replace(old,"readyToken===s.token&&now()-lastAt<pollInterval&&dirty(a).length===0))return;")
    anchor='   const unknownBase=!Object.prototype.hasOwnProperty.call(st.revisions,d.key);'
    assert text.count(anchor)==1
    text=text.replace(anchor,'''   // A committed own request can be acknowledged even if the user typed a
   // newer value while its response was lost. Other-PC changes still conflict.
   const request=st.requests[d.key];
   const ownAcknowledgement=!!request&&request.requestId===d.requestId&&request.expectedRevision+1===d.revision&&request.digest===await fingerprint(encode(d.value));
   if(!current(s))return;
'''+anchor)
    old='if(encode(local)!==encode(base)&&(unknownBase||encode(d.value)!==encode(base))&&encode(d.value)!==encode(local))'
    assert text.count(old)==1
    text=text.replace(old,'if(!ownAcknowledgement&&encode(local)!==encode(base)&&(unknownBase||encode(d.value)!==encode(base))&&encode(d.value)!==encode(local))')
    module.write_text(text)
    app=web/'app.js';text=app.read_text()
    text="import {renderProfilePage,profileSyncStatus} from './profile.js';\n"+text
    start=text.index('function more(){');end=text.index('\n',start)
    text=text[:start]+"function more(){return renderProfilePage({account:account(),user:user(),updateInfo,updater,sync:accountSync.status()});}"+text[end:]
    old='function updateStorageNotice(){';assert text.count(old)==1
    text=text.replace(old,old+"const profile=document.getElementById('profile-sync-state');if(profile)profile.innerHTML=profileSyncStatus(accountSync.status());")
    old="':compact?'':'<button class=\"small\" data-action=\"refresh\" '"
    assert text.count(old)==1
    text=text.replace(old,"':cloud.error?'<button class=\"small\" data-action=\"refresh\" '+(cloud.busy?'disabled':'')+'>Повторити синхронізацію</button>':compact?'':'<button class=\"small\" data-action=\"refresh\" '")
    app.write_text(text)
    shutil.copyfile(ROOT/'client/profile.js',web/'profile.js')
    with (web/'style.css').open('a') as stream:
        stream.write('''
.profile-layout{display:grid;grid-template-columns:minmax(0,1fr) minmax(0,1fr);max-width:1060px;gap:20px;align-items:start}
.profile-layout .panel{margin:0;min-width:0}.profile-identity{grid-row:span 2}.profile-identity h1{margin-bottom:22px}.profile-name{margin-bottom:22px}
.profile-details{display:grid;gap:16px;margin:0 0 22px}.profile-details div{display:grid;gap:4px}.profile-details dt{font-size:12px;color:var(--muted)}.profile-details dd{margin:0;overflow-wrap:anywhere}
.profile-layout .actions{margin-top:20px}.profile-card-heading{display:flex;align-items:center;justify-content:space-between;gap:16px}.profile-card-heading h2{margin:0}
.profile-updates,.profile-sync{display:grid;gap:14px}.profile-updates p,.profile-sync p{margin:0;line-height:1.6}.profile-updates button,.profile-sync button{justify-self:start;width:auto;max-width:100%}
.profile-updates small,.profile-sync small{display:block;color:var(--muted);font-size:12px;line-height:1.6}.profile-sync #profile-sync-state{display:grid;gap:14px}.profile-sync-error{color:var(--bad);overflow-wrap:anywhere}
@media(max-width:1100px){.profile-layout{grid-template-columns:minmax(0,1fr);max-width:760px}.profile-identity{grid-row:auto}}
''')
