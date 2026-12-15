# Audyt portu OpenMWGodot względem OpenMW 0.51 (etap 10, 2026-11-28)

Zakres: wszystkie podsystemy z `INWENTARYZACJA-OPENMW.md`, przejrzane na kodzie portu (`godot/scripts`)
i źródłach OpenMW 0.51 (`apps/openmw`, `files/shaders`, `files/data/scripts/omw`). Dla każdej luki: co
przeniesiono od razu z kodu OpenMW, co czeka na weryfikację przez moduł MCP (OpenMW RLF), a co jest pracą na
kolejne części. Bez modów, bez etapu 11.

Statusy jak w inwentaryzacji: **Zweryfikowane** (porównanie z OpenMW), **Zaimplementowane** (wg kodu OpenMW,
z testem, bez porównania), **Częściowo zgodne** (znane różnice), **Brakujące**.

## 1. Przeniesione od razu (z kodu OpenMW, z testami)

| Zmiana | Źródło OpenMW | Test | Commit |
|---|---|---|---|
| OnDeath, zdjęcie efektów magicznych, koniec przywołań i licznik śmierci (GetDeadCount) dopiero po końcu animacji śmierci; stan „w trakcie śmierci” w zapisie | Actors::update → notifyDied (isAnimPlaying) | test_death_anim (12), test_combat, test_magic | `Etap 10: OnDeath …` |
| Księżyce Masser i Secunda: ruch, fazy, mieszanie cienia, alfa (arytmetyka float jak C++), rysowanie w niebie (maska w kolorze nieba, faza dodawana, alfa × Glare_View, pod chmurami) | MoonModel (weather.cpp), Moon/MoonUpdater (skyutil.cpp), paintMoon (sky.frag) | test_moons (19; tabela 2448 stanów z kodu OpenMW – 0 różnic), test_moons_render (5) | `Etap 10 cz. 39 …` |
| GetMasserPhase, GetSecundaPhase, TurnMoonRed, TurnMoonWhite (ostatnie 4 funkcje MWScript z wpisem „missing”) | SkyManager::getMasserPhase → Moon::getPhaseInt, setMoonColour, RenderingManager::clear | test_moons | jw. |
| Stan nieba w wydruku trybu zrzutu (dzień, księżyce, kierunek kamery) – do porównań ujęć z OpenMW | – | uruchomienie na RTX 5090 | `Etap 10: stan nieba …` |

Sprawdzone na RTX 5090 (zapis użytkownika, kopia w `.mwgodot-diag`, obraz tylko lokalnie, analiza liczbowa):
dzień 1, 23:00, Masser na wysokości 47° (mieszanie cienia 0,70, alfa 1), oba księżyce z teksturami. W tarczy
brak gwiazd (zasłania je maska), kolor przesunięty ku czerwieni (R 0,23 wobec 0,15 nieba obok, G i B +0,02) –
zgodnie z ciemnoczerwoną teksturą `tx_masser_full`, dodawaną na maskę w kolorze nieba. Shader nieba kompiluje się
na Vulkan (Forward+) bez błędów. Porównania obrazu z OpenMW jeszcze nie ma (punkt 2).

Przy okazji poprawione nieaktualne wpisy inwentaryzacji: śmierć gracza (kamera śmierci i koniec animacji od
cz. 37), więzienie (cz. 11), przerywanie snu (etap 9 cz. 7), Lewitacja (etap 6/10), odbicia wody (cz. 38),
OnDeath; podsumowanie MWScript: 153 zweryfikowane, 17 częściowo, 81 zaimplementowanych, **0 brakujących**.

## 2. Moduł MCP (OpenMW RLF) – stan i co czeka na weryfikację

> **Historyczne (2026-11-28).** Blokada usunięta – po restarcie serwera MCP porównania działają (AI, mechanika,
> rekordy, pływanie, nokaut; wyniki z 2026-12-08 w `RAPORT-ETAP10.md` § 10.3). Stan bieżący: § 5.

