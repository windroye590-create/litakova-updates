"""Apply the focused one-exam views to a generated client, never to source/."""
import pathlib,re,shutil
ROOT=pathlib.Path(__file__).resolve().parents[1]
def apply(client):
    web=client/'web';app=web/'app.js';text=app.read_text()
    text="import {singleHome,singleResults,singleProfile,singleResult} from './single-test-ui.js';\n"+text
    replacements=[('function home(){','function catalogTestState(',"function home(){return singleHome(account(),user());}\n"),
      ('function tests(){','function resultsView(',"function tests(){return singleHome(account(),user());}\n"),
      ('function results(){','function runner(',"function results(){return singleResults(account(),user());}\n"),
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
 if(page==='runner'"""
    text=text.replace(anchor,review,1);app.write_text(text)
    shutil.copyfile(ROOT/'client/single-test-ui.js',web/'single-test-ui.js')
    with (web/'style.css').open('a') as f:f.write('\n'+(ROOT/'client/single-test.css').read_text())
