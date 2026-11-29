import * as C from './core.js';
const e=C.esc,id=C.id;
const clock=seconds=>{const s=Math.max(0,Math.floor(Number(seconds)||0));return `${Math.floor(s/60)}:${String(s%60).padStart(2,'0')}`;};
const date=value=>{const d=new Date(value);return Number.isFinite(d.getTime())?d.toLocaleString('uk-UA'):'—';};
const action=(name,label,record='',primary=false)=>`<button ${primary?'class="primary" ':''}data-action="${name}" ${record?`data-id="${e(record)}"`:''}>${label}</button>`;
const stat=(label,value)=>`<div class="panel assessment-stat"><small>${label}</small><strong>${e(value)}</strong></div>`;
const testOf=a=>a.tests.length===1?a.tests[0]:null;
const finished=a=>new Map(a.results.map(r=>[id(r.userId),r]));

export function singleHome(a,u){
 const t=testOf(a),teacher=u.role==='instructor',own=a.results.find(r=>id(r.userId)===id(u.id));
 if(!t)return `<section class="panel"><h1>Пробне тестування</h1><p>${teacher?'Іспит ще готується. Оновіть дані трохи згодом.':'Для вашої групи поки немає відкритого тесту.'}</p></section>`;
 const run=a.run?.test?.id===t.id?a.run:null,completed=finished(a),total=a.cadets.length;
 return `<section class="panel assessment-intro"><div class="eyebrow">Пробне тестування</div><h1>${e(t.title)}</h1><p>${teacher?'Учасники проходять один іспит. Тут з’являються збережені результати.':`Вітаємо, ${e(C.nameOf(u))}. Після завершення ви одразу побачите свій результат.`}</p><div class="assessment-metrics">${stat('Питань',t.questionCount)}${stat('На проходження',t.durationMinutes+' хв')}${stat('Прохідний бал',t.passingPercent+'%')}${stat('Максимум балів',t.maxPoints??t.questionCount)}</div>${teacher?`<div class="assessment-progress"><strong>Завершили ${a.results.length} із ${total}</strong><progress max="${Math.max(total,1)}" value="${a.results.length}" aria-label="Завершені роботи"></progress></div>${action('nav','Переглянути результати','','primary').replace('data-action="nav"','data-action="nav" data-page="results"')}`:own?`<div class="notice"><strong>Ваш іспит завершено — ${e(own.score)}% (${e(own.earnedPoints)}/${e(own.maxPoints)} балів).</strong><p>Результат збережено, інструктор уже може його переглянути.</p></div>${action('assessment-review','Переглянути мій результат',own.id,true)}`:run?`<p>Відповіді збережено. Продовжіть почату спробу; час іспиту продовжує спливати.</p>${action('resume','Продовжити іспит','',true)}`:t.access?.open===false?'<p>Іспит завершено інструктором. Нові спроби закриті.</p>':`<p>Доступна одна спроба. Для початку потрібен інтернет. Під час проходження відповіді зберігаються на цьому ПК та синхронізуються.</p>${action('start','Почати тест →',t.id,true)}`}<details class="assessment-rules"><summary>Правила та умови іспиту</summary><div>${e(t.description||'').replaceAll('\n','<br>')}</div></details></section>${teacher?roster(a):''}`;
}
function roster(a){
 const records=finished(a),cadets=[...a.cadets].sort((a,b)=>C.nameOf(a).localeCompare(C.nameOf(b),'uk-UA'));
 return `<div class="table-wrap assessment-roster" tabindex="0" role="region" aria-label="Результати учасників"><table><thead><tr><th>Курсант</th><th>Стан</th><th>Бали</th><th>Результат</th><th>Час</th><th></th></tr></thead><tbody>${cadets.map(c=>{const r=records.get(id(c.id));return `<tr><td><strong>${e(C.nameOf(c))}</strong></td><td>${r?'Завершив':'Немає результату'}</td><td>${r?`${e(r.earnedPoints)}/${e(r.maxPoints)}`:'—'}</td><td>${r?`${e(r.score)}% · ${r.passed?'Складено':'Не складено'}`:'—'}</td><td class="assessment-time">${r?clock(r.durationSeconds):'—'}</td><td>${r?action('assessment-review','Переглянути',r.id):''}</td></tr>`;}).join('')||'<tr><td colspan="6">Учасників поки немає.</td></tr>'}</tbody></table></div>`;
}
export function singleResults(a,u,excelButton=''){
 const teacher=u.role==='instructor';
 if(teacher)return `<div class="assessment-heading"><div><h1>Результати тестування</h1><p>Завершених робіт: ${a.results.length} із ${a.cadets.length}. Excel містить усіх курсантів і підсумки групи.</p></div><div class="actions">${excelButton}${action('assessment-csv','↓ CSV')}</div></div>${releasePanel(testOf(a))}${roster(a)}`;
 const r=a.results.find(r=>id(r.userId)===id(u.id));
 return `<section class="panel"><h1>Мій результат</h1>${r?`<h2>${e(r.score)}% · ${e(r.earnedPoints)}/${e(r.maxPoints)} балів</h2><p>${e(r.testTitle)}<br>${e(date(r.completedAt))}</p><div class="actions">${action('assessment-review','Переглянути роботу',r.id,true)}${action('assessment-csv','↓ CSV для Excel')}</div>`:'<p>Після завершення іспиту тут з’явиться ваша оцінка.</p><button data-action="nav" data-page="home">До тесту</button>'}</section>`;
}
function releasePanel(t){
 if(!t)return '';
 if(t.answersReleased)return '<section class="panel assessment-release"><h2>Правильні відповіді відкриті</h2><p>Курсанти можуть переглянути правильні варіанти у своїй роботі. Нові спроби закриті.</p></section>';
 const active=Number(t.activeAttempts)||0;
 return `<section class="panel assessment-release"><h2>Показ правильних відповідей</h2><p>Курсант одразу бачить оцінку. Правильні варіанти приховані до вашого рішення.</p>${active?`<p>Ще проходять іспит: ${e(active)}. Дочекайтеся завершення та оновіть дані.</p>`:''}<button data-action="assessment-release" data-id="${e(t.id)}" ${active?'disabled':''}>Завершити іспит і відкрити відповіді</button></section>`;
}
export function singleProfile(a,u){
 return `<section class="panel"><h1>Мій профіль</h1><h2>${e(C.nameOf(u))}</h2><p>${u.role==='instructor'?'Інструктор':e(u.groupName)}<br>Логін: ${e(u.username)}</p><p>Для входу на іншому ПК використовуйте той самий логін, пароль та групу.</p><div class="actions">${action('theme','Змінити тему')}${action('logout','Вийти з облікового запису')}</div></section>`;
}
export function singleResult(reply,a,u){
 const r=reply?.result;
 if(!r)return '<section class="panel result-card"><h1>Очікуємо підтвердження</h1><p>Відповіді збережено на цьому ПК. Програма повторить надсилання після відновлення зв’язку.</p><button data-action="nav" data-page="home">Головна</button></section>';
 const available=u.role==='instructor'||reply.reviewAvailable===true||a.tests.find(t=>id(t.id)===id(r.testId))?.answersReleased===true;
 const review=available?C.enrichReview(reply.review,a.fullTests?.[id(r.testId)]):[];
 return `<section class="panel result-card assessment-result"><div class="eyebrow">Іспит завершено</div><h1>${e(r.testTitle)}</h1><p>${e(r.userName)} · ${e(r.groupName)}</p><div class="score">${e(r.score)}<small>%</small></div><span class="tag ${r.passed?'':'exam'}">${r.passed?'СКЛАДЕНО':'НЕ СКЛАДЕНО'}</span><div class="assessment-metrics">${stat('Балів',`${r.earnedPoints}/${r.maxPoints}`)}${stat('Правильних',`${r.correct}/${r.total}`)}${stat('Помилок',r.total-r.correct)}${stat('Час',clock(r.durationSeconds))}</div><p>Результат збережено. Його бачить інструктор.</p><div class="actions"><button class="primary" data-action="nav" data-page="results">${u.role==='instructor'?'Усі результати':'Мій результат'}</button><button data-action="nav" data-page="home">Головна</button></div>${available?`<details class="assessment-review"><summary>Відповіді та помилки · ${review.length} питань</summary>${review.map((q,i)=>`<article class="assessment-answer"><h3>${i+1}. ${e(q.questionText)}</h3><strong>${q.isCorrect?'✓ Правильно':'✕ Неправильно'} · ${e(q.earnedPoints??(q.isCorrect?q.maxPoints:0))}/${e(q.maxPoints)} балів</strong><p>Ваша відповідь: ${e(q.selectedAnswerText)}</p><p>Правильна відповідь: ${e(q.correctAnswerText)}</p>${q.explanation?`<p class="muted">${e(q.explanation)}</p>`:''}</article>`).join('')}</details>`:`<div class="notice assessment-review-locked"><p>Правильні відповіді ще не відкриті. Інструктор відкриє їх після завершення іспиту групою.</p>${action('assessment-review','Перевірити доступ до відповідей',r.id)}</div>`}</section>`;
}