**Blokada:** `openmw_capture_start` i `openmw_record_compare_start` kończą się błędem OpenMW
„Authorization required … x11 not available”. Serwer MCP startuje z sesji Wayland bez XAUTHORITY, a capture.py
wymusza `SDL_VIDEODRIVER=x11` (XWayland). Poprawka w projekcie OpenMW RLF (za zgodą użytkownika, bez commita –
w repozytorium są niezacommitowane zmiany launchera użytkownika): `capture.x11_env()` uzupełnia DISPLAY/XAUTHORITY
plikiem autoryzacji sesji (`/run/user/UID/.mutter-Xwaylandauth.*`, `xauth_*`, `gdm/Xauthority`,
`~/.Xauthority`; najnowszy) dla OpenMW i xdotool; nowy test `test_x11_env_finds_xwayland_auth`; cały zestaw
pytest MCP zaliczony. **Wymaga restartu serwera MCP** (ponowne uruchomienie aplikacji Claude).

Po restarcie, w tej kolejności:

| Weryfikacja | Narzędzie MCP | Co rozstrzyga |
|---|---|---|
| Kałuża w komórce (-2,-10), poz. (-10733, -74352): załamanie włączone/wyłączone | `openmw_capture_start` (official-ref), te same ujęcia w porcie trybem zrzutu | czy kałuża „znika” z załamaniem i „kanciastość” brzegu są zgodne z OpenMW (water.frag, wobbly shores) |
| Księżyce: dzień 1, 23:00, kierunek Massera | `openmw_capture_start` (hour=23) | wielkość, jasność i kolor tarczy, chmury na księżycu |
| OnDeath po animacji śmierci | `openmw_mechanics_compare_start` / record_compare (events_death) | powtórzenie porównania sprzed zmiany czasu OnDeath |
| GetMasserPhase/GetSecundaPhase w kolejnych dniach | record_compare (skrypt z fazami) | zgodność dnia (DaysPassed) i godziny zmiany fazy w grze |

## 3. Luki według podsystemów (stan po audycie)

> **Historyczne (2026-11-28).** Większość luk zamknięto później (animacje broni i czarów, pierwsza osoba, efekty
> czarów, opady, odblask słońca, kręgi na wodzie, odbicia, daleki teren, wilkołak) – stan w `ROADMAPA.md`.

### 3.1 Obraz i animacja

| Luka | OpenMW | Port | Ocena przeniesienia |
|---|---|---|---|
| Widok pierwszej osoby z rękami i bronią | NpcAnimation (VM_FirstPerson, modele 1st), CharacterController | sama kamera | duża praca: osobny szkielet 1st, przełączanie modeli części ciała – P1 |
| Animacje broni, ataku i rzucania czarów (górna część ciała) | CharacterController::updateWeaponState, grupy weapon*/spellcast, warstwy (blend masks) | brak (aktorzy i postać gracza – tylko ruch, śmierć) | duża praca: warstwy animacji Godota (AnimationTree, maski kości) – P1 |
| Powalenie (knockdown/knockout) za życia, czas OnKnockout | CharacterController (grupy knockdown, knockout), CreatureStats::setKnockedDown | stan i skutki są, animacji brak; OnKnockout po stałych 2 s | małe, da się wprost z kodu (jak animacje śmierci) – P2 |
| Efekty wizualne czarów (rzucanie, trafienie, pociski czarów, poświata zaklęć) | MagicEffect: Casting/Hit/Area/Bolt Visual, Animation::addEffect, enchantment glow | brak | średnia praca: modele VFX z NIF (cząsteczki już są – mw_controllers) – P1 |
| Pociski (strzały, bełty, broń rzucana) | ProjectileManager | lot i trafienie są (main.gd), model pocisku – do sprawdzenia z OpenMW | weryfikacja MCP (capture) |
| Opady: deszcz, śnieg (cząsteczki), burze popiołu/zarazy (modele), błyskawice | SkyManager (mRainNode, mParticleNode, Weather_*_Particle_Effect), WeatherManager::updateWeatherSounds | dźwięki są, cząsteczek brak | średnia praca, wprost z sky.cpp – P2 |
| Odblask i błysk słońca (sunglare, sun flash, okluzja) | Sun::SunGlare/SunFlash callbacks (skyutil.cpp) | tarcza słońca bez odblasku | małe–średnie (zapytanie okluzji zastąpić próbkowaniem głębi) – P3 |
| Kręgi deszczu na wodzie, plusk, kręgi od aktorów | RipplesSurface, RippleSimulation | brak; opcja Rain Ripple Detail pominięta | średnie – P3 |
| Odbicia: odcinanie siatek statycznych pod wodą, cienie w odbiciu | ClipCullNode, wyłączone cienie w Reflection | teren odcinany, siatki GLB nie; cienie kierunkowe liczone | Godot bez płaszczyzn obcinania – shader siatek z discard jak teren – P3 |
| Kałuże w płaszczyźnie terenu (załamanie, „wobbly shores”) | water.frag | wzór jak OpenMW, różnica wyglądu zgłoszona | czeka na MCP (punkt 2) |
| Daleki teren i obiekty na horyzoncie | Terrain::QuadTreeWorld, ObjectPaging | brak (zasięg komórek) | duża praca – P3 |
| Wygląd wilkołaka (model, nakładka ekranu, pazury) | NpcAnimation werewolf, WerewolfOverlay | mechanika jest, wyglądu brak | średnie – P3 (Bloodmoon) |

