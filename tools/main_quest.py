"""Ciągłe przejście głównego wątku Morrowinda: plan dla godot/tools/quest_playthrough.gd.
main_quest.py BAZA plan.json – po kolei wszystko, co robi gracz po utworzeniu postaci (stage9_playthrough.gd), aż do końca
wątku; z danych bazy brane są tylko komórki i położenia. Dziennik zmieniają wyłącznie rozmowy i skrypty gry."""
import glob
import json
import sys

W = sys.argv[1] + '/world/'
first, cells = {}, {}
for f in sorted(glob.glob(W + 'cells/**/*.json', recursive=True)):
    c = json.load(open(f))
    n = c.get('name') or c.get('region') or ''
    for r in c.get('refs', []):
        first.setdefault(r['base'].lower(), []).append({'key': c['key'], 'name': n, 'pos': r['godot']['origin'], 'sid': r['sid']})
    if c.get('refs'):
        cells.setdefault(n.lower(), {'key': c['key'], 'name': n, 'pos': c['refs'][0]['godot']['origin']})


def at(base, cell=None):
    """Miejsce obiektu; cell – komórka, gdy jest ich więcej albo postać została przeniesiona."""
    for r in first.get(base.lower(), []):
        if cell is None or r['name'].lower() == cell.lower():
            return r
    return cells[cell.lower()]

scripts = {}
for n in ('activator', 'misc', 'container', 'npc', 'creature'):
    for k, v in json.load(open(W + 'records/' + n + '.json')).items():
        if v.get('script'):
            scripts.setdefault(v['script'].lower(), k.lower())

P = []


def talk(who, *what, cell=None):       # napis – temat, liczba – odpowiedź na pytanie, ['persuade', próg] – perswazja
    P.append(['talk', who, list(what), at(who, cell)])


def take(base, cell=None):             # podniesienie rzeczy leżącej w świecie
    P.append(['take', base, at(base, cell)])


def kill(who, loot=None, cell=None):   # walka; loot – rzecz zabierana z ciała
    P.append(['fight', who, at(who, cell)])
    if loot:
        P.append(['loot', who, loot])


def lead(who, base, cell=None):        # przejście z towarzyszem do miejsca
    P.append(['follow', who, at(base, cell)])


def go(base, cell=None):
    P.append(['go', at(base, cell)])


def wait(s):
    P.append(['wait', s])


def expect(q, n):
    P.append(['expect', q, n])


def aid(what, *a):
    P.append(['aid', what, *a])


def save(name):
    P.append(['save', name])


CAIUS = 'caius cosades'
# --- informatorzy Caiusa
talk(CAIUS, 'report to caius cosades', 1, 3, 'orders', 'orders', 1); expect('a1_2_antabolisinformant', 1)
talk('hasphat antabolis', 'favor')
take('misc_dwrv_ark_cube00')
talk('hasphat antabolis', 'favor', 'sixth house')
talk(CAIUS, 'orders', 'orders'); expect('a1_4_muzgobinformant', 1)
save('1')
talk('sharn gra-muzgob', 'errand')
take('misc_skull_llevule')
talk('sharn gra-muzgob', 'errand', 'nerevarine cult')
aid('character')                       # dalej gra wymaga poziomu 3 i 6: postać na 10. poziomie z wyćwiczonymi umiejętnościami
talk(CAIUS, 'orders', 'orders'); expect('a1_v_vivecinformants', 1)
talk('addhiranirr', 'census and excise agent')
talk('duvianus platorius', 'addhiranirr', 1)
talk('addhiranirr', 'sixth house cult'); expect('a1_6_addhiranirrinformant', 45)
talk('huleeya', "friend's bookstore", 'troublesome fools')
for x in ('ethys savil', 'favel gobor', 'urven davor'):
    talk(x, ['persuade', 65], 'filthy lizard')
