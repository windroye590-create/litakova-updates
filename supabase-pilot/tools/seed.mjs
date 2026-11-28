import fs from 'node:fs';
import path from 'node:path';
import {randomBytes,pbkdf2Sync} from 'node:crypto';
import {fileURLToPath} from 'node:url';
const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
const directory=path.join(root,'.private');fs.mkdirSync(directory,{recursive:true,mode:0o700});
const file=path.join(directory,'credentials.json');
let credentials;
if(fs.existsSync(file)) credentials=JSON.parse(fs.readFileSync(file,'utf8'));
else {
 const password='Pilot-'+randomBytes(12).toString('base64url');
 credentials={group:{id:'pilot-group',name:'Пілот — умовна група'},users:Array.from({length:65},(_,i)=>({
  id:i===0?'pilot-instructor':i===1?'pilot-cadet':'pilot-cadet-'+i,
  username:i===0?'pilot-instructor':i===1?'pilot-cadet':'pilot-cadet-'+i,
  fullName:i===0?'Розробник · Пілот':'Умовний курсант '+i,
  role:i===0?'instructor':'cadet',password,
  passwordSalt:randomBytes(16).toString('base64'),
 }))};
 fs.writeFileSync(file,JSON.stringify(credentials,null,2),{mode:0o600});
}
const quote=v=>"'"+String(v).replaceAll("'","''")+"'";
const json=v=>quote(JSON.stringify(v))+'::jsonb';
const sql=[`insert into litakova_pilot.groups(id,name) values(${quote(credentials.group.id)},${quote(credentials.group.name)});`];
for(const u of credentials.users){
 const hash=pbkdf2Sync(u.password,Buffer.from(u.passwordSalt,'base64'),120000,32,'sha256').toString('base64');
 sql.push(`insert into litakova_pilot.users(id,username,full_name,role,group_id,password_salt,password_hash) values(${[u.id,u.username,u.fullName,u.role].map(quote).join(',')},${u.role==='cadet'?quote(credentials.group.id):'null'},${quote(u.passwordSalt)},${quote(hash)});`);
}
for(const [id,title,mode,count] of [
 ['pilot-training-50','Пілот: тренування — 50 питань','training',50],
 ['pilot-exam-50','Пілот: іспит — 50 питань','exam',50],
 ['pilot-training-200','Пілот: тренування — 200 питань','training',200],
 ['pilot-exam-200','Пілот: іспит — 200 питань','exam',200],
 ['pilot-resume','Пілот: перенесення між ПК','exam',50],
 ['pilot-deadline','Пілот: серверний таймер','exam',50],
 ['pilot-closed','Пілот: закритий тест','training',50],
]){
 const source={id,title,description:'[[LK-RANDOM:N]]\nУмовні дані. Перевірка роботи Supabase; не навчальна атестація.',
  mode,durationMinutes:mode==='exam'?30:0,passingPercent:70,published:true,questionCount:count,
  questions:Array.from({length:count},(_,i)=>({id:'q-'+(i+1),type:'choice',maxPoints:1,text:`Умовне питання ${i+1}. Скільки буде ${i+1} + 1?`,explanation:'Умовний приклад для перевірки збереження та оцінювання.',
   answers:Array.from({length:4},(_,j)=>({id:'a-'+(i+1)+'-'+(j+1),text:String(i+2+j),isCorrect:j===0}))}))};
 sql.push(`insert into litakova_pilot.tests(id,source,open) values(${quote(id)},${json(source)},${id!=='pilot-closed'});`);
}
fs.writeFileSync(path.join(directory,'seed.sql'),sql.join('\n'),{mode:0o600});
console.log('Generated synthetic group, 65 accounts, seven test cases. Credentials remain in .private/.');