### 3.2 Interfejs i ustawienia

| Luka | Port | Ocena |
|---|---|---|
| Zakładka Scripts w oknie opcji (ustawienia skryptów Lua: kamera – view over shoulder, head bobbing, standing preview, move360) | **zrobione** (etap 10, roadmapa 3.4): strony Camera i Controls w GDScript | – |
| Sterowanie z pada w menu (controller menus) | **zrobione** (etap 10, roadmapa 3.5, cz. 1–2c): wszystkie okna, pasek, podpowiedzi pada; mapa przesuwana krzyżakiem i myszą | – |
| Rain Ripple Detail | pominięte | razem z kręgami deszczu |

### 3.3 Mechanika, AI, fizyka (częściowo zgodne)

| Luka | Port | Ocena |
|---|---|---|
| Cast/ExplodeSpell NPC (AiCast) | efekty od razu, bez animacji | razem z animacjami czarów – P2 |
| SetAngle w osiach X/Y | **zrobione** (etap 10, roadmapa 3.2) | – |
| GetCollidingPC/Actor, GetStandingActor, Hurt*Actor | z kolizji Godota (Jolt) zamiast Bullet | świadoma różnica silnika fizyki |
| GetLOS na wysokości 1,5 m | **zrobione** (etap 10, roadmapa 3.3) – oczy z kształtu aktora | – |
| GetDetected – stały zasięg 7168 j. | **zrobione** (etap 10, roadmapa 3.3) – zasięg z ustawień, gracz wśród sąsiadów | – |
| Wampiryzm (głowa wampira), Wilkołactwo (rozmowy, ekwipunek, sen) | częściowo | Bloodmoon/etap mechaniki – P3 |
| Pozycja startowa AiWander względem adjustPosition | otwarta kwestia | weryfikacja MCP (ai_compare) – P2 |

### 3.4 Bez zmian w tym audycie (zgodne lub zweryfikowane wcześniej)

Start gry i menu, kreator postaci, HUD i okna (porównania zrzutami etap 7–10), MWScript (0 brakujących),
magia (137/143 efektów zweryfikowanych), dialogi, handel, rzemiosło, więzienie, odpoczynek, przejścia komórek,
woda (pływanie, wyjście z wody, tonięcie tylko NPC), kamera trzeciej osoby, pogoda i niebo (bez opadów).

## 4. Ograniczenia audytu

* Porównanie obrazu z OpenMW – zablokowane do restartu serwera MCP; księżyce i kałuże sprawdzone liczbowo tylko
  w porcie.
* Wyniki Xvfb/lavapipe w chmurze nie są równoważne testowi na RTX 5090; na RTX sprawdzono kompilację shadera
  nieba i obecność księżyca w ujęciu, nie pełną zgodność obrazu.
* Inwentaryzacja ma jeszcze miejsca opisane ogólnie (np. „Rozmowa, handel … Częściowo zgodne”) – audyt nie
  rozpisywał ich na nowo, tylko poprawił wpisy, których nieaktualność potwierdził kod portu.

## 5. Stabilizacja (2026-12-08)

Szczegóły i liczby: `RAPORT-ETAP10.md` § 10.

