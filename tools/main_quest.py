"""Ciągłe przejście głównych wątków: plan dla godot/tools/quest_playthrough.gd.
main_quest.py BAZA plan.json [morrowind|tribunal|bloodmoon] – po kolei wszystko, co robi gracz po utworzeniu postaci (stage9_playthrough.gd), aż do końca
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


def mw(key, name, x, y, z):            # miejsce w świecie z położenia w jednostkach MW
    return {'key': key, 'name': name, 'pos': [x * 0.0142875, z * 0.0142875, -y * 0.0142875]}


def talk(who, *what, cell=None):       # napis – temat, liczba – odpowiedź na pytanie, ['persuade', próg] – perswazja
    P.append(['talk', who, list(what), cell if isinstance(cell, dict) else at(who, cell)])


def take(base, cell=None):             # podniesienie rzeczy leżącej w świecie
    P.append(['take', base, at(base, cell)])


def kill(who, loot=None, cell=None):   # walka; loot – rzecz zabierana z ciała
    P.append(['fight', who, at(who, cell)])
    if loot:
        P.append(['loot', who, loot])


def lead(who, base, cell=None, off=None):    # przejście z towarzyszem do miejsca; off – przesunięcie w jednostkach MW
    r = dict(at(base, cell))
    if off:
        r['pos'] = [r['pos'][0] + off[0] * 0.0142875, r['pos'][1] + off[2] * 0.0142875, r['pos'][2] - off[1] * 0.0142875]
    P.append(['follow', who, r])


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


def until(q, n, secs):                 # czekanie, aż skrypt (mowa, podróż, śmierć) wpisze dziennik
    P.append(['until', q, n, secs])


def use(base, cell=None):              # aktywacja obiektu; okno z pytaniem – pierwszy przycisk
    P.append(['use', base, at(base, cell)])


def morrowind():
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
    P.extend([['equip', 'wraithguard'], ['equip', 'sunder'], ['hit', 'heart_akulakhan', 2], ['equip', 'keening'], ['hit', 'heart_akulakhan', 6]])
    wait(30)
    P.extend([['global', 'heartdestroyed', 1], ['near', scripts['dagothdoordetector'], 100]])
    wait(3); expect('c3_destroydagoth', 20)
    go('azura spirit'); wait(2); P.append(['near', 'azura spirit', 100]); wait(140); expect('c3_destroydagoth', 50)
    save('koniec')


def tribunal():
    # --- Mroczne Bractwo, przeprawa do Mournhold
    P.append(['weapon', ''])               # Keening bez Wraithguarda (zużywa się w walce) zabija gracza
    go('nibani maesa'); P.append(['ambush', 'db_assassin*', 40]); expect('tr_dbattack', 10)
    P.append(['loot', 'db_assassin*', 'ebony dart_db_unique']); wait(2); expect('tr_dbattack', 20)
    talk('apelles matius', 'dark brotherhood', 'the mainland', 'asciene rane'); expect('tr_dbattack', 50)
    talk('asciene rane', 'transport to mournhold', 1); wait(3); expect('tr_dbattack', 60)
    P.append(['incell', 'Mournhold, Royal Palace: Reception Area'])
    talk('diradeni farano', ['persuade', 60], 'dark brotherhood'); expect('tr_dbattack', 100)
    go('active_dbhideout'); P.append(['near', 'active_dbhideout', 100]); wait(2); expect('tr_dbhunt', 1)
    kill('dandras vules', 'bk_dbcontract'); wait(2); expect('tr_dbhunt', 110)
    save('1')
    # --- zadania świątyni
    talk('fedris hler', 'service to our lady', 'matters to discuss', 'new recruits', 'goblin army', 'altmer trainers'); expect('tr_killgoblins', 30)
    kill('armion', 'ebony longsword'); P.append(['weapon', '']); kill('yarnar')
    kill('goblin_warchief1'); kill('goblin_warchief2'); expect('tr_killgoblins', 50)
    talk('fedris hler', 'goblin army'); expect('tr_killgoblins', 100)
    talk('fedris hler', 'service to our lady'); expect('tr_shrinedead', 10)
    talk('gavas drin', 'service to our lady', 'shrine has been corrupted', 'shrine of the dead', 'must be cleansed'); expect('tr_shrinedead', 40)
    P.append(['fightall', 'lich_profane_unique', 5, at('lich_profane_unique')]); expect('tr_shrinedead', 50)
    talk('urvel dulni'); lead('urvel dulni', 'furn_shrinedead_01', off=(130, 290, -170)); P.append(['near', 'urvel dulni', 100]); until('tr_shrinedead', 60, 120)
    P.append(['near', 'urvel dulni', 100]); wait(8); P.append(['here', 'urvel dulni', []]); lead('urvel dulni', 'gavas drin')
    talk('gavas drin', 'shrine of the dead'); expect('tr_shrinedead', 100)
    save('2')
    talk('gavas drin', 'service to our lady'); expect('tr_mazedband', 10)
    talk('fedris hler', 'service to our lady', "barilzar's mazed band"); expect('tr_mazedband', 20)
    go('lich_barilzar'); P.append(['near', 'lich_barilzar', 100]); kill('lich_barilzar', 'mazed_band'); wait(2); expect('tr_mazedband', 70)
    talk('gavas drin', "barilzar's mazed band"); expect('tr_mazedband', 90)
    talk('almalexia', "barilzar's mazed band", 1); expect('tr_mazedband', 100)
    # --- napad fabrykantów, Bamz-Amschend
    P.append(['rest', 26]); go('fabricant_hulkin_attack'); wait(3); expect('tr_mhattack', 10)
    P.append(['fightall', 'fabricant_hulkin_attack', 4, at('fabricant_hulkin_attack')])
    P.append(['fightall', 'fabricant_verm_attack', 4, at('fabricant_verm_attack')]); wait(2); expect('tr_mhattack', 30)
    talk('fedris hler', 'investigate the disturbance'); expect('tr_bamz', 10)
    go('fab_cent_fight_watcher'); P.append(['near', 'fab_cent_fight_watcher', 60]); wait(2); expect('tr_bamz', 50)
    talk('fedris hler', 'investigate the disturbance'); expect('tr_bamz', 100)
    save('3')
    # --- Almalexia: pokaz siły
    talk('almalexia', 'task', 'end of times', 'found dead'); expect('tr_showpower', 30)
    talk('meralyn othan', 'end of times'); talk('eno romari', 'end of times'); expect('tr_showpower', 55)
    talk('eno romari', 'the cleansing'); expect('tr_showpower', 60)
    talk('almalexia', 'end of times', 'beliefs', 'lesson in power', 'karstangz-bcharn', 'ashstorms in mournhold'); expect('tr_showpower', 80)
    use('act_dwe_powerbox00'); wait(2); expect('tr_showpower', 90)
    use('act_dwe_lever_a'); wait(3); expect('tr_showpower', 95)
    talk('almalexia', 'karstangz-bcharn'); expect('tr_showpower', 100)
    talk('almalexia', 'missing hand', 1); expect('tr_missinghand_02', 1)
    talk('salas valor'); kill('salas valor'); expect('tr_missinghand_02', 90)
    talk('almalexia', 'missing hand', 2); expect('tr_missinghand_02', 100)
    save('4')
    # --- pojedynek z Karrodem, Prawdziwy Płomień
    talk('almalexia', 'you are the one', 'reclaim your station', 'twin blades', 'trueflame'); expect('tr_blade', 20)
    talk('barenziah', 'pieces of the blade', 'karrod'); talk('king hlaalu helseth', 'karrod', 'fight my champion'); expect('tr_champion', 20)
    go('ra\'tesh'); wait(2); go('gavas drin'); P.append(['rest', 26]); go('salas valor'); wait(3)
    talk('king hlaalu helseth', 'fight my champion'); expect('tr_champion', 70)
    wait(25); P.append(['fight_until', 'karrod', 'karrodbeaten', at('karrod')]); wait(3)
    talk('king hlaalu helseth', 'fight my champion'); expect('tr_champion', 80)
    talk('king hlaalu helseth', 'recent events', 'learn more about the attacks'); expect('tr_champion', 100)
    talk('karrod', 'pieces of the blade'); expect('tr_blade', 35)
    talk('torasa aram', 'pieces of the blade', 'one piece', 'compensation'); expect('tr_blade', 40)
    take('dagger_fang_unique')
    talk('torasa aram'); wait(2)
    talk('torasa aram', 'dagger of symmachus', 3, 'fang of haynekhtnamet', 3, 'compensation'); expect('tr_blade', 45)
    talk('alds baro', 'dwemer battle shield'); expect('tr_blade', 50)
    talk('yagak gro-gluk', 'craftsmen', 'forge the blade'); expect('tr_blade', 60)
    for _ in range(3):
        P.append(['rest', 24])
    talk('yagak gro-gluk', 'forge the blade', 'talk to a dwemer'); expect('tr_blade', 65)
    talk('dwarven ghost_radac', 'talk to a dwemer', 'add fire'); expect('tr_blade', 75)
    take('pyroil_tar_unique')
    talk('dwarven ghost_radac', 'pyroil tar'); expect('tr_blade', 80)
    talk('almalexia', 'forge the blade'); expect('tr_blade', 100)
    save('5')
    # --- Zegarowe Miasto (przez dziedziniec świątyni gracz przechodził wcześniej – tam skrypt chowa Azurę do końca wątku)
    go('azura spirit_trib'); wait(2)
    talk('almalexia', 'sotha sil', 'man he once was', 'must be stopped', 1); wait(3); expect('tr_sothasil', 20)
    P.append(['incell', 'Sotha Sil, Outer Flooded Halls'])
    use('in_sotha_sil00'); wait(3); expect('tr_sothasil', 50)
    P.append(['near', 'almalexia_warrior', 60]); until('tr_sothasil', 70, 400)
    kill('almalexia_warrior', 'mazed_band_end'); wait(3); expect('tr_sothasil', 100)
    P.append(['equip', 'mazed_band_end']); wait(4); P.append(['incell', 'Mournhold Temple: High Chapel'])
    go('azura spirit_trib'); wait(2); P.append(['near', 'azura spirit_trib', 100]); until('tr_sothasil', 110, 300)
    talk('king hlaalu helseth', 'learn more about the attacks'); expect('tr_champion', 110)
    save('koniec')


def bloodmoon():
    K, T = 'korst wind-eye', 'tharsten heart-fang'
    # --- Fort Frostmoth
    go('basks_in_the_sun'); talk('basks_in_the_sun'); expect('bm_rumors', 100)
    talk('falx carius', 'edgy', 'morale has been low'); expect('bm_morale', 20)
    take('potion_cyro_brandy_01', 'Shishi')
    talk('bm_imperial guard', 'booze', ['any', 6, 9, 8, 7, 5, 1]); talk('bm_imperial guard', 'dry fort'); expect('bm_morale', 40)
    talk('falx carius', 'morale has been low'); expect('bm_morale', 50)
    P.append(['openonly', 'de_p_desk_nuncius', at('de_p_desk_nuncius')]); expect('bm_morale', 80)
    talk('antonius nuncius', 'dry fort', 'shipments stopped arriving', 1); expect('bm_morale', 95)
    talk('falx carius', 'morale has been low', 'weapons being smuggled', 'bit of help'); expect('bm_smugglers', 20)
    talk('gaea artoria', 'assist you', 3); expect('bm_smugglers', 35)
    lead('gaea artoria', 'zeno faustus'); talk('zeno faustus', ['persuade', 90], 'weapons being smuggled'); expect('bm_smugglers', 65)
    lead('gaea artoria', 'active_bm_smugglers'); wait(3); expect('bm_smugglers', 80)
    kill('gualtierus spurius')
    for x in ('mazorn gro-gar', 'mol gro-shat', 'sorian', 'mus roscius'):
        kill(x)
    wait(2); expect('bm_smugglers', 97)
    lead('gaea artoria', 'active_frostattack_unique'); P.append(['near', 'active_frostattack_unique', 100]); wait(3); expect('bm_smugglers', 100)
    P.append(['here', 'gaea artoria', []]); talk('saenus lusius', 'find the captain', 'nord village'); expect('bm_cariusgone', 20)
    save('1')
    # --- Skaalowie: sześć kamieni
    talk('alvring whitebeard'); expect('bm_cariusgone', 30)
    talk(T, 'attack on the imperial fort', 'your business here', 'much to atone for', 'restore the power of the skaal'); expect('bm_stones', 30)
    talk(K, 'restore the power of the skaal', 'ritual of the gifts'); expect('bm_stones', 50)
    use('act_bm_stone_water_01'); wait(2); expect('bm_water', 10)
    go('bm_horker_swim_unique'); wait(2); P.append(['near', 'bm_horker_swim_unique', 100]); wait(2); expect('bm_water', 50)
    take('bm_waterlife_unique1'); wait(2); expect('bm_water', 70)
    use('act_bm_stone_water_01'); wait(2); expect('bm_water', 100)
    use('act_bm_stone_earth_01'); wait(2); expect('bm_earth', 10)
    go('act_bm_pipe_05'); wait(3); expect('bm_earth', 20)
    for x in (2, 3, 1, 3, 1, 3, 2, 1):
        use('act_bm_pipe_0%d' % x); wait(2)
    until('bm_earth', 50, 60)
    use('act_bm_stone_earth_01'); wait(2); expect('bm_earth', 100)
    use('act_bm_stone_beast_01'); wait(2); expect('bm_beasts', 10)
    go('bm_bear_be_unique'); wait(2); P.append(['near', 'bm_bear_be_unique', 200]); wait(2); expect('bm_beasts', 20)
    P.append(['fightall', 'bm_riekling_be_unique*', 5, at('bm_riekling_be_unique1')]); wait(3); expect('bm_beasts', 30)
    P.append(['loot', 'bm_bear_be_unique', 'bm_arrow_riekling_uni']); wait(2); expect('bm_beasts', 40)
    P.append(['heal', 'bm_bear_be_unique', 850]); until('bm_beasts', 50, 20)
    use('act_bm_stone_beast_01'); wait(2); expect('bm_beasts', 100)
    use('act_bm_stone_tree_01'); wait(2); expect('bm_trees', 10)
    go('bm_riekling_st_unique'); wait(2); P.append(['near', 'bm_riekling_st_unique', 200]); wait(1); expect('bm_trees', 20)
    kill('bm_riekling_st_unique', 'bm_seeds_unique'); wait(2); expect('bm_trees', 30)
    go('act_bm_garden_plot_01'); P.append(['near', 'act_bm_garden_plot_01', 100]); wait(4); expect('bm_trees', 40)
    use('act_bm_stone_tree_01'); wait(2); expect('bm_trees', 100)
    use('act_bm_stone_sun_01'); wait(2); expect('bm_sun', 10)
    go('active_bm_penumbra'); P.append(['near', 'active_bm_penumbra', 60]); wait(2); expect('bm_sun', 20)
    P.append(['near', 'active_bm_penumbra2', 60]); wait(2); expect('bm_sun', 30)
    kill('bm_ice_troll_sun', 'ingred_eyeball_unique', 'Solstheim, Halls of Penumbra'); use('bm_ice_wall'); wait(3); expect('bm_sun', 40)
    use('act_bm_stone_sun_01'); wait(2); expect('bm_sun', 100)
    use('act_bm_stone_wind_01'); wait(2); expect('bm_wind', 10)
    use('bm_greedyman'); wait(2); expect('bm_wind', 50)
    use('act_bm_stone_wind_01'); wait(3); expect('bm_wind', 100); expect('bm_stones', 80)
    talk(T, 'restore the power of the skaal'); expect('bm_stones', 100)
    save('2')
    # --- próby Skaalów
    talk(T, 'prove your wisdom', 'investigate a crime'); expect('bm_trial', 20)
    talk('alvring whitebeard', 'engar ice-mane'); talk('risi ice-mane', 'investigate a crime')
    take('bk_bmtrial_unique'); expect('bm_trial', 50)
    talk('risi ice-mane', 'rigmor halfhand'); talk('rigmor halfhand', 'investigate a crime'); expect('bm_trial', 60)
    lead('rigmor halfhand', T); talk(T, 'investigate a crime', 'verdict is yours', 1); expect('bm_trial', 100)
    talk(T); talk(T, 'prove your strength'); expect('bm_draugr', 20)
    P.append(['find', K, {'key': 'ext:-20,23', 'name': 'Solstheim, Lake Fjalding', 'mw': [-158513, 195175, 90]}])
    P.append(['here', K, ['prove your strength', 'aesliip']]); expect('bm_draugr', 50)
    talk('draugr_aesliip', 'my story', 'must act', 'grew old', 'greater purpose', 1); expect('bm_draugr', 70)
    lead('draugr_aesliip', 'atronach_frost_bm'); P.append(['fightall', 'atronach_frost_bm', 10, at('atronach_frost_bm')]); wait(2); expect('bm_draugr', 80)
    P.append(['here', 'draugr_aesliip', []]); wait(3); expect('bm_draugr', 85)
    P.append(['find', K, {'key': 'ext:-20,23', 'name': 'Solstheim, Lake Fjalding', 'mw': [-158513, 195175, 90]}])
    P.append(['here', K, ['aesliip']]); expect('bm_draugr', 100)
    save('3')
    # --- atak wilkołaków
    talk(T); talk('skaal_guard2'); expect('bm_skaalattack', 10)
    go('bm_werewolf_skaal1a3'); wait(3)
    P.append(['fightall', 'bm_werewolf_skaal1*', 7, at('bm_werewolf_skaal1a3')]); until('bm_skaalattack', 20, 20)
    talk('alvring whitebeard'); expect('bm_skaalattack', 25)
    P.append(['fightall', 'bm_werewolf_skaal2a', 2, at('bm_werewolf_skaal2a')]); until('bm_skaalattack', 30, 20)
    talk('alvring whitebeard'); expect('bm_skaalattack', 40)
    V = mw('ext:-20,25', 'Skaal Village', -159017, 212262, 2949)     # po ataku skrypt stawia szamana w wiosce
    talk(K, 'been infected', cell=V); expect('bm_skaalattack', 50)
    P.append(['drink', 'p_cure_common_s']); wait(2)      # zarażenie wilkołactwem leczy zwykła mikstura, póki nie minęły 3 dni
    talk(K, 'been infected', cell=V); expect('bm_skaalattack', 100)
    save('4')
    # --- trzy obrzędy i zamek Karstaaga
    talk(K, 'ristaag', 'totem of claw and fang', cell=V); expect('bm_ceremony1', 20)
    P.append(['open', 'chest_clawfang_unique', 'misc_bm_clawfang_unique', at('chest_clawfang_unique')]); wait(2); expect('bm_ceremony1', 30)
    talk(K, 'totem of claw and fang', cell=V); expect('bm_ceremony1', 100)
    talk(K, 'please the all-maker', 'ristaag', cell=V); expect('bm_bearhunt1', 15)
    P.append(['hour', 22]); talk('rolf long-tooth', 'ristaag', 'ensure our success'); expect('bm_bearhunt1', 25)
    P.append(['escort', 'rolf long-tooth', 'bm_bearhunt1', 30, 240]); P.append(['near', 'sattir the bold', 100]); wait(2); expect('bm_bearhunt1', 40)
    talk('rolf long-tooth'); expect('bm_bearhunt1', 45)
    P.append(['escort', 'rolf long-tooth', 'bm_bearhunt1', 50, 240]); P.append(['near', 'grerid axe-wife', 100]); wait(2); expect('bm_bearhunt1', 55)
    talk('rolf long-tooth'); expect('bm_bearhunt1', 60)
    P.append(['escort', 'rolf long-tooth', 'werewolf_bearhunt', 1, 240])
    P.append(['fightall', 'werewolf_bearhunt', 3, at('rolf long-tooth')]); until('bm_bearhunt1', 70, 20)
    kill('bm_bear_spr_unique', 'bm_bearheart_unique'); wait(2); expect('bm_bearhunt1', 75)
    talk(K, 'ristaag', cell=V); expect('bm_bearhunt1', 100)
    save('5')
    talk(K, 'ominous signs', 'bloodmoon prophecy', 'death of the horkers', 'castle karstaag', cell=V); expect('bm_frostgiant1', 30)
    go('bm_riekling_krish_uniqu'); P.append(['near', 'active_bm_karstaag', 100]); wait(3)
    P.append(['fightall', 'bm_icetroll_fg_uni', 8, at('bm_icetroll_fg_uni')])
    talk('bm_riekling_krish_uniqu', 'death of the horkers', 'my own problems', 'take over', 'get upstairs')
    talk('bm_riekling_krish_uniqu'); expect('bm_frostgiant1', 80)
    talk('bm_riekling_dulk_unique', 'death of the horkers'); expect('bm_frostgiant1', 90)
    talk(K, 'death of the horkers', cell=V); expect('bm_frostgiant1', 100)
    # --- Dzikie Łowy
    talk(K, 'bloodmoon prophecy', 'three signs', "hunter's plan", cell=V); expect('bm_wildhunt', 15)
    P.append(['hour', 22]); P.append(['sleepto', 'Solstheim, Mortrag Glacier: Entry', 10]); until('bm_wildhunt', 20, 60); until('bm_wildhunt', 30, 400)
    save('6')
    talk('falx carius2', 'find our way', 1); expect('bm_wildhunt', 42)
    P.append(['open', 'com_chest_01_hircine', 'key_hircine1', at('com_chest_01_hircine')]); wait(2); expect('bm_wildhunt', 50)
    go('tharsten heart-fang2'); wait(2); talk('tharsten heart-fang2', 'fight through', 2); wait(3)
    kill('tharsten heart-fang2', 'key_hircine2'); wait(2); expect('bm_wildhunt', 70)
    go('bm_frost_giant'); P.append(['near', 'bm_frost_giant', 200]); wait(2); expect('bm_wildhunt', 80)
    kill('bm_frost_giant'); wait(2); expect('bm_wildhunt', 82)
    P.append(['near', 'bm_hircine2', 200]); until('bm_wildhunt', 87, 300)
    P.append(['fight', 'bm_hircine_straspect', at('bm_hircine2')]); wait(2); expect('bm_wildhunt', 92)
    P.append(['loot', 'bm_hircine_straspect', 'key_hircine3'])
    use('bm_mazegate_03'); until('bm_wildhunt', 100, 120)
    save('koniec')


{'morrowind': morrowind, 'bloodmoon': bloodmoon, 'tribunal': tribunal}[sys.argv[3] if len(sys.argv) > 3 else 'morrowind']()
json.dump(P, open(sys.argv[2], 'w'), ensure_ascii=False)
print(len(P), 'kroków')
