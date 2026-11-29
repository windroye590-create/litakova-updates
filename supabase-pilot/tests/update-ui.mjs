// Reuse the signed-updater browser scenarios against the generated Supabase UI.
// The backend is the in-memory synthetic model; no live account is used.
import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath,pathToFileURL} from 'node:url';
import {execFileSync} from 'node:child_process';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const source=path.join(root,'../source'),client=path.join(root,'build/client');
const temporary=path.join(client,'tests/update-supabase-ui.tmp.mjs');
if(!fs.existsSync(path.join(client,'node_modules')))fs.symlinkSync(path.join(source,'node_modules'),path.join(client,'node_modules'),'dir');
let script=fs.readFileSync(path.join(source,'tests/updates-ui.mjs'),'utf8');
function change(old,value){if(!script.includes(old))throw Error('Updater browser fixture changed: '+old);script=script.replaceAll(old,value);}
change("new URL('../Code.gs',import.meta.url).pathname",JSON.stringify(path.join(source,'Code.gs')));
change("import('./fixtures/server_model.mjs')",'import('+JSON.stringify(pathToFileURL(path.join(source,'tests/fixtures/server_model.mjs')).href)+')');
change("localStorage.setItem('lk-pc-window'","localStorage.setItem('lk-single-test-window'");
change("name:'Про застосунок'","name:'Оновлення застосунку'");
change('.nav button[data-page=home]','.nav button[data-page=tests]');
change("name:'Кабінет інструктора'","name:'Тести'");
change('.settings-grid','.profile-updates');
fs.mkdirSync(path.join(client,'verification'),{recursive:true});
try{
 fs.writeFileSync(temporary,script);
 execFileSync(process.execPath,[temporary],{cwd:client,stdio:'inherit'});
 const report=JSON.parse(fs.readFileSync(path.join(client,'verification/updates-ui.json'),'utf8'));
 report.generatedSupabaseClient=true;
 report.backend='synthetic in-memory fixture; no live data';
 fs.writeFileSync(path.join(root,'evidence/updates-ui.json'),JSON.stringify(report,null,2)+'\n');
}finally{fs.rmSync(temporary,{force:true});}