* Audyt testów: brak testów przechodzących dopiero po ponowieniu; błędy testów (wyścig w teście blokady
  konwertera, zależność od tempa klatek w sondzie nowej gry, nieaktualne założenia scenariuszy etapów 7–9)
  poprawione warunkami, nie limitami czasu. Otwarte: rzadki brak rozmowy strażnika po napaści (1/4, P2).
* Porównania MCP z OpenMW 0.51 (prawdziwe dane): AI z przestępstwem, mechanika (98 przypadków), rekordy
  (20 029 pól), pływanie (13 faz), nokaut – zgodne.
* Niezgodność znaleziona scenariuszem na danych i kodem combat.cpp / npc.cpp: pociski nie trafiały kształtu kolizji
  aktora, projectileHit bez kilku kroków, brak trafienia krytycznego i mnożnika srebra przeciw wilkołakowi –
  naprawione z testami.
* Nadal bez porównania w działaniu z OpenMW: walka dystansowa i cios krytyczny (brak scenariusza MCP),
  wygląd świata w tym etapie (zrzuty), drzwi i ucieczka NPC na prawdziwych danych, zadania Tribunalu i Bloodmoonu.

## 6. Końcowa weryfikacja P2 (2026-12-08, `RAPORT-ETAP10.md` § 11)

* Walka dystansowa porównana z działającym OpenMW 0.51 (nowy scenariusz MCP `rangedcmp`): 14/14 serii zgodnych
  po poprawkach (broń rzucana, zużycie łuku przy chybieniu w świat, pociski czarów, bez tarcz żywiołów w 0.51).
* Znaleziona i poprawiona niezgodność blokująca rozgrywkę: gracz nie umierał od ciosu, czaru ani SetHealth.
* Strażnik po napaści: pierwotnego przebiegu nie odtworzono dokładnie; mechanizm objawu – ustawienie strażnika
  przez scenariusz w miejscu bez dojścia (poprawione), przy okazji warunek wysokości w AiPursue.
* Scenariusze na danych: pogoda (6/6), śmierć i wczytanie (3/3 po poprawce), ucieczka (3/3), drzwi (3/5),
  fragmenty Tribunalu i Bloodmoonu (z prawdziwymi skryptami i przejściami komórek) – bez porównania z OpenMW.
* Zrzuty OpenMW ↔ Godot (3440×1440, bez przejmowania fokusu): woda, oświetlenie, noc, deszcz, burza, popiół,
  śnieg, wnętrze. Różnice: brak cząstek śniegu i popiołu w porcie (P2, do wyjaśnienia), woda/niebo/gwiazdy
  (kosmetyczne). Księżyce, broń w 1. osobie i efekty czarów – nieporównane.
* Nowe P2 (nieporównane z OpenMW): wędrówka NPC (Teleri Helvi, Seyda Neen) objazdem z siatki nawigacji ~1,9 ×
  promienia AiWander – stage8 „ruch NPC” niezaliczony 2 z 6 przebiegów; NPC nie doszedł przez drzwi na inne piętro
  w 1 z 5 prób (Ald-ruhn).

## 7. Końcowe poprawki zgodności (2026-12-08, `RAPORT-ETAP10.md` § 12)

* Współrzędne testów: walidacja pozycji jak kolizja OpenMW 0.51 przed startem każdego testu (bryła aktora,
  podłoże, teren, kamera osobno); odrzucone pozycje z powodem. W obu silnikach: 22/23 punktów wolnych, ten sam stan
  21/23, przewidywanie zgodne z OpenMW 21/23 (różnice – skryptowe budynki Raven Rock, oznaczone jako niepewne).
* Niebo nocne z kopuły NIF jak SkyManager (zamiast gwiazd proceduralnych) – położenie gwiazd, mgławicy i księżyców
  zgodne na zrzutach; chmury nadal proceduralne (częściowo zgodne).
* Cząsteczki: wypieczone sceny trzymały stare parametry (poprawki nie działały w grze), wiatr 62 × za silny i w złym
  układzie współrzędnych, czworokąt o połowę mniejszy – naprawione; dym, śnieg i popiół na zrzutach jak w OpenMW
  (śnieg rzadszy). Otwarte (P2): mgła zamieci gęstsza przy kamerze (mieszanie mgły w przestrzeni liniowej Godota),
  brak mgły wykładniczej/radialnej, cząsteczki opadów w świecie zamiast wokół kamery.
