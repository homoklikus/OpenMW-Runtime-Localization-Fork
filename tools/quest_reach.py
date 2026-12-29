"""Czy z działających kroków (wyniki quest_steps/quest_scripts/quest_scenes) da się dojść do końca każdego zadania.
quest_reach.py BAZA plan.json [wynik_rozmów.json] [niesprawdzone.json]"""
import os, sys
import json,os,collections,re
b=sys.argv.pop(1)+'/world/records/'
D=json.load(open(b+'dialogue.json'))['dialogues']; S=json.load(open(b+'script.json'))
D={k.lower():v for k,v in (D.items() if isinstance(D,dict) else ((x['id'],x) for x in D))}
def calls(n,out):
    if isinstance(n,list):
        if len(n)>=4 and n[0]=='call' and isinstance(n[2],str): out.append(n)
        for x in n: calls(x,out)
    return out
J={k:v for k,v in D.items() if v['type']=='journal'}

import glob,sys
W=os.path.dirname(b[:-1])
R=lambda n:{k.lower():v for k,v in json.load(open(b+n+'.json')).items()}
npc,crea,cont,levi,levc=R('npc'),R('creature'),R('container'),R('leveleditem'),R('leveledcreature')
placed=set()
for f in glob.glob(W+'/cells/**/*.json',recursive=True):
    for r in json.load(open(f)).get('refs',[]): placed.add(r['base'].lower())
allcalls=[]
for s in S.values(): calls(s['body'],allcalls)
for d in D.values():
    for i in d['infos']: calls(i.get('result_body') or [],allcalls)
spawn=set()
for c in allcalls:
    if c[2].lower() in('additem','placeatpc','placeitem','placeitemcell','placeatme','addtolevitem','addtolevcreature'):
        for a in c[3]:
            if a[0]=='str': spawn.add(a[1].lower())
def ex(i,seen):
    if i in seen: return
    seen.add(i)
    for t in(levi,levc,npc,crea,cont):
        if i in t:
            for k,v in t[i].items():
                if isinstance(v,list):
                    for e in v:
                        for y in (e.values() if isinstance(e,dict) else e if isinstance(e,list) else []):
                            if isinstance(y,str): ex(y.lower(),seen)
have=set()
for i in placed|spawn: ex(i,have)
A=collections.defaultdict(lambda:{0})
op={'==':lambda a,b:a==b,'!=':lambda a,b:a!=b,'>':lambda a,b:a>b,'>=':lambda a,b:a>=b,'<':lambda a,b:a<b,'<=':lambda a,b:a<=b}
P=json.load(open(sys.argv[1])); setters=[]
info={(t,i['id']):i for t,d in D.items() for i in d['infos']}
good=None
if len(sys.argv)>2: good={(x['t'],x['id']) for x in json.load(open(sys.argv[2]))['steps'] if x.get('ok')}
for g in P['groups']:
    for s in g['steps']:
        k=(s['t'],s['options'][0]['chain'][-1])
        if good is not None and k not in good: continue
        alts=[[c for iid in o['chain'] for c in info[(s['t'],iid)].get('conditions',[])] for o in s['options']]
        for q,n in (s['sets'] or [[c[3][0][1].lower(),int(c[3][1][1])] for c in calls(info[k]['result_body'],[]) if c[2].lower() in('journal','setjournalindex')]): setters.append((q,n,alts,'d:%s:%s'%k))
BAD=set(map(tuple,json.load(open(sys.argv[3])))) if len(sys.argv)>3 else set()
for s in P['scripts']:
    if (s['script'],s['q'],int(s['n'])) in BAD: continue
    cs=[{'func':{'getjournalindex':'journal','getdeadcount':'dead','getitemcount':'item'}.get(c['name'],'x') if c['ref'] in('','player') else 'x','name':str(c['args'][0]) if c['args'] else '','cmp':c['op'],'value':c['v']} for c in s['conds']]
    setters.append((s['q'],s['n'],[cs],'s:'+s['script']))
def okc(cs):
    G=collections.defaultdict(list)
    for c in cs: G[(c['func'],(c.get('name')or'').lower())].append(c)
    for (f,n),l in G.items():
        if f=='journal':
            if not any(all(op[c['cmp']](v,c['value']) for c in l) for v in A[n]): return 'journal '+n+str([(c['cmp'],c['value']) for c in l])
        elif f in('item','dead'):
            if not all(op[c['cmp']](0,c['value']) for c in l) and n not in have: return f+' '+n
    return ''
ch=True
while ch:
    ch=False
    for q,n,alts,_ in setters:
        if n not in A[q] and any(not okc(a) for a in alts): A[q].add(n); ch=True
bad=[];tot=0
for q,d in D.items():
    if d['type']!='journal': continue
    fin=[i['disposition'] for i in d['infos'] if i.get('quest')=='finished']
    tot+=bool(fin)
    if fin and not any(n in A[q] for n in fin): bad.append((q,fin))
print('zadań z zakończeniem',tot,'nieosiągalne',len(bad))
for q,fin in bad:
    print('##',q,'koniec',sorted(fin),'osiągalne',sorted(A[q]))
    for s in setters:
        if s[0]==q and s[1] in fin: print('    ',s[1],s[3],okc(s[2][0]))
dead=[(s[0],s[1],s[3],okc(s[2][0])) for s in setters if all(okc(a) for a in s[2])]
print('kroki o niespełnialnych warunkach',len(dead)); [print('   ',x) for x in dead]
