import {validateResult,pendingReview,choiceCount} from './core.js';
const cell=(v,s=0)=>({v:v??'',s});
const text=value=>String(value??'');
const serial=(value,offset)=>(Date.parse(value)-offset*60000)/86400000+25569;

// Use the existing, independently verified XLSX writer. Every string remains
// literal cell text, including names beginning with '=' or other operators.
export function assessmentReportModel(data,{timezoneOffsetMinutes:offset=0}={}){
 const t=data?.test,people=data?.cadets,results=data?.results;
 if(data?.reportProtocol!==1||!t?.id||!Array.isArray(people)||!Array.isArray(results)||!Number.isFinite(Date.parse(data.generatedAt))||!Number.isFinite(offset)||Math.abs(offset)>840)throw Error('Сервер повернув некоректні дані для Excel.');
 const members=new Map(),finished=new Map(),attempts=new Map(),hasAttemptStatuses=data.attemptStatusProtocol===1;
 if(data.attemptStatusProtocol!==undefined&&!hasAttemptStatuses||hasAttemptStatuses&&!Array.isArray(data.attempts))throw Error('Некоректні стани спроб у відомості.');
 for(const u of people){if(!u?.id||members.has(text(u.id))||u.role!=='cadet')throw Error('Некоректний список курсантів у відомості.');members.set(text(u.id),u);}
 for(const r of results){
  validateResult(r,r.userId,t.id);
  if(!members.has(text(r.userId))||finished.has(text(r.userId))||!['graded','pending_review'].includes(r.gradingStatus)||!Number.isFinite(r.earnedPoints)||!Number.isFinite(r.maxPoints)||!Number.isFinite(Date.parse(r.completedAt)))throw Error('Некоректні або дубльовані результати у відомості.');
  finished.set(text(r.userId),r);
 }
 if(hasAttemptStatuses)for(const a of data.attempts){
  if(!members.has(text(a?.userId))||a.testId!==t.id||!['active','expired'].includes(a.status)||attempts.has(text(a.userId))||finished.has(text(a.userId)))throw Error('Некоректні або дубльовані спроби у відомості.');
  attempts.set(text(a.userId),a.status);
 }
 const ordered=[...members.values()].sort((a,b)=>text(a.fullName).localeCompare(text(b.fullName),'uk-UA')||text(a.id).localeCompare(text(b.id)));
 const columns=[['№',5],['ПІБ курсанта',34],['Група',23],['Правильних',13],['Помилок',12],['Балів / '+t.maxPoints,14],['Результат, %',15],['Час, хв:с',14],['Завершено',22],['Підсумок',29]];
 const rows=ordered.map((u,i)=>{
  const r=finished.get(text(u.id));
  if(!r){const status=attempts.get(text(u.id)),label=status==='active'?'Проходить':status==='expired'?'Час вичерпано — очікує завершення':hasAttemptStatuses?'Не розпочинав':'Немає результату';return [i+1,u.fullName,u.groupName,'','','','','','',cell(label,8)];}
  const pending=pendingReview(r);return [i+1,u.fullName,u.groupName,choiceCount(r)?r.correct:'',choiceCount(r)?choiceCount(r)-r.correct:'',r.earnedPoints,cell(pending?'':r.score/100,pending?7:r.passed?12:13),cell(r.durationSeconds/86400,3),cell(serial(r.completedAt,offset),4),cell(pending?'Очікує перевірки':r.passed?'Складено':'Не складено',pending?7:r.passed?5:6)];
 });
 const summarize=(name,list)=>{
  const selected=list.map(u=>finished.get(text(u.id))).filter(Boolean),graded=selected.filter(r=>!pendingReview(r)),passed=graded.filter(r=>r.passed).length;
  return [name,list.length,selected.length,passed,graded.length-passed,list.length-selected.length,cell(graded.length?graded.reduce((n,r)=>n+r.score,0)/graded.length/100:'',2),cell(graded.length?passed/graded.length:'',2)];
 };
 const groups=[...new Set(ordered.map(u=>text(u.groupName)))].sort((a,b)=>a.localeCompare(b,'uk-UA'));
 const summary=groups.map(g=>summarize(g,ordered.filter(u=>text(u.groupName)===g)));summary.push(summarize('Разом',ordered));
 const stamp=new Date(Date.parse(data.generatedAt)-offset*60000).toISOString().slice(0,19).replace('T',' '),zone='UTC'+(offset<=0?'+':'−')+Math.abs(offset/60);
 return {title:'Літакова Комісія',generatedAt:data.generatedAt,scope:t.title,
  meta:`${t.title} · ${t.questionCount} питань · ${t.durationMinutes} хв · максимум ${t.maxPoints} балів · поріг ${t.passingPercent}% · ${stamp} (${zone})`,
  sheets:[
   {name:'Відомість',columns,rows,freezeColumns:3,compactRows:true,fitToHeight:1},
   {name:'Підсумки',columns:[['Група',27],['Курсантів',15],['Завершили',16],['Склали',14],['Не склали',16],['Немає результату',22],['Середній бал',20],['Успішність завершених',25]],rows:summary,freezeColumns:1,compactRows:true,fitToHeight:1},
   {name:'Параметри',columns:[['Показник',32],['Значення',85]],rows:[['Іспит',t.title],['Кількість питань',t.questionCount],['Тривалість, хв',t.durationMinutes],['Максимум балів',t.maxPoints],['Прохідний поріг',cell(t.passingPercent/100,2)],['Часовий пояс дат',zone],['Сформовано',cell(serial(data.generatedAt,offset),4)],['Джерело','Supabase · поточний стан на момент завантаження'],['Оновлення','Для нової відомості повторно натисніть «Excel (.xlsx)» у програмі.']],freezeColumns:1,compactRows:true,fitToHeight:1}
  ]};
}