* Nowe narzędzie MCP `fpcmp`: broń i czary w pierwszej osobie w obu silnikach (zrzuty w klatce klucza, dziennik
  kluczy). Naprawione: łuk niewidoczny w 1. osobie i u NPC, przerwana animacja po strzale (przebudowa postaci po
  zużyciu broni). Otwarte (P2): strzała na cięciwie, czas gotowości magii, położenie efektu rzucania w 1. osobie.
* AiWander: objazdu Teleri Helvi nie odtworzono w porównaniu z OpenMW (w OpenMW też trasa może wyjść poza promień) –
  bez zmian. Drzwi w Ald-ruhn – nieporównane (brak scenariusza MCP).

## 8. Otwarte problemy z § 12.7 (2026-12-09, `RAPORT-ETAP10.md` § 13)

Zamknięte P2: mgła zamieci i tryby mgły (efekt kompozytora jak fog.glsl, mieszanie w gamma), gęstość śniegu
(WrapAroundOperator), strzała na cięciwie (attachArrow + kontrolery modelu broni z WeaponAnimationTime), efekt
rzucania w 1. osobie (animacje ruchu węzłów efektów prowadzone czasem efektu), NPC przez drzwi w Ald-ruhn (nowe
narzędzie MCP `travelcmp` – zachowanie zgodne). Zamknięte P3: chmury z sky_clouds_01.nif, niebo nocne po zmianie
kolejności, punktowe NiGravity, broń rzucana po ostatnim nożu, jasność efektu na siebie. Gotowość magii – kod
i dane zgodne, różnica pomiaru (P3). Testy 120/120 (Xvfb + lavapipe).

## 9. Bezwarunkowe domknięcie niezgodności (2026-12-09, `RAPORT-ETAP10.md` § 14)

Rozwiązane: gotowość magii (błąd narzędzia – klucze wieloliniowe), broń rzucana po ostatnim nożu (pominięcie
przejścia Thrown→H2H) i amunicja, słońce (położenie tarczy, odblask i błysk w gamma), woda (match sunlight to sun,
NaN w pierwszej warstwie fal, mipmapy, bez IBL, ustawienia profilu w MCP), NPC i drzwi (siatka z drzwiami i wodą,
zwalnianie przed celem, klucz NPC na przebudowanym węźle, pułapki i zamki jak CellRef/Door::activate, promień agenta,
łączenie siatek na granicy komórek, gotowość regionu). Scenariusze t1–t5 zgodne z OpenMW. Wykryte i otwarte:
synchronizacja mapy nawigacji świata 25–100 s, jasność ścian/nieba w ujęciach wody, porównanie AiWander (narzędzie
OpenMW zapisuje niepełną listę aktorów) (`test_camera` zależny od czasu – naprawiony w teście). Etapu nie zamykać do ich rozwiązania.


## 10. AiWander, nawigacja świata, oświetlenie jak OpenMW 0.51 (2026-12-14/15, `RAPORT-ETAP10.md` § 15–16)

Rozwiązane: porównanie AiWander (narzędzie – dzielenie długich rekordów; pakiety i promień zgodne), synchronizacja
mapy nawigacji świata (0,9–4,2 s zamiast 33–100 s; siatki zwolnionych komórek usuwane), scenariusz porównania muru
(okno OpenMW przycięte przez menedżer okien – kontrola geometrii w narzędziu, skala po poprawce 1,0000), jasność nieba
(walec atmosfery jak SkyManager, mieszanie z mgłą w gamma), `test_camera` w pełnym przebiegu (timer śmierci w czasie
gry). Nowy model oświetlenia MWLit (gamma, na wierzchołek, jak objects/terrain/groundcover OpenMW 0.51): mur, teren,
kadłub, żagiel w dzień/świt/noc i wnętrze z 28 światłami ≤ 2/255 od OpenMW; GPU bez zmian, wywołań rysowania −27 %;
wdrożony domyślnie dla terenu, roślinności, budowli, wnętrz, świateł i przedmiotów (etap 1). Otwarte: mgła na
dalekich obiektach, niebo nocne +7/255, flicker/pulse świateł, tryb Emissive w konwerterze, MWLit dla postaci
i wyposażenia (etap 2). Etapu nie zamykać do ich rozwiązania.
