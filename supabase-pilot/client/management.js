import * as C from './core.js';
import {readCadets,rosterWorkbook} from './cadet-import.js';
const e=C.esc,id=C.id;
const date=v=>v?new Date(v).toLocaleString('uk-UA'):'—';
const labels={not_started:'Не розпочав',in_progress:'Проходить',expired:'Час вичерпано — очікує завершення',completed:'Завершив'};
const XLSX='application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

export function createManagement(ctx){
 let generation=0,importing=null,lastLogins=[],editing=null,busy=false;
 let exam={groupId:'',testId:'',data:null,error:'',flight:null,at:0,serverAt:0};
 const session=()=>ctx.session();
 const owner=()=>({token:session()?.token,account:ctx.account(),generation});
 const current=o=>o.generation===generation&&session()?.token===o.token&&ctx.account()===o.account&&ctx.user()?.role==='instructor';
 const draft=()=>editing?ctx.account().answerCorrectionDrafts?.[id(editing.result.id)]:null;
 const saveDraft=()=>ctx.scheduleSave();
 function rosterActions(){return '<button data-action="cadet-import">Імпорт з Excel</button>'+(lastLogins.length?'<button data-action="roster-logins">Дані останнього імпорту</button>':'');}
 function exportLogins(){if(lastLogins.length)ctx.download(rosterWorkbook(lastLogins,true),'Kursanty-loginy.xlsx',XLSX);}
 function openImport(){
  const groups=ctx.groups().filter(g=>!g.archived);if(!groups.length)throw Error('Спочатку створіть активну групу.');
  importing={owner:owner(),rows:null,compiled:null,requestId:crypto.randomUUID(),reading:0};
  ctx.dialog('Імпорт курсантів з Excel',`<p>До 100 нових облікових записів. Наявні логіни не перезаписуються; при помилці весь імпорт скасовується.</p><button type="button" data-action="roster-template">Завантажити шаблон .xlsx</button><label class="field">Група для рядків без колонки «Група»<select id="roster-group" name="rosterGroup">${groups.map(g=>`<option value="${e(g.name)}">${e(g.name)}</option>`).join('')}</select></label><label class="field">Файл Excel<input type="file" id="roster-file" accept=".xlsx"></label><p>Колонки: ПІБ, Логін, Група, Пароль. Для порожніх паролів створимо випадкові; після імпорту завантажиться файл із даними для входу.</p><div id="roster-preview" role="status">Оберіть файл для попереднього перегляду.</div>`,async()=>{
   const work=importing;if(!work?.rows||!current(work.owner))throw Error('Спочатку перевірте список із файлу.');
   if(busy)return false;busy=true;document.querySelectorAll('#roster-file,#roster-group').forEach(el=>el.disabled=true);
   try{
    if(!work.compiled){
     const users=[];
     for(let i=0;i<work.rows.length;i+=3){
      const prepared=await Promise.all(work.rows.slice(i,i+3).map(async row=>({fullName:row.fullName,username:row.username,groupName:row.groupName,...await C.credential(row.password)})));
      if(!current(work.owner))return false;users.push(...prepared);
      const box=document.getElementById('roster-preview');if(box)box.textContent='Готуємо облікові записи: '+users.length+'/'+work.rows.length;
     }
     work.compiled={requestId:work.requestId,users};
    }
    const reply=await ctx.rpc('POST','/api/instructor/users/import',work.compiled,work.owner.token);
    if(!current(work.owner))return false;
    if(reply.created!==true||reply.count!==work.rows.length||!Array.isArray(reply.users)||reply.users.length!==work.rows.length)throw Error('Сервер не підтвердив імпорт. Повторіть той самий запит.');
    lastLogins=work.rows.map(({fullName,username,password,groupName})=>({fullName,username,password,groupName}));
    importing=null;exportLogins();ctx.toast('Додано курсантів: '+reply.count+'. Збережіть файл із даними для входу.');await ctx.refresh(true);
   }finally{busy=false;document.querySelectorAll('#roster-file,#roster-group').forEach(el=>el.disabled=false);}
  },'Імпортувати курсантів');
 }
 async function readRoster(file){
  const work=importing;if(busy||!file||!work||!current(work.owner))return;const serial=++work.reading;work.rows=null;work.compiled=null;
  const box=document.getElementById('roster-preview');if(box)box.textContent='Перевіряємо таблицю…';
  try{
   const rows=await readCadets(file,ctx.groups(),document.getElementById('roster-group')?.value||'');
   if(importing!==work||work.reading!==serial||!current(work.owner))return;
   const known=new Set(ctx.account().cadets.map(u=>u.username.toLocaleLowerCase('uk-UA')));
   for(const row of rows)if(known.has(row.username.toLocaleLowerCase('uk-UA')))throw Error('Логін «'+row.username+'» уже є в застосунку.');
   work.rows=rows;work.requestId=crypto.randomUUID();
   if(box)box.innerHTML=`<p>Готово до імпорту: <strong>${rows.length}</strong>. Автоматичних паролів: ${rows.filter(r=>r.generatedPassword).length}.</p><div class="table-wrap"><table><thead><tr><th>ПІБ</th><th>Логін</th><th>Група</th></tr></thead><tbody>${rows.map(r=>`<tr><td>${e(r.fullName)}</td><td>${e(r.username)}</td><td>${e(r.groupName)}</td></tr>`).join('')}</tbody></table></div>`;
  }catch(error){if(importing===work&&serial===work.reading&&current(work.owner)){work.rows=null;if(box)box.textContent=error.message;}}
 }
 async function loadExam(force=false){
  if(ctx.user()?.role!=='instructor'||ctx.page()!=='exam-control'||document.hidden)return;
  if(exam.flight)return exam.flight;
  exam.groupId ||= ctx.groups().find(g=>!g.archived)?.id||'';
  exam.testId ||= ctx.account().tests.find(t=>t.mode==='exam'&&t.published)?.id||'';
  if(!exam.groupId||!exam.testId){ctx.render();return;}
  const own=owner(),groupId=id(exam.groupId),testId=id(exam.testId),state=exam;
  const flight=(async()=>{
   try{
    const reply=await ctx.rpc('GET','/api/instructor/exam-control',{groupId,testId,knownRevision:force?'':state.data?.revision||''},own.token);
    if(!current(own)||exam!==state||id(exam.groupId)!==groupId||id(exam.testId)!==testId)return;
    if(reply.examControlProtocol!==1||id(reply.userId)!==id(ctx.user().id)||id(reply.group?.id)!==groupId||id(reply.test?.id)!==testId||!reply.unchanged&&!Array.isArray(reply.rows))throw Error('Сервер повернув некоректний стан іспиту.');
    if(reply.unchanged){if(!state.data)throw Error('Потрібно повторно завантажити панель.');state.data={...state.data,...reply,rows:state.data.rows};}else state.data=reply;
    state.at=performance.now();state.serverAt=Date.parse(reply.generatedAt);state.error='';
   }catch(error){if(current(own)&&exam===state)state.error=error.message;}
   finally{if(exam===state){state.flight=null;if(current(own)&&ctx.page()==='exam-control')ctx.render();}}
  })();
  state.flight=flight;ctx.render();return flight;
 }
 function examHtml(){
  const data=exam.data,tests=ctx.account().tests.filter(t=>t.mode==='exam'),groups=ctx.groups();
  return `<div class="page-head"><div><h1>Проведення іспиту</h1><p>Стан останнього збереження на сервері. Панель оновлюється кожні 10 секунд.</p></div><button data-action="exam-control-refresh" ${exam.flight?'disabled':''}>Оновити стан</button></div><section class="panel exam-controls"><label class="field">Група<select data-management="exam-group"><option value="">Оберіть групу</option>${groups.map(g=>`<option value="${e(g.id)}" ${id(g.id)===id(exam.groupId)?'selected':''}>${e(g.name)}${g.archived?' · архів':''}</option>`).join('')}</select></label><label class="field">Іспит<select data-management="exam-test"><option value="">Оберіть іспит</option>${tests.map(t=>`<option value="${e(t.id)}" ${id(t.id)===id(exam.testId)?'selected':''}>${e(t.title)}</option>`).join('')}</select></label></section>${exam.error?`<div class="notice warn" role="alert">${e(exam.error)}${data?' Показано останній отриманий стан.':''}</div>`:''}${!data?'<section class="panel"><p>'+(!tests.length?'Створіть іспит у меню «Тести».':exam.flight?'Завантажуємо стан…':'Оберіть групу та іспит.')+'</p></section>':`${data.test.assigned===false?'<div class="notice warn">Іспит не призначений цій групі. Змініть призначення в меню «Тести».</div>':data.test.open===false?'<div class="notice">Початок нових спроб закритий. Розпочаті роботи можна завершити.</div>':''}<p class="muted" role="status">Оновлено: ${e(date(data.generatedAt))}</p><div class="cards exam-counts">${[['У групі',data.counts.total],['Не розпочали',data.counts.notStarted],['Проходять',data.counts.inProgress],['Час вичерпано',data.counts.expired],['Завершили',data.counts.completed]].map(([label,value])=>`<div class="stat"><div class="eyebrow">${e(label)}</div><div class="value">${value}</div></div>`).join('')}</div><div class="table-wrap"><table><thead><tr><th>Курсант</th><th>Стан</th><th>Відповідей збережено</th><th>Залишилося</th><th>Збережено на сервері</th><th>Результат</th></tr></thead><tbody>${data.rows.map(row=>`<tr><td>${e(row.fullName)}<small>${e(row.username)}${row.active?'':' · обліковий запис вимкнений'}</small></td><td>${e(labels[row.status]||row.status)}</td><td>${row.answeredCount}/${row.totalQuestions}</td><td data-exam-deadline="${row.status==='in_progress'?e(row.deadline):''}">${row.status==='expired'?'00:00':'—'}</td><td>${e(date(row.lastSavedAt))}</td><td>${row.resultId?`<button class="small" data-action="control-result" data-id="${e(row.resultId)}">${row.score==null?'На перевірці':e(row.score)+'%'}</button>`:'—'}</td></tr>`).join('')||'<tr><td colspan="6">У групі ще немає курсантів.</td></tr>'}</tbody></table></div>`}`;
 }
 function tick(){
  if(ctx.page()!=='exam-control'||!exam.data)return;
  const now=exam.serverAt+performance.now()-exam.at;
  document.querySelectorAll('[data-exam-deadline]').forEach(el=>{if(!el.dataset.examDeadline)return;const seconds=Math.max(0,Math.ceil((Date.parse(el.dataset.examDeadline)-now)/1000));el.textContent=Math.floor(seconds/60)+':'+String(seconds%60).padStart(2,'0');});
 }
 async function openAmend(resultId){
  if(ctx.user()?.role!=='instructor')return;const own=owner();await ctx.stopReview();
  const reply=await ctx.rpc('GET','/api/instructor/results/'+encodeURIComponent(resultId)+'/amend',{},own.token);
  if(!current(own))return;
  if(reply.answerAmendmentProtocol!==1||id(reply.result?.id)!==id(resultId)||!Array.isArray(reply.source?.questions)||!reply.answers)throw Error('Не вдалося відкрити завершену роботу.');
  editing={...reply,history:[],historyLoaded:false};const a=ctx.account();a.answerCorrectionDrafts??={};
  a.answerCorrectionDrafts[id(resultId)]??={answers:structuredClone(reply.answers),reason:'',expectedRevision:reply.expectedRevision,requestId:''};
  await ctx.persist();await ctx.navigate('answer-edit');
 }
 const originalText=q=>{const value=editing.originalAnswers[q.id];return q.type==='written'?String(value??''):(q.answers||[]).filter(a=>Array.isArray(value)?value.includes(id(a.id)):id(value)===id(a.id)).map(a=>a.text).join('; ')||'Без відповіді';};
 function answerHtml(){
  const d=draft();if(!editing||!d)return '<section class="panel"><h1>Оберіть завершену роботу</h1></section>';
  const stale=d.expectedRevision!==editing.expectedRevision;
  return `<div class="page-head"><div><h1>Виправлення завершеної роботи</h1><p>${e(editing.result.userName)} · ${e(editing.result.testTitle)}</p></div><button data-action="control-result" data-id="${e(editing.result.id)}">← До роботи</button></div><div class="notice">Початкові відповіді курсанта зберігаються. Бал перерахується автоматично. Змінена письмова відповідь потребуватиме повторної перевірки.</div>${stale?'<div class="notice warn">Роботу вже змінено. Ваша чернетка збережена; завантажте поточну версію перед новим виправленням.</div>':''}<section class="panel"><label class="field">Причина виправлення<textarea ${busy?'disabled':''} data-management="amend-reason" minlength="3" maxlength="1000" rows="3">${e(d.reason)}</textarea></label></section>${editing.source.questions.map((q,index)=>`<section class="panel amendment-question"><h3>${index+1}. ${e(q.text)}</h3><p class="muted preserve-text">Початкова відповідь: ${e(originalText(q))}</p>${q.type==='written'?`<label class="field">Уточнена відповідь<textarea ${busy?'disabled':''} data-management="amend-written" data-question-id="${e(q.id)}" maxlength="3000" rows="4">${e(d.answers[q.id]??'')}</textarea></label>`:`<fieldset class="amendment-answers" ${busy?'disabled':''}><legend>Уточнений вибір</legend>${q.answers.map(a=>`<label class="check"><input type="checkbox" data-management="amend-choice" data-question-id="${e(q.id)}" value="${e(a.id)}" ${(d.answers[q.id]||[]).includes(id(a.id))?'checked':''}>${e(a.text)}</label>`).join('')}</fieldset>`}</section>`).join('')}<div class="actions"><button class="primary" data-action="amend-save" ${busy||stale?'disabled':''}>${busy?'Зберігаємо…':'Зберегти й перерахувати'}</button><button data-action="amend-reload">Завантажити поточну роботу</button><button data-action="amend-history">Історія виправлень (${editing.answerRevision})</button></div>${editing.historyLoaded?`<section class="panel"><h2>Історія виправлень</h2>${editing.history.map(h=>`<article class="amendment-history"><strong>№${h.revision} · ${e(h.authorName)}</strong><small>${e(date(h.createdAt))} · змінено питань: ${h.changedQuestions} · бал: ${h.beforeScore??'очікував перевірки'} → ${h.afterScore??'очікує перевірки'}</small><p class="preserve-text">${e(h.reason)}</p></article>`).join('')||'<p>Виправлень ще немає.</p>'}${editing.history.length&&editing.history.at(-1).revision>1?'<button data-action="amend-history-more">Попередні записи</button>':''}</section>`:''}`;
 }
 async function saveAmend(){
  const d=draft();if(!d||!editing||busy)return;if(d.reason.trim().length<3)throw Error('Зазначте причину виправлення: щонайменше 3 символи.');
  const own=owner(),resultId=id(editing.result.id),body={answers:structuredClone(d.answers),reason:d.reason.trim(),expectedRevision:d.expectedRevision,requestId:d.requestId||=crypto.randomUUID()};
  busy=true;ctx.render();
  try{
   await ctx.persist();const reply=await ctx.rpc('POST','/api/instructor/results/'+encodeURIComponent(resultId)+'/amend',body,own.token);
   if(!current(own))return;
   C.validateResult(reply.result,editing.result.userId,editing.result.testId);
   if(reply.amended!==true)throw Error('Сервер не підтвердив виправлення.');
   const a=ctx.account();a.results=C.mergeResults(a.results,[reply.result]);a.reviews??={};a.reviews[resultId]=reply.review;a.resultWriteVersion=(a.resultWriteVersion||0)+1;
   delete a.answerCorrectionDrafts[resultId];if(a.gradingDrafts)delete a.gradingDrafts[resultId];delete a.cadetCardCache;
   await ctx.persist();ctx.toast('Відповіді уточнено. Новий результат збережений; оригінал залишився в історії.');
   busy=false;await ctx.openResult(resultId);await ctx.refresh(true);
  }catch(error){if(current(own)&&error.code==='REVISION_CONFLICT'){editing.expectedRevision=-1;ctx.render();}throw error;}
  finally{busy=false;if(current(own))ctx.render();}
 }
 async function history(more=false){
  if(!editing)return;const own=owner(),target=editing.result.id;
  const reply=await ctx.rpc('GET','/api/instructor/results/'+encodeURIComponent(target)+'/amendments',more?{beforeRevision:editing.history.at(-1).revision}:{},own.token);
  if(!current(own)||editing?.result.id!==target)return;
  if(reply.answerAmendmentProtocol!==1||!Array.isArray(reply.entries))throw Error('Не вдалося отримати історію.');
  editing.history=more?[...editing.history,...reply.entries]:reply.entries;editing.historyLoaded=true;ctx.render();
 }
 async function action(act,button){
  if(ctx.user()?.role!=='instructor')return false;
  if(act==='cadet-import'){openImport();return true;}
  if(act==='roster-template'){ctx.download(rosterWorkbook(),'Kursanty-shablon.xlsx',XLSX);return true;}
  if(act==='roster-logins'){exportLogins();return true;}
  if(act==='exam-control-refresh'){await loadExam(true);return true;}
  if(act==='control-result'){await ctx.openResult(button.dataset.id);return true;}
  if(act==='amend-open'){await openAmend(button.dataset.id);return true;}
  if(act==='amend-save'){await saveAmend();return true;}
  if(act==='amend-history'||act==='amend-history-more'){await history(act.endsWith('-more'));return true;}
  if(act==='amend-reload'){const target=editing?.result.id;if(!target)return true;ctx.confirm('Завантажити поточну роботу?','Чернетку цього виправлення буде замінено поточними відповідями із сервера.',async()=>{delete ctx.account().answerCorrectionDrafts[target];await openAmend(target);});return true;}
  return false;
 }
 function input(el){
  const kind=el.dataset.management,d=draft();if(!kind||!d||ctx.user()?.role!=='instructor')return false;
  if(busy)return true;
  if(kind==='amend-reason')d.reason=el.value;
  else if(kind==='amend-written')d.answers[el.dataset.questionId]=el.value;
  else if(kind==='amend-choice'){
   const q=editing.source.questions.find(q=>id(q.id)===el.dataset.questionId),selected=(d.answers[q.id]||[]).filter(x=>id(x)!==el.value);
   if(el.checked){if(selected.length>=2){el.checked=false;ctx.toast('Можна обрати максимум два варіанти.');return true;}selected.push(el.value);}
   d.answers[q.id]=selected.sort();
  }else return false;
  d.requestId='';saveDraft();return true;
 }
 async function change(el){
  if(el.id==='roster-file'){await readRoster(el.files[0]);return true;}
  if(el.id==='roster-group'&&importing){importing.rows=null;importing.compiled=null;const file=document.getElementById('roster-file')?.files[0];if(file)await readRoster(file);return true;}
  if(el.dataset.management==='exam-group'||el.dataset.management==='exam-test'){
   if(exam.flight){exam={...exam,flight:null};}
   exam[el.dataset.management==='exam-group'?'groupId':'testId']=el.value;exam.data=null;await loadExam(true);return true;
  }
  return false;
 }
 function reset(){generation++;importing=null;lastLogins=[];editing=null;busy=false;exam={groupId:'',testId:'',data:null,error:'',flight:null,at:0,serverAt:0};}
 return {rosterActions,examHtml,answerHtml,loadExam,tick,action,input,change,reset,get busy(){return busy;}};
}