talk('huleeya', 'travel together', 1)
lead('huleeya', "jobasha", "Vivec, Jobasha's Rare Books")
wait(5); expect('a1_7huleeyainformant', 20)
P.append(['here', 'huleeya', ['nerevarine cult']]); expect('a1_7huleeyainformant', 50)
talk('mehra milo'); wait(20)
P.append(['here', 'mehra milo', ['progress of truth', 'nerevarine cult']]); expect('a1_10_mehramilo', 50)
take('bk_progressoftruth', 'Vivec, Hall of Justice Secret Library')
talk(CAIUS, 'orders'); expect('a1_v_vivecinformants', 50)
P.append(['rest', 26])
talk(CAIUS, 'orders'); expect('a1_11_zainsubaniinformant', 1)
take('bk_ashland_hymns', 'Vivec, Hlaalu Records')
talk('hassour zainsubani', 'business', ['any', 1], 'thoughtful gift', 'ashlanders'); expect('a1_11_zainsubaniinformant', 50)
talk(CAIUS, 'orders', 1, 2, 3); expect('a2_1_meetsulmatuul', 1)
save('2')
# --- Urshilaku, Szósty Dom, corprus
talk('zabamund', 'nerevarine prophecies', 4)
talk('sul-matuul', 'initiation rite', 'urshilaku burial caverns')
kill('wraith_sul_senipul', 'bonebiter_bow_unique')
talk('sul-matuul', 'initiation rite')
talk('nibani maesa', 'nerevarine prophecies', ['any', 1], 'pass the test'); expect('a2_1_meetsulmatuul', 60)
talk(CAIUS, 'orders', 1, 3); expect('a2_2_6thhouse', 5)
go('dagoth gares'); wait(3)
P.append(['here', 'dagoth gares', []])
kill('dagoth gares'); wait(6); expect('a2_2_6thhouse', 50)
talk(CAIUS, 'orders', 1, 2); expect('a2_3_corpruscure', 1)
talk('divayth fyr', 1, 'corprus disease', 1, 3)
talk('yagrum bagarn', 'dwemer boots')
talk('divayth fyr', 'potion', 1, 4, 5); expect('a2_3_corpruscure', 50)
talk(CAIUS, 'orders'); expect('a2_4_milogone', 1)
save('3')
# --- zaginione proroctwa
take('bk_notetoamaya')
talk('alvela saram', 'visit anyone', 1)
talk('crulius pontanian', 'essential supplies')
talk('mehra milo', 'divine intervention scrolls', 1, cell='Ministry of Truth, Holding Cells')
talk('gilvas barelo', 'lost prophecies', 1); expect('a2_4_milogone', 50)
talk('nibani maesa', 'lost prophecies'); expect('a2_6_incarnate', 1)
P.append(['rest', 50])
talk('nibani maesa', 'my judgement', 1, 2, 'third trial')
talk('sul-matuul', 'third trial', 1, 2)
take('misc_goblet_dagoth'); take('ingred_corprus_weepings_01', "Kogoruhn, Dome of Pollock's Eve"); take('shadow_shield')
talk('sul-matuul', 'third trial', 1, 2); expect('a2_6_incarnate', 15)
save('4')
talk('sakiran', 'eye of the needle', 'teeth of the wind', 'skin of the pearl')
talk('nibani maesa', 'third trial', 'the star is the key', 'the dream is the door')
take('moon_and_star'); wait(8); expect('a2_6_incarnate', 50)
talk('nibani maesa', 'seven trials', 'fourth trial', 'fifth trial', 'nerevarine'); expect('a2_6_incarnate', 66)
save('5')
# --- Nerevarine czterech plemion
talk('sul-matuul', 'counsel of sul-matuul', 1, 'need', 'curse of dagoth ur', 'false gods', 'duty', 'urshilaku nerevarine')
expect('b1_unifyurshilaku', 50)
talk('kausi', 'nerevarine')
talk('sinnammu mirpal', 'nerevarine', 2, 'safe place', 'make it safe', 'accompany you', 'cross the water', 'accompany you', 1)
lead('sinnammu mirpal', 'active_dae_sheogorath_ad'); wait(12); expect('b2_ahemmusasafe', 40)
P.append(['here', 'sinnammu mirpal', ['name you nerevarine']]); expect('b2_ahemmusasafe', 50)
talk('kaushad', 'nerevarine', 2, 5); expect('b3_zainabbride', 5)
C = 'Vivec, St. Olms Tailors and Dyers Hall'
kill('calvario')
talk('kaushad', 'nerevarine', 3); expect('b3_zainabbride', 22)
talk('sonummu zabamat', 'counsel')
aid('gold', 6000)
talk('savile imayn', 'something special')
take('exquisite_shirt_01', C); take('exquisite_skirt_01', C); take('exquisite_shoes_01', C)
talk('savile imayn', 'something special')
take('potion_t_bug_musk_01', 'Shishi')
talk('savile imayn', 'something special', ['any', 6, 5, 4, 7, 2]); expect('b3_zainabbride', 40)
talk('falura llervu', 'falura llervu', ['any', 1], 'some presents', 'travel together', ['any', 5, 3]); expect('b3_zainabbride', 45)
lead('falura llervu', 'kaushad'); wait(6); expect('b3_zainabbride', 47)
talk('kaushad', 'telvanni bride'); expect('b3_zainabbride', 50)
save('6')
talk('manirai', 'nerevarine prophecies', 1)
kill('ulath-pal', 'war_axe_airan_ammu'); kill('ahaz', 'heart_of_fire'); kill('ashu-ahhe'); kill('ranabi', 'robe_of_erur_dan')
talk('manirai', 'nerevarine prophecies'); expect('b4_killwarlovers', 10)
talk('han-ammu', 'want to be ashkhan', 1, 'want to be ashkhan', 1, 'want to be ashkhan', 1, 'name you nerevarine')
expect('b4_killwarlovers', 50); wait(2); expect('b8_all_nerevarine', 50)
save('7')
# --- hortator trzech rodów
talk('athyn sarethi', 'redoran hortator', 2); expect('hr_rescuesarethi', 10)
talk('varvur sarethi', 'travel together', 1)
lead('varvur sarethi', 'athyn sarethi'); wait(6); expect('hr_rescuesarethi', 70)
talk('athyn sarethi', 'redoran hortator', ['any', 2]); expect('b5_sarethihort', 50)
for x in ('miner arobar', 'garisa llethri', 'brara morvayn', 'hlaren ramoran'):
    talk(x, 'redoran hortator', ['any', 2, 3])
