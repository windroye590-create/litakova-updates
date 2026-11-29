import {readWorkbookRows} from './office-import.js';
import {xlsxBytes} from './excel-report.js';
const fold=v=>String(v??'').trim().toLocaleLowerCase('uk-UA').replace(/[’'ʼ.\s_-]+/g,'');
const clean=v=>String(v??'').trim();
const aliases={fullName:['піб','прізвищеімяпобатькові','fullname'],username:['логін','login','username'],password:['пароль','password'],groupName:['група','group','groupname']};

export function parseCadetRows(sheets,groups,defaultGroup=''){
 const populated=sheets.filter(s=>s.rows.some(r=>r.cells.some(c=>clean(c?.value))));
 if(populated.length!==1)throw Error('Залиште один заповнений аркуш зі списком курсантів.');
 const records=populated[0].rows.filter(r=>r.cells.some(c=>clean(c?.value)));
 const headerAt=records.slice(0,10).findIndex(row=>['fullName','username'].every(key=>row.cells.some(c=>aliases[key].includes(fold(c?.value)))));
 if(headerAt<0)throw Error('Потрібні заголовки «ПІБ» і «Логін». Завантажте шаблон.');
 const header=records[headerAt],rows=records.slice(headerAt+1);
 if(header.cells.some(cell=>cell?.formula))throw Error('Заголовки колонок мають бути текстом без формул.');
 const columns={};
 for(const [key,names] of Object.entries(aliases)){
  const positions=header.cells.flatMap((cell,index)=>names.includes(fold(cell?.value))?[index]:[]);
  if(positions.length>1)throw Error('У таблиці повторюється колонка «'+key+'».');
  columns[key]=positions[0]??-1;
 }
 if(columns.fullName<0||columns.username<0)throw Error('Потрібні заголовки «ПІБ» і «Логін». Завантажте шаблон.');
 if(!rows.length||rows.length>100)throw Error('За один імпорт можна додати від 1 до 100 курсантів.');
 const seen=new Set();
 return rows.map(row=>{
  const item={};
  for(const [key,col] of Object.entries(columns)){
   if(col>=0&&row.cells[col]?.formula)throw Error('Рядок '+row.number+': формули й помилки клітинок не підтримуються.');
   item[key]=col>=0?clean(row.cells[col]?.value):'';
  }
  if(!item.fullName||item.fullName.length>160||/[\u0000-\u001f\u007f]/.test(item.fullName))throw Error('Рядок '+row.number+': перевірте ПІБ.');
  if(item.username.length<3||item.username.length>80||/\s|[\u0000-\u001f\u007f]/.test(item.username))throw Error('Рядок '+row.number+': логін має містити 3–80 символів без пробілів.');
  const login=item.username.toLocaleLowerCase('uk-UA');if(seen.has(login))throw Error('Рядок '+row.number+': повторний логін «'+item.username+'».');seen.add(login);
  const group=groups.find(g=>!g.archived&&clean(g.name).toLocaleLowerCase('uk-UA')===clean(item.groupName||defaultGroup).toLocaleLowerCase('uk-UA'));
  if(!group)throw Error('Рядок '+row.number+': оберіть наявну активну групу.');item.groupName=group.name;
  if(item.password&&(item.password.length<6||item.password.length>128))throw Error('Рядок '+row.number+': пароль має містити 6–128 символів.');
  item.generatedPassword=!item.password;if(!item.password)item.password=randomPassword();
  return {...item,row:row.number};
 });
}
function randomPassword(){
 const alphabet='ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789';
 return [...crypto.getRandomValues(new Uint8Array(16))].map(n=>alphabet[n%alphabet.length]).join('');
}
export async function readCadets(file,groups,defaultGroup){
 if(!/\.xlsx$/i.test(file.name)||file.size>8*1024*1024)throw Error('Оберіть Excel .xlsx розміром до 8 МБ.');
 return parseCadetRows(await readWorkbookRows(file.name,await file.arrayBuffer()),groups,defaultGroup);
}
export function rosterWorkbook(rows=[],includePasswords=false){
 const fields=includePasswords?['fullName','username','password','groupName']:['fullName','username','groupName','password'];
 const labels={fullName:'ПІБ',username:'Логін',password:'Пароль',groupName:'Група'};
 const records=rows.length?rows:[{fullName:'Іваненко Іван Іванович',username:'ivanenko',password:'',groupName:''}];
 return xlsxBytes({title:includePasswords?'Дані для входу курсантів':'Імпорт курсантів',meta:includePasswords?'Збережіть цей файл: він містить паролі для входу.':'ПІБ і логін обов’язкові. Порожній пароль буде створено автоматично.',sheets:[{name:includePasswords?'Дані для входу':'Курсанти',columns:fields.map(k=>[labels[k],k==='fullName'?38:24]),rows:records.map(row=>fields.map(k=>({v:String(row[k]??''),s:0})))}]});
}
