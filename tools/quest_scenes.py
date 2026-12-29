"""Scenariusze dla godot/tools/quest_scenes.gd: quest_scenes.py BAZA sceny.json"""
import json,glob,os,sys
W=sys.argv.pop(1)+'/world/'
first={};cells={}
for f in glob.glob(W+'cells/**/*.json',recursive=True):
    c=json.load(open(f)); n=c.get('name') or c.get('region') or ''
    for r in c.get('refs',[]): first.setdefault(r['base'].lower(),{'key':c['key'],'name':n,'pos':r['godot']['origin']})
    if c.get('refs'): cells.setdefault(n.lower(),{'key':c['key'],'name':n,'pos':next((r['godot']['origin'] for r in c['refs'] if r['base'].lower() in ('northmarker',) ),c['refs'][0]['godot']['origin'])})
S=json.load(open(W+'records/script.json')); obj={}
for n in('activator','npc','creature','container','misc'):
    for k,v in json.load(open(W+'records/'+n+'.json')).items():
        if v.get('script'): obj.setdefault(v['script'].lower(),k.lower())
at=lambda b:first[b.lower()]
o=lambda s:obj[s]
Q=[]
def add(n,*s): Q.append({'name':n,'steps':list(s)})
for x in('amulet','ring'):
    s='fasteddie'+x; q='ht_eddie'+x
    add(q,['journal',q,50],['start',s],['days',8],['wait',1],['expect',q,70])
b=o('stalloopscript'); add('bm_earth',['go',at(b)],['journal','bm_earth',10],['near',b,200],['wait',1],['expect','bm_earth',20],['cmd','set "%s".stalloop to 8'%b],['wait',1],['expect','bm_earth',50])
b=o('tr_weathmachine'); add('tr_showpower',['go',at(b)],['journal','tr_showpower',90],['cmd','set "act_dwe_lever_a".state to 1'],['cmd','set "act_dwe_lever_b".state to 0'],['cmd','set "act_dwe_lever_c".state to 0'],['cmd','set "%s".crankReset to 1'%b],['wait',1],['expect','tr_showpower',95])
T=['drathas nerus','melur savil','alam merys']
D=at('dilborn')
for n,k,q,v in(('dilborn_oba',['thrud','dilborn'],'ms_barbarianbookc',1),('dilborn_140',['thrud'],'ms_barbarianbook',140),('dilborn_150',['dilborn'],'ms_barbarianbook',150),('dilborn_160',[],'ms_barbarianbook',160)):
    add(n,['go',D],['journal','ms_barbarianbook',50],*([['cmd','player->PlaceAtPC thrud 1 200 1'],['wait',1]] if 'thrud' in k else []),*[['kill',x] for x in k+T],['wait',6],['expect',q,v])
add('hh_twinlamps1',['go',at('j_saddha')],['journal','hh_twinlamps1',50],['cmd','"j_saddha"->Enable'],['cmd','"j_saddha"->AiFollow player 0 0 0 0'],['wait',2],['lead','j_saddha',at('galyn arvel')],['bring','j_saddha','galyn arvel'],['near','j_saddha',100],['wait',6],['expect','hh_twinlamps1',70])
v=o('devalfollow'); add('hr_koalcave',['go',at(v)],['journal','hr_koalcave',50],['cmd','"%s"->AiFollow player 0 0 0 0'%v],['wait',2],['lead',v,cells['koal cave']],['wait',6],['expect','hr_koalcave',70])
add('da_sheogorath_60',['go',at('netch_giant_unique')],['journal','da_sheogorath',10],['cmd','player->AddItem "%s" 1'%next(k for k,x in json.load(open(W+'records/weapon.json')).items() if (x.get('script')or'').lower()=='da_forkscript')],['equip',next(k for k,x in json.load(open(W+'records/weapon.json')).items() if (x.get('script')or'').lower()=='da_forkscript').lower()],['kill','netch_giant_unique'],['wait',8],['expect','da_sheogorath',60])
a=o('colonyapronia'); add('co_3b',['go',at(a)],['journal','co_3',40],['cmd','"%s"->Enable'%a],['cmd','"%s"->AiFollow player 0 0 0 0'%a],['wait',2],['lead',a,at('falco galenus')],['bring',a,'falco galenus'],['wait',2],['expect','co_3b',20])
u=o('colonyunel'); add('co_10',['go',at(u)],['journal','co_10',60],['cmd','"%s"->Enable'%u],['cmd','"%s"->AiFollow player 0 0 0 0'%u],['wait',2],['lead',u,at('act_ex_colony_root_4')],['bring',u,'act_ex_colony_root_4'],['wait',2],['expect','co_10',70])
N=['audmund','bryngrim','ormvard','alfbrand','valgeir']
add('co_13a',['go',at('ormvard')],['journal','co_13a',20],['start','colonynordequip'],['cmd','set "ormvard".ormvardequip to 1'],*[['cmd','set "%s".%sequip to 1'%(x,x)] for x in N if x!='ormvard'],['wait',1],['expect','co_13a',25],['journal','co_13a',30],*[['cmd','"%s"->Enable'%x] for x in N],['wait',1],*[['kill',x] for x in N],['wait',8],['expect','co_13a',40])
add('ms_adulterer',['go',at('taren andoren')],['journal','ms_adulterer',10],['wait',2],['shadow','taren andoren',700,400,'ms_adulterer',30],['expect','ms_adulterer',30])
add('eb_bone_50',['go',at('com_chest_02_jeanne_u')],['journal','eb_bone',20],['near','jeanne',60],['wait',1],['bring','jeanne','com_chest_02_jeanne_u'],['near','com_chest_02_jeanne_u',60],['wait',12],['expect','eb_bone',50])
H=at('heart_akulakhan')
W3=['wraithguard','sunder','keening']
add('c3_destroydagoth',['journal','c3_destroydagoth',10],['go',at(o('azuraend'))],['wait',2],['go',H],*[['cmd','player->AddItem "%s" 1'%x] for x in W3],['equip','wraithguard'],['equip','sunder'],['hit','heart_akulakhan',2],
    ['equip','keening'],['hit','heart_akulakhan',6],['wait',30],['global','heartdestroyed',1],['near',o('dagothdoordetector'),100],['wait',3],['expect','c3_destroydagoth',20],
    ['go',at(o('azuraend'))],['wait',2],['near',o('azuraend'),100],*[y for _ in range(12) for y in (['wait',12],['locals',o('azuraend')])],['expect','c3_destroydagoth',50])
b=o('sotha_alma'); add('tr_sothasil',['go',at(b)],['journal','tr_sothasil',50],['cmd','set "in_sotha_sil00".state to 1'],['near',b,60],*[y for _ in range(20) for y in (['wait',12],['locals',b])],['expect','tr_sothasil',70],['kill',b],['wait',10],['expect','tr_sothasil',100])
json.dump(Q,open(sys.argv[1],'w')); print(len(Q),{q['name']:q['steps'][0][1].get('name') if q['steps'][0][0]=='go' else '' for q in Q})
