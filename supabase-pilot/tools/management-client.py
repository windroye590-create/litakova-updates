"""Attach instructor management only to the generated Supabase catalog client."""
from pathlib import Path
import shutil
ROOT=Path(__file__).resolve().parents[1]

def apply(client):
    web=client/'web';app=web/'app.js';text=app.read_text()
    def change(old,new):
        nonlocal text
        assert text.count(old)==1,old[:100]
        text=text.replace(old,new)
    text="import {createManagement} from './management.js';\n"+text
    change("[['tests','Тести'],['results','Результати'],['bank','Банк питань'],['more','Профіль']]",
           "[['tests','Тести'],['exam-control','Проведення іспиту'],['groups','Групи'],['cadets','Курсанти'],['results','Результати'],['bank','Банк питань'],['more','Профіль']]")
    change("grading:gradingScreen,more,bank:bankScreen", "grading:gradingScreen,'exam-control':management.examHtml,'answer-edit':management.answerHtml,more,bank:bankScreen")
    change('function resetSessionViews(){','function resetSessionViews(){\n management.reset();')
    change("async function navigate(next){", "async function navigate(next){if(management.busy){toast('Зачекайте завершення збереження.');return;}")
    change(" if(next==='cadet-card'&&instructor())return cadetCard.load();", " if(next==='exam-control'&&instructor())return management.loadExam(true);\n if(next==='cadet-card'&&instructor())return cadetCard.load();")
    change('if(refreshing===S.session.token){refreshQueued=true;forceQueued=forceQueued||force;return;}',
           'if(refreshing===S.session.token){refreshQueued=true;forceQueued=forceQueued||force;return refresh.completion?.promise;}')
    change("if(page==='editor'||page==='runner'||page==='grading')await persist();",
           "if(page==='editor'||page==='runner'||page==='grading'||page==='answer-edit')await persist();")
    change("'<button data-action=\"new-intake\" '+(account().capabilities?.newIntake?'':'disabled')+'>Підготувати новий набір</button><button class=\"primary\" data-action=\"add-cadet\">+ Додати курсанта</button>'",
           "management.rosterActions()+'<button class=\"primary\" data-action=\"add-cadet\">+ Додати курсанта</button>'")
    change('<button class="small danger" data-action="delete-cadet" data-id="${e(u.id)}">Видалити повністю</button>','')
    change('<select name="groupName" required>${groupOptions()}</select>',
           '<select name="groupName" required><option value="">Оберіть групу</option>${S.groups.filter(g=>!g.archived).map(g=>`<option value="${e(g.name)}">${e(g.name)}</option>`).join(\'\')}</select>')
    change('Нові тести й матеріали визначатимуться новою групою.','Доступ до нових тестів визначатиметься новою групою. Курсант повторно ввійде з новою групою.')
    change(" const act=button.dataset.action,q=+button.dataset.q,j=+button.dataset.a,tid=button.dataset.id;",
           " const act=button.dataset.action,q=+button.dataset.q,j=+button.dataset.a,tid=button.dataset.id;\n if(management.busy&&act==='cancel-modal'){toast('Зачекайте завершення збереження.');return;}\n if(await management.action(act,button))return;")
    change(" if(page==='cadet-card')cadetCard.input(el);", " if(management.input(el))return;\n if(page==='cadet-card')cadetCard.input(el);")
    change("document.addEventListener('change',event=>{const el=event.target;",
           "document.addEventListener('change',event=>{const el=event.target;if(el.id==='roster-file'||el.id==='roster-group'||['exam-group','exam-test'].includes(el.dataset.management)){management.change(el).catch(x=>toast(x.message));return;}")
    change('function gradingScreen(){','function baseGradingScreen(){')
    text+='''
function gradingScreen(){return baseGradingScreen()+(grading?`<section class="panel answer-amendment-entry"><h2>Уточнення відповідей</h2><p>Виправте відповідь у завершеній роботі із зазначенням причини. Початкові відповіді й попередній результат залишаться в історії.</p>${grading.result.answersAmended?`<p>Виправлень відповідей: ${e(grading.result.answerRevision||1)}</p>`:''}<button data-action="amend-open" data-id="${e(grading.result.id)}">Редагувати відповіді / історія</button></section>`:'');}
'''
    anchor='const updater=createUpdater({local,'
    setup='''const management=createManagement({rpc,account,user,session:()=>S.session,groups:()=>S.groups,page:()=>page,render,persist,scheduleSave,refresh,toast,dialog,confirm:confirmAction,navigate,openResult:openGrading,stopReview:()=>reviewPresence.stop(),download});
icons['exam-control']=icons.results;
setInterval(()=>management.loadExam().catch(()=>{}),10000);
setInterval(()=>management.tick(),1000);
'''
    change(anchor,setup+anchor)
    change('canApply:()=>user()&&account().run?', "canApply:()=>management.busy?'Оновлення готове. Чекаємо завершення збереження…':user()&&account().run?")
    app.write_text(text)
    for name in ['management.js','cadet-import.js']:
        shutil.copyfile(ROOT/'client'/name,web/name)
    office=web/'office-import.js';value=office.read_text()
    assert value.count('async function excel(zip,name){')==1 and value.count('return parseSheetRows(sheets,name);')==1
    value=value.replace('async function excel(zip,name){','async function excel(zip,name,raw=false){').replace('return parseSheetRows(sheets,name);','return raw?sheets:parseSheetRows(sheets,name);')
    value+='''
export async function readWorkbookRows(filename,input){
 if(!/\\.xlsx$/i.test(filename))throw Error('Оберіть книгу Excel .xlsx.');
 const zip=await archive(input instanceof Uint8Array?input:new Uint8Array(input));
 if(!zip.has('xl/workbook.xml'))throw Error('Це не книга Excel .xlsx.');
 return excel(zip,filename,true);
}
'''
    office.write_text(value)
    with (web/'style.css').open('a') as stream:
        stream.write('\n.exam-controls{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:18px}.exam-counts{grid-template-columns:repeat(5,minmax(0,1fr))}.amendment-question{margin-bottom:16px}.amendment-answers{display:grid;gap:12px;border:0;padding:0;margin-top:16px}.amendment-answers legend{margin-bottom:10px}.amendment-history{padding:14px 0;border-bottom:1px solid var(--line)}.amendment-history small{display:block;margin-top:6px}@media(max-width:900px){.exam-counts{grid-template-columns:repeat(2,minmax(0,1fr))}.exam-controls{grid-template-columns:1fr}}\n')
