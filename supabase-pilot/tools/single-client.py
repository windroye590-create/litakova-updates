"""Apply the focused one-exam views to a generated client, never to source/."""
import pathlib,re,shutil
ROOT=pathlib.Path(__file__).resolve().parents[1]
def apply(client):
    web=client/'web';app=web/'app.js';text=app.read_text()
    text="import {singleHome,singleResults,singleProfile,singleResult} from './single-test-ui.js';\nimport {assessmentReportModel} from './assessment-excel.js';\n"+text
    replacements=[('function home(){','function catalogTestState(',"function home(){return singleHome(account(),user());}\n"),
      ('function tests(){','function resultsView(',"function tests(){return singleHome(account(),user());}\n"),
      ('function results(){','function runner(',"function results(){return singleResults(account(),user(),excelReportButton());}\n"),
      ('function resultScreen(){','function more(',"function resultScreen(){return singleResult(lastResult,account(),user());}\n"),
      ('function more(){','function bankScreen(',"function more(){return singleProfile(account(),user());}\n")]
    for start,end,replacement in replacements:
        a=text.find(start);b=text.find(end,a+len(start));assert a>=0 and b>a,(start,end)
        # The results section also contains renderer helpers; keep every helper
        # following its own closing function. That function occupies one line.
        if start=='function results(){':
            b=text.find('\n}',a)+2
        text=text[:a]+replacement+text[b:]
    old=" const nav=instructor()?[['home','Головна'],['tests','Тести'],['groups','Групи'],['cadets','Курсанти'],['results','Результати']]:[['home','Головна'],['tests','Мої тести'],['results','Мої результати'],['more','Профіль']];"
    assert old in text;text=text.replace(old," const nav=[['home','Тестування'],['results',instructor()?'Результати':'Мій результат'],['more','Профіль']];")
    text,n=re.subn(r" const u=user\(\),a=account\(\),navPage=.*?;\n", " const u=user(),a=account(),navPage=page==='tests'?'home':page;\n",text);assert n==1
    text,n=re.subn(r"\$\{instructor\(\)\?`<nav class=\"nav nav-settings\".*?</nav>`:''\}",'',text);assert n==1
    text=text.replace("authRole='instructor',authMode='login'","authRole='cadet',authMode='login'")
    text=text.replace('Навчання та іспити.<br>Усе під контролем.','Один іспит.<br>Ваш результат.')
    text=text.replace('Створюйте тести, проходьте навчання й переглядайте результати зі спільного сервера.','Увійдіть для пробного тестування. Після завершення ви одразу побачите свою оцінку.')
    text=text.replace("home:()=>unfinishedWork()+home()","home")
    # Keep the question and its four choices in view; the full question index
    # stays available on demand rather than taking several rows on every page.
    start=text.index('function runner(){');end=text.index('\n',start)
    runner=text[start:end]
    runner=runner.replace('class="runner"','class="runner assessment-runner"',1)
    runner=runner.replace('<div class="question-nav">','<details class="runner-navigation"><summary>Номери питань</summary><div class="question-nav">',1)
    runner=runner.replace('</div><div class="panel"><div class="row"','</div></details><div class="panel run-question"><div class="row"',1)
    assert 'runner-navigation' in runner and 'run-question' in runner
    text=text[:start]+runner+text[end:]
    anchor="document.body.classList.toggle('dark',S.theme==='dark');"
    assert text.count(anchor)==1
    text=text.replace(anchor,anchor+"document.body.classList.toggle('assessment-running',Boolean(user()&&page==='runner'));")
    text=text.replace(" if(next==='more'&&instructor())return loadInstructors();", " if(next==='more')return;")
    text=text.replace("S.groups=(await rpc('GET','/api/groups')).groups||[];lastError='';", "S.groups=(await rpc('GET','/api/groups')).groups||[];if(S.groups.length===1&&!authGroup)authGroup=S.groups[0].name;lastError='';")
    start=text.index('function exportResultsXlsx(all=false){');end=text.index('\n}\n',start)+3
    text=text[:start]+"""function exportResultsXlsx(){
 if(!instructor())return Promise.resolve();const token=S.session.token,a=account();
 if(exportResultsXlsx.flight?.token===token)return exportResultsXlsx.flight.promise;
 const flight={token,promise:null};exportResultsXlsx.flight=flight;
 flight.promise=Promise.resolve().then(async()=>{
  render();const reply=await rpc('GET','/api/assessment/report',{},token);
  if(S.session?.token!==token||account()!==a)return;
  if(id(reply.userId)!==id(user().id))throw Error('Відомість належить іншому обліковому запису.');
  const offset=new Date(reply.generatedAt).getTimezoneOffset(),model=assessmentReportModel(reply,{timezoneOffsetMinutes:offset});
  download(xlsxBytes(model),reportFilename(reply.scope,reply.generatedAt,offset),XLSX_MIME);
  toast('Відомість Excel збережено · курсантів: '+reply.cadets.length+' · завершили: '+reply.results.length);
 }).finally(()=>{if(exportResultsXlsx.flight===flight){exportResultsXlsx.flight=null;if(S.session?.token===token)render();}});
 return flight.promise;
}
"""+text[end:]
    anchor=' const a=account();\n if(page===\'runner\''
    assert anchor in text
    review=""" const a=account();
 if(act==='assessment-csv')return download(C.resultCSV(a.results.filter(r=>instructor()||id(r.userId)===id(user().id))),'Litakova-single-test-results.csv','text/csv;charset=utf-8');
 if(act==='assessment-review'){
  const session=S.session,reply=await rpc('GET','/api/results/'+encodeURIComponent(tid)+'/review',{},session.token);
  if(S.session?.token!==session.token)return;
  C.validateResult(reply.result,instructor()?reply.result.userId:session.user.id,reply.result.testId);
  a.reviews[id(reply.result.id)]=reply.review||[];await persist();
  lastResult={...reply,testId:id(reply.result.testId)};page='result';render();return;
 }
 if(act==='assessment-release'){
  if(!instructor())return;const session=S.session,t=a.tests.find(v=>id(v.id)===tid);if(!t)return;
  return confirmAction('Завершити іспит і відкрити відповіді?',
   'Нові спроби будуть закриті. Курсанти побачать правильні варіанти у своїх роботах. Спроби, час яких вичерпано, будуть завершені зі збереженими відповідями.',async()=>{
    if(S.session?.token!==session.token)return;
    await rpc('POST','/api/assessment/answers/release',{testId:t.id,expectedRevision:t.access.revision},session.token);
    if(S.session?.token!==session.token)return;
    await refresh(true);toast('Іспит завершено. Правильні відповіді відкриті для групи.');
   },'Відкрити відповіді');
 }
 if(page==='runner'"""
    text=text.replace(anchor,review,1);app.write_text(text)
    # A deadline-sensitive checkpoint begins directly from the input event,
    # while the controller persists locally before sending anything remotely.
    old='a.run.answers=next;journal(runCheckpoint());scheduleSave();render();'
    assert text.count(old)==1
    text=text.replace(old,'a.run.answers=next;journal(runCheckpoint());scheduleSave();examSession.checkpointChanged().catch(()=>{});render();')
    old="function tick(){if(!alive()||!user()||page!=='runner')return;"
    assert text.count(old)==1
    text=text.replace(old,old+"if(account().run?.examProtocol===1){const fields=$('.run-answers');if(fields)fields.disabled=!examSession.editable(account().run);}")
    app.write_text(text)
    shutil.copyfile(ROOT/'client/exam-session.js',web/'exam-session.js')
    shutil.copyfile(ROOT/'client/single-test-ui.js',web/'single-test-ui.js')
    shutil.copyfile(ROOT/'client/assessment-excel.js',web/'assessment-excel.js')
    # Extend the generated writer with per-sheet compact printing. Production
    # source and legacy report defaults are retained exactly.
    report=web/'excel-report.js';writer=report.read_text()
    for old,new in [
      ('function rptRowHeight(values,columns,minimum=32)', 'function rptRowHeight(values,columns,minimum=32,compact=false)'),
      ('lines*14+12', 'lines*(compact?12:14)+(compact?8:12)'),
      ('rptRowHeight(values,sheet.columns)', 'rptRowHeight(values,sheet.columns,sheet.compactRows?20:32,!!sheet.compactRows)'),
      ('fitToHeight="0"', '''fitToHeight="'+(sheet.fitToHeight??0)+'"''')]:
        assert writer.count(old)==1,old
        writer=writer.replace(old,new)
    report.write_text(writer)
    with (web/'style.css').open('a') as f:f.write('\n'+(ROOT/'client/single-test.css').read_text())
