#!/usr/bin/env python3
"""Validate a private exam snapshot and prepare an additive pilot activation."""
import argparse,hashlib,json,pathlib,re
ROOT=pathlib.Path(__file__).resolve().parents[1]
def prepare(value):
    if value.get('mode')!='exam':raise ValueError('Expected an exam')
    questions=value['questions'];seen=set();out=[]
    if not 1<=len(questions)<=200:raise ValueError('Unsupported question count')
    for q in questions:
        if q.get('type','choice')!='choice':raise ValueError('Immediate grading requires choice questions')
        qid=str(q['id'])
        if not qid or qid in seen:raise ValueError('Duplicate question ID')
        seen.add(qid);answers=[];ids=set()
        for a in q['answers']:
            aid=str(a['id'])
            if not aid or aid in ids or not isinstance(a['isCorrect'],bool):raise ValueError('Invalid answer key')
            ids.add(aid);answers.append({'id':aid,'text':str(a['text']),'isCorrect':a['isCorrect']})
        if not 2<=len(answers)<=6 or not 1<=sum(a['isCorrect'] for a in answers)<=2:raise ValueError('Unsupported answer count')
        points=q.get('maxPoints',1)
        if not isinstance(points,int) or not 1<=points<=100:raise ValueError('Invalid points')
        if not 1<=len(str(q['text']))<=1000 or any(not 1<=len(a['text'])<=500 for a in answers):raise ValueError('Question text is invalid')
        out.append({'id':qid,'type':'choice','text':str(q['text']),'explanation':str(q.get('explanation','')),'maxPoints':points,'answers':answers})
    minutes=int(value['durationMinutes']);passing=int(value['passingPercent'])
    if not 1<=minutes<=1440 or not 0<=passing<=100:raise ValueError('Invalid exam settings')
    description=str(value.get('description',''));random=re.search(r'\[\[LK-RANDOM:([^\]]+)\]\]',description)
    flags=random[1] if random else 'QA'
    description=re.sub(r'\[\[LK-[^\]]*\]\]\s*','',description).strip()
    return {'id':'single-exam-google-'+str(value['sourceId']),'title':'Пробний іспит «Домаха DH-1»',
      'description':description,'mode':'exam','durationMinutes':minutes,'passingPercent':passing,
      'published':True,'questionCount':len(out),'maxPoints':sum(q['maxPoints'] for q in out),
      'randomizeQuestions':'Q' in flags,'randomizeAnswers':'A' in flags,'questions':out}
def quote(s):return "'"+str(s).replace("'","''")+"'"
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('source');p.add_argument('group_id');p.add_argument('output');a=p.parse_args()
    for f in [a.source,a.output]:
        if not pathlib.Path(f).resolve().is_relative_to(ROOT/'.private'):raise SystemExit('Private paths only')
    if not re.fullmatch('[A-Za-z0-9_-]{1,80}',a.group_id):raise SystemExit('Invalid group identifier')
    source=prepare(json.loads(pathlib.Path(a.source).read_text()));raw=json.dumps(source,ensure_ascii=False,separators=(',',':'));digest=hashlib.sha256(raw.encode()).hexdigest()
    sql="begin;\ndo $guard$ begin if exists(select 1 from litakova_pilot.attempts where status='active') then raise exception 'An existing exam is active; do not switch its assessment';end if;end $guard$;\n"
    sql+='insert into litakova_pilot.tests(id,source) values('+quote(source['id'])+','+quote(raw)+"::jsonb) on conflict(id) do nothing;\n"
    sql+="do $verify$ begin if not exists(select 1 from litakova_pilot.tests where id="+quote(source['id'])+' and source='+quote(raw)+"::jsonb) then raise exception 'An existing exam differs; not overwritten';end if;end $verify$;\n"
    sql+='update litakova_pilot.settings set assessment_test_id='+quote(source['id'])+',assessment_group_id='+quote(a.group_id)+";\ncommit;\n"
    dest=pathlib.Path(a.output);dest.write_text(sql);dest.chmod(0o600)
    dest.with_suffix('.canonical.json').write_text(json.dumps(source,ensure_ascii=False,indent=2)+'\n')
    print(json.dumps({'questions':len(source['questions']),'maxPoints':source['maxPoints'],'minutes':source['durationMinutes'],'passingPercent':source['passingPercent'],'randomizedQuestions':source['randomizeQuestions'],'randomizedAnswers':source['randomizeAnswers'],'sourceSha256':digest}))