talk('bolvyn venim', 'redoran hortator'); expect('b5_venimhort', 30)
go('vivec, arena pit', 'Vivec, Arena Pit'); wait(2)     # skrypt pierścienia pod areną przenosi tu Bolvyna i zaczyna walkę
P.append(['present', 'bolvyn venim']); P.append(['fight', 'bolvyn venim', cells['vivec, arena pit']]); wait(3); expect('b5_venimhort', 50)
talk('athyn sarethi', 'redoran hortator', 3); expect('b5_redoranhort', 50)
P.append(['open', 'chest_small_dren', 'bk_drenblackmail', at('chest_small_dren')])
talk('orvas dren druglord', 'hlaalu hortator', ['any', 4, 2]); expect('b6_drenhortator', 50)
talk('velanda omani', 'hlaalu hortator'); talk('nevena ules', 'hlaalu hortator')
talk('dram bero', 'hlaalu hortator', 2); talk('yngling half-troll', 'hlaalu hortator', 4, 1)
talk('crassius curio', 'hlaalu hortator', 8, ['any', 1, 7], ['any', 3]); expect('b6_hlaaluhort', 50)
save('8')
talk('aryon', 'telvanni hortator', 2)
talk('dratha', ['persuade', 85], 'telvanni hortator', ['any', 1], ['any', 4])
talk('neloth', ['persuade', 75], 'telvanni hortator'); expect('b7_nelothhort', 50)
talk('therana', ['persuade', 85], 'telvanni hortator', ['any', 5, 2]); expect('b7_theranahort', 50)
kill('gothren')
talk('aryon', 'telvanni hortator', cell=None); wait(1)   # pierwsze pytanie uruchamia liczenie głosów (skrypt)
talk('aryon', 'telvanni hortator'); expect('b7_telvannihort', 70)
wait(2); expect('b8_all_hortator', 50)
save('9')
# --- Vivec, narzędzia Kagrenaka, Dagoth Ur
talk('danso indules', 'meet the archcanon'); expect('b8_meetvivec', 5)
talk('tholer saryoni', "temple's doctrine", 3, 4); expect('b8_meetvivec', 30)
talk('vivec_god', 'business', 1, 2, 5, 8, 'defeat dagoth ur', ['any', 1]); expect('b8_meetvivec', 50)
kill('dagoth vemyn', 'sunder'); wait(2); expect('c0_act_c', 15)
kill('dagoth odros'); take('keening')
save('10')
go('azura spirit'); wait(2)
talk('dagoth_ur_1', 'parting words', ['any', 1], ['any', 2], 'final questions', 6, ['any', 7, 2], ['any', 2, 11], ['any', 11, 3], ['any', 3, 12], ['any', 12], ['any', 17]); expect('c3_destroydagoth', 5)
kill('dagoth_ur_1')
go('heart_akulakhan')
P += [['equip', 'wraithguard'], ['equip', 'sunder'], ['hit', 'heart_akulakhan', 2], ['equip', 'keening'], ['hit', 'heart_akulakhan', 6]]
wait(30)
P += [['global', 'heartdestroyed', 1], ['near', scripts['dagothdoordetector'], 100]]
wait(3); expect('c3_destroydagoth', 20)
go('azura spirit'); wait(2); P.append(['near', 'azura spirit', 100]); wait(140); expect('c3_destroydagoth', 50)
save('koniec')
json.dump(P, open(sys.argv[2], 'w'), ensure_ascii=False)
print(len(P), 'kroków')
