#!/usr/bin/env python3
"""Prepare a private, additive account copy. Never reads or writes Google itself.

Input and output paths are restricted to .private/. No real data belongs in Git.
The generated transaction preserves existing rows, passwords and vault keys;
an incompatible existing ID/login aborts instead of overwriting another user.
"""
import argparse,base64,datetime,hashlib,json,pathlib,re
from zoneinfo import ZoneInfo
ROOT=pathlib.Path(__file__).resolve().parents[1]
def norm(value):return str(value).strip().lower()
def credential(value,size):
    text=str(value)
    if text.startswith('b64:'):text=text[4:]
    data=base64.b64decode(text,validate=True)
    if len(data)!=size:raise ValueError('Invalid verifier length')
    return base64.b64encode(data).decode()
def created_at(value,tz):
    if isinstance(value,(int,float)):
        local=datetime.datetime(1899,12,30)+datetime.timedelta(days=value)
        return local.replace(tzinfo=ZoneInfo(tz)).astimezone(datetime.timezone.utc).isoformat(timespec='milliseconds')
    if not isinstance(value,str) or not value:raise ValueError('Missing source creation time')
    return datetime.datetime.fromisoformat(value.replace('Z','+00:00')).astimezone(datetime.timezone.utc).isoformat(timespec='milliseconds')
def prepare(source):
    groups={};users=[];seen=set();ids=set();wrapped=0
    for row in source['groups']:
        k=norm(row['name'])
        if k in groups:raise ValueError('Duplicate source group')
        if not re.fullmatch(r'[A-Za-z0-9_-]{1,55}',str(row['id'])):raise ValueError('Invalid source group ID')
        groups[k]={'id':'google-group-'+str(row['id']),'name':row['name'],'revision':max(1,int(row.get('revision') or 1)),'archived':row.get('archived') is True}
    used={}
    for row in source['cadets']:
        if row['role']!='cadet':raise ValueError('Only cadet accounts are authorized')
        if not re.fullmatch(r'[A-Za-z0-9_-]{1,55}',str(row['id'])):raise ValueError('Invalid source cadet ID')
        if not 3<=len(row['username'])<=80 or row['username']!=row['username'].strip():raise ValueError('Invalid username')
        key=norm(row['username'])
        if key in seen or row['id'] in ids:raise ValueError('Duplicate source identity')
        seen.add(key);ids.add(row['id'])
        group=groups.get(norm(row['groupName']))
        if group is None:raise ValueError('A source cadet group is missing')
        # Archival requires the full group-management port; do not silently
        # convert an archived group to an available group during an account copy.
        if group['archived']:raise ValueError('Archived group requires an explicit import policy')
        if not isinstance(row['active'],bool):raise ValueError('Invalid activity state')
        used[group['id']]=group
        wrapped+=int(row['passwordHash'].startswith('b64:') or row['passwordSalt'].startswith('b64:'))
        users.append({'id':'google-cadet-'+str(row['id']),'username':row['username'],'full_name':row['fullName'],
         'role':'cadet','group_id':group['id'],'password_hash':credential(row['passwordHash'],32),
         'password_salt':credential(row['passwordSalt'],16),'active':row['active'],
         'created_at':created_at(row['createdAt'],source['timeZone'])})
    if not users:raise ValueError('No cadets to import')
    return {'groups':list(used.values()),'users':users,'wrappedCredentials':wrapped}
def quote(value):return "'"+str(value).replace("'","''")+"'"
def build_sql(data):
    payload=quote(json.dumps(data,ensure_ascii=False))+'::jsonb'
    return """begin;
create temporary table cadet_copy_payload(data jsonb) on commit drop;
insert into cadet_copy_payload values ("""+payload+""");
do $copy$
declare g jsonb; u jsonb; old_g litakova_pilot.groups; old_u litakova_pilot.users;
begin
 for g in select * from jsonb_array_elements((select data->'groups' from cadet_copy_payload)) loop
  select * into old_g from litakova_pilot.groups where id=g->>'id';
  if old_g.id is not null and (old_g.name is distinct from g->>'name' or old_g.revision is distinct from (g->>'revision')::integer) then raise exception 'Existing imported group differs; nothing overwritten';end if;
  if exists(select 1 from litakova_pilot.groups where lower(btrim(name))=lower(btrim(g->>'name')) and id<>g->>'id') then raise exception 'Group name conflict; nothing overwritten';end if;
  insert into litakova_pilot.groups(id,name,revision) values(g->>'id',g->>'name',(g->>'revision')::integer) on conflict(id) do nothing;
 end loop;
 for u in select * from jsonb_array_elements((select data->'users' from cadet_copy_payload)) loop
  select * into old_u from litakova_pilot.users where id=u->>'id';
  if old_u.id is not null and (old_u.role<>'cadet' or old_u.username is distinct from u->>'username' or old_u.full_name is distinct from u->>'full_name' or old_u.group_id is distinct from u->>'group_id' or old_u.password_hash is distinct from u->>'password_hash' or old_u.password_salt is distinct from u->>'password_salt' or old_u.active is distinct from (u->>'active')::boolean) then raise exception 'Existing imported account differs; nothing overwritten';end if;
  if exists(select 1 from litakova_pilot.users where lower(btrim(username))=lower(btrim(u->>'username')) and id<>u->>'id') then raise exception 'Username conflict; nothing overwritten';end if;
  insert into litakova_pilot.users(id,username,full_name,role,group_id,password_hash,password_salt,active,created_at)
   values(u->>'id',u->>'username',u->>'full_name','cadet',u->>'group_id',u->>'password_hash',u->>'password_salt',(u->>'active')::boolean,(u->>'created_at')::timestamptz)
   on conflict(id) do nothing;
 end loop;
end $copy$;
commit;
select count(*) as imported_cadet_count from litakova_pilot.users where id like 'google-cadet-%';
"""
if __name__=='__main__':
    parser=argparse.ArgumentParser();parser.add_argument('source');parser.add_argument('output');args=parser.parse_args()
    for value in [args.source,args.output]:
        if not pathlib.Path(value).resolve().is_relative_to((ROOT/'.private').resolve()):raise SystemExit('Use only private paths')
    source=json.loads(pathlib.Path(args.source).read_text());data=prepare(source)
    dest=pathlib.Path(args.output);dest.write_text(build_sql(data));dest.chmod(0o600)
    canonical=dest.with_suffix('.canonical.json');canonical.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n');canonical.chmod(0o600)
    print(json.dumps({'cadets':len(data['users']),'groups':len(data['groups']),'active':sum(u['active'] for u in data['users']),'storageWrappersNormalized':data['wrappedCredentials'],'plaintextPasswordsRead':False}))
