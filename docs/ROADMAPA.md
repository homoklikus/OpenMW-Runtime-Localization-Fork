# Roadmapa portu OpenMWGodot (stan: 2026-12-26, etap 10 – zamknięty; etap 11: 11A i 11B – zamknięte, 11C – czeka na duże mody; audyt 2026-12 – części 1 i 2 zrobione; OpenMW 0.52: etapy A, B, C i końcowa stabilizacja – zrobione)

Podstawa: `AUDYT-ETAP10.md`, `INWENTARYZACJA-OPENMW.md`. Zasada każdego kroku: przeniesienie z kodu OpenMW 0.51,
test w `tools/run_tests.sh`, weryfikacja przez moduł MCP (OpenMW RLF) tam, gdzie da się porównać z OpenMW,
na koniec sprawdzenie na RTX 5090 użytkownika. Mody i etap 11 – dopiero po zamknięciu etapu 10.

Priorytety: **P1** – widoczne w każdej sesji gry, **P2** – częste, **P3** – rzadkie lub kosmetyczne.

## 0. Odblokowanie weryfikacji – **zrobione** (MCP uruchamia OpenMW; kałuże: przyczyną był poziom wody 0 zamiast −1 j.)

1. Restart serwera MCP openmw-rlf (poprawka `capture.x11_env()` – autoryzacja XWayland). *Użytkownik.*
2. Ujęcia porównawcze OpenMW ↔ port: kałuża (-2,-10) z załamaniem i bez, księżyce (dzień 1, 23:00).
3. Powtórzenie porównań mechaniki po zmianie czasu OnDeath (events_death) i faz księżyców (record_compare).
4. Decyzja o kałuży na podstawie zrzutów: zostawić (zgodne z water.frag) albo poprawić shader.

## 1. Etap 10 – domknięcie (P1/P2)

| # | Zadanie | Źródło OpenMW | Weryfikacja | Prio |
|---|---|---|---|---|
| 1.1 | Animacja pływania w trzeciej osobie – **zrobione** po porównaniu liczbowym z OpenMW (MCP swimcmp: grupy, tempo, prędkość, poziom pływania, obrót): swimturn*/turn*, ruch w bok × 0,75, ruch z animacji, poziom pływania z wymiarów renderowania, skala rasy NPC, NPC z grupami swim* | CharacterController, Actor::getCurrentSpeed, Npc::adjustScale | test_swim_move, swimcmp (RTX) | P1 |
| 1.2 | ~~Powalenie za życia: grupy knockdown/knockout~~ – **zrobione** (test_knockdown); nokaut porównany z OpenMW na prawdziwych danych (scenariusz MCP rlf_knock / knockcmp: czas trwania 7,67 s ↔ 7,80 s, odnowa kondycji 3,299 ↔ 3,301 j./s) | CharacterController, CreatureStats | test_knockdown, mechanics_compare | P2 |
| 1.3 | ~~Warstwy animacji górnej części ciała~~ – **zrobione** (`mw_anim_layers.gd`, test_anim_layers); zostaje sprawdzenie na RTX z bronią (1.4) | Animation::play (blend masks, priorytety grup) | test_anim_layers, RTX | P1 |
| 1.4 | Animacje broni: dobycie/schowanie, ataki (chop/slash/thrust, łuk, kusza, rzut), blok – **gracz i NPC wręcz zrobione** (sprawdzone na RTX); blok tarczą, odrzut, strzały NPC i ataki stworzeń zrobione (test_block, test_npc_weapon_anim); także stworzenia dwunożne z bronią; walka sprawdzona na RTX – **zrobione** | updateWeaponState, weapontype.hpp | test_weapon_anim, test_player_weapon_anim, MCP capture | P1 |
| 1.5 | Rzucanie czarów: spellcast (self/touch/target) – **zrobione**: gracz, NPC w walce i AiCast (Cast/ExplodeSpell ze skryptów: pakiet AI z animacją, rzut bez many i bez losowania, bez animacji – rzut od razu) | CharacterController, AiCast | test_player_weapon_anim, test_npc_weapon_anim, test_ai_cast, mechanics_compare | P1 |
| 1.6 | Widok pierwszej osoby z rękami i bronią – **zrobione** (sprawdzone na RTX), z osobnym FOV 1st ([Camera] first person field of view) i głębią przed resztą sceny (DepthClearCallback → Z_CLIP_SCALE) | NpcAnimation | test_first_person, render_first_person, RTX, MCP capture | P1 |
| 1.7 | Efekty wizualne czarów: Casting/Hit/Area/Bolt Visual, poświata zaklęć broni i ubrań – **efekty czarów i poświata zaklęć zrobione** (test_spell_vfx, test_glow; efekty czarów sprawdzone na RTX); także przywołania, pułapka dusz i odbicie; pociski broni mają modele, poświatę i orientację – **zrobione** | MagicEffect, Animation::addEffect, enchantedGlow | MCP capture | P1 |
| 1.8 | Opady: deszcz i śnieg (cząsteczki), burze popiołu/zarazy, błyskawice – **zrobione** (test_precip, test_thunder; deszcz porównany na RTX z OpenMW) | SkyManager, Weather_*_Particle_Effect, Thunder | test_weather, MCP capture | P2 |

## 2. Obraz – dopracowanie (P2/P3)

| # | Zadanie | Źródło | Prio |
|---|---|---|---|
| 2.1 | Odblask i błysk słońca (sunglare, sun flash) z zasłanianiem – **zrobione** (zasłanianie promieniami w kierunkach maski tarczy zamiast zapytania okluzji; przy okazji tarcza słońca w rozmiarze CelestialBody i × Glare_View) | Sun::SunGlareCallback, SunFlashCallback | P3 |
| 2.2 | Kręgi deszczu i od aktorów na wodzie, plusk; opcja Rain Ripple Detail – **zrobione** dla wody z shaderem (symulacja fal RipplesSurface, rain_ripples.glsl, trafienia pocisków w wodę, DefaultLand/DefaultLandWater); woda prosta – cząsteczki ripple00–03 (RippleSimulation bez RipplesSurface) **zrobione** | RipplesSurface, RippleSimulation | P3 |
| 2.3 | Odbicia: odcinanie siatek statycznych pod wodą (discard jak teren), bez cieni w kamerze odbicia – **zrobione**: słońce bez cieni w odbiciu; siatki statyczne całkiem pod wodą poza odbiciem (częściowo zanurzone – całe, Godot bez płaszczyzny odcięcia dla StandardMaterial3D) | ClipCullNode, Reflection | P3 |
| 2.4 | Wygląd wilkołaka: model, nakładka ekranu, pazury – **zrobione**: skóra wilkołaka 3. i 1. osoby (pazury) z jej kształtami i animacjami, głowa i włosy WerewolfHead/WerewolfHair, rebuild przy przemianie (gracz i NPC), nakładka i General_Werewolf_FOV w 1. osobie, WolfEquip/WolfSwing/WolfRun (test_werewolf; na danych gracza sprawdzone liczbowo --wolf-diag) | NpcAnimation (werewolf), WerewolfOverlay | P3 |
| 2.5 | Daleki teren i obiekty na horyzoncie – **zrobione**: teren (MWDistantLand: wybór kawałków jak QuadTreeWorld, zszywanie lodFlags, wspólna paleta, woda; ustawienie distant_terrain, domyślnie wyłączone jak w OpenMW; test_distant_land, render_distant_land) i obiekty (MWObjectPaging jak ObjectPaging, wspólne MultiMesh; test_object_paging); na RTX pokrycie sprawdzone liczbowo; wydajność z obiektami (~40–50 FPS przy 1500 m) – do optymalizacji na końcu | QuadTreeWorld, ObjectPaging | P3 |

## 3. Mechanika i interfejs (P2/P3)

| # | Zadanie | Prio |
|---|---|---|
| 3.1 | Pozycja startowa AiWander względem adjustPosition – **zrobione**: własny AiReactionTimer wędrówki (deviate), start w pierwszym reactionTimeActions, w klatce adjustPosition sprzed postawienia (test_wander_start; OpenMW: ryba z odradzania nad wodą płynie w górę jak w porcie) | P2 |
| 3.2 | SetAngle w osiach X/Y – **zrobione**: osie x/y/z w odwróconej kolejności obrotu węzła (jak SetAngle oryginału), u/v/w – zwykłej; kolejność do ponownego wczytania; aktor: X ±90°, węzeł tylko wokół Z; gracz: X – pochylenie kamery (test_set_angle) | P3 |
| 3.3 | GetLOS z wysokości oczu aktora, GetDetected z [Game] actors processing range – **zrobione**: oczy = środek kształtu kolizji + 0,9 × połowa wysokości (także AI: powitania, walka, świadkowie), zasięg GetDetected z ustawień, gracz wśród sąsiadów (test_los) | P3 |
| 3.4 | Zakładka Scripts w opcjach: ustawienia omw/camera (view over shoulder, head bobbing, standing preview, move360) jako GDScript – **zrobione**: strony Camera (wszystkie ustawienia third_person/head_bobbing/move360/first_person_auto_switch/camera.lua) i Controls (alwaysRun, toggleSneak, smoothControllerMovement z mSpeedFactor), magazyn player_storage.json, kolizje obiektów NC/NCC (ignoreNC; dotąd blokowały aktorów) (test_script_settings) | P3 |
| 3.5 | Menu kontrolera (controller menus) dla pada – **część 1 zrobiona**: ustawienia [GUI] controller menus / trigger press / release, aktywne okno i przełączanie okien spustami, pasek podpowiedzi z ikonami wg typu pada, kursor pada wg okna; okna: pytanie, okno z przyciskami, ilość, menu główne, odpoczynek, książka/zwój, awans, zapis/wczytanie, opcje (test_controller_menus). **Część 2a zrobiona:** tryb menu – mapa, ekwipunek, magia, statystyki (zakładki, okno aktywne na cały ekran), pojemnik, towarzysz, handel (fokus siatki przedmiotów, kategorie L1/R1, X – upuść / weź wszystko / oferta). **Część 2b zrobiona:** rozmowa (tematy, „Żegnaj”, odpowiedzi), perswazja, dziennik (strony, indeks tematów, listy tematów i zadań), szybkie klawisze (z przypisaniem i wyborem magii), usługi (podróż, trening, zaklęcia, naprawa u kupca). **Część 2c zrobiona:** kreator postaci (rasa, klasa, znak, podsumowanie, okna klas), alchemia (lista filtrów, ilość L1/R1), zaklinanie i tworzenie czarów (dwie kolumny efektów, okno edycji efektu z suwakami, wybór atrybutu/umiejętności), naprawa i ładowanie narzędziem (ItemChargeView), wybór przedmiotu (ItemSelectionDialog), podpowiedzi pada ([GUI] controller tooltips, R3) (test_controller_craft). **Zrobione** (z przesuwaniem mapy okolicy i świata – przeciąganie, krzyżak) | P3 |
| 3.6 | Wampiryzm (głowa wampira), wilkołactwo (rozmowy, ekwipunek, sen) – **zrobione**: odmowy aktywacji NPC, stworzeń (także zwłok), pojemników, przedmiotów, książek i aktywatorów z dźwiękami Wolf*, sWerewolfPopup w nazwie NPC (pełna pomoc – „(imię)”), obciążenie 0, fWereWolfRunMult i brak kroków przy biegu bez broni, ikona tx_werewolf_hand, ShowRestMenu z łóżkiem (sleepInBed: wilkołak, wrogowie, cudze łóżko OT_SleepingInOwnedBed; z łóżkiem sen także w powietrzu i w komórce NoSleep), przebudowa wyglądu przy zmianie wampiryzmu (test_werewolf_rules) | P3 |

## 3a. Stan 2026-12-18 (RAPORT-ETAP10 § 18–19)

Bufor sceny w wartościach gamma jak OpenMW, efekty rzucania w 1. osobie (kamera, cząsteczki lokalne, skala
GrowFade, czas życia), podgląd postaci z oświetleniem CharacterPreview – **zrobione** i porównane na RTX 5090 (§ 18).
§ 19: płynne przejścia animacji (smooth animation transitions) i priorytet podstawy jak getIdlePriority – ręce
1. osoby i blok zgodne z OpenMW; stan początkowy cząsteczek z NIF (kula dłoni od pierwszej klatki); gwiazdy
próbkowane bezpośrednio (liczba jak w OpenMW, sekwencja migotania stabilna); renderer Compatibility (teren, mgła);
okno zrzutu; chowanie broni po nożu i gotowość magii potwierdzone; 12-min sesja na RTX bez błędów, pamięć stabilna
po pierwszym przejściu miast – **zrobione**.
Pozycje otwarte z § 19 zamknięte w § 20 (poniżej).

## 3b. Domknięcie etapu 10 (2026-12-18, RAPORT-ETAP10 § 20) – **zrobione**

* Księżyce z profilem `official-ref-ini`: średnica Massera 372 px wobec 367 px w OpenMW (+1,4 %).
* 55 modeli efektów wypieczonych ponownie (`tools/bake_session.tscn`), 0 różnic sceny ↔ GLB.
* Gwiazdy: różnica liczby z chmur i progu detekcji; sekwencja 30 klatek – 99 % gwiazd stabilnych.
* Compatibility: przyczyna – niewzajemne przybliżenia sRGB w shaderach gles3 Godota; `mw_display()` – noc MAD
  6,43 → 0,96.
* Wydajność wczytywania (RTX): pierwsza seria 11,8 → 2,2 s, Balmora 13,0 → 1,1 s, wnętrza do 6,1 → ≤ 0,21 s,
  najniższe FPS sesji 2 → 24; przyczyny: ponowne parsowanie animacji przy każdym NPC, budowa bibliotek animacji,
  kawałki dalekich obiektów, nawigacja (serie, jeden wypiek naraz), spirala kroków fizyki (kroki jak
  calculateStepConfig OpenMW), rekordy JSON przy pierwszym użyciu; wczytywanie w tle (pierścień, drzwi).
* Zgodność konfiguracji: porównania obrazu, fpcmp, AI i podróży z ustawieniami profilu OpenMW przebiegu; przy
  okazji naprawiony zasięg trawy (odcięcie na kępę jak groundcover.vert).
* Pełna regresja 137/137 (chmura), pytest MCP 85/85, sesja 6 min na RTX bez błędów.


## 4. Zamknięcie etapu 10

1. Pełny `tools/run_tests.sh` (chmura, Xvfb + lavapipe) i testy na RTX 5090 użytkownika.
2. Porównania MCP dla wszystkich pozycji „Zaimplementowane” z punktów 1–3, które da się porównać. **AI (3.1) zrobione**
   na prawdziwych danych: port przez scenę `tools/ai_compare.tscn` na RTX; różnica „aktorzy poza zasięgiem
   przetwarzania się ruszają” znaleziona i naprawiona (zasięg przetwarzania aktorów jak Actors::update).
   **Nokaut (1.2) zrobiony** nowym scenariuszem MCP `rlf_knock` (knockcmp.py, bez restartu serwera – żądanie
   w `Raporty/mcp/knock/pending`). Punkty 3.2–3.6 (SetAngle, GetLOS/GetDetected, ustawienia skryptów kamery, pad,
   wilkołak) – API Lua OpenMW 0.51 nie daje dostępu do potrzebnych danych (wykrycie, wykonanie MWScript,
   przemiana w wilkołaka, wejście pada w menu), więc nie da się ich porównać automatycznie.
3. Aktualizacja `INWENTARYZACJA-OPENMW.md` i raportu etapu; dopiero potem decyzja o etapie 11 (mody).
4. **Stabilizacja (2026-12-08, `RAPORT-ETAP10.md` § 10)**: audyt testów, scenariusze na prawdziwych danych,
   porównania MCP (AI, mechanika, rekordy, pływanie, nokaut – zgodne), pomiary RTX 5090, naprawa pocisków
   i projectileHit/Npc::hit. Do zamknięcia etapu zostają: porównanie walki dystansowej z OpenMW (nowy scenariusz
   MCP), rzadki brak rozmowy strażnika po napaści (P2), scenariusze drzwi/ucieczki NPC i zadań dodatków na danych.
5. **Końcowa weryfikacja P2 (2026-12-08, `RAPORT-ETAP10.md` § 11)**: walka dystansowa zgodna z OpenMW (14/14),
   strażnik – przyczyna w scenariuszu, scenariusze drzwi/ucieczki/pogody/śmierci/dodatków wykonane, poprawki
   (śmierć gracza, broń rzucana, pociski czarów, AiPursue, TGM), zrzuty OpenMW ↔ Godot (woda, oświetlenie, noc,
   opady, wnętrze). Do zamknięcia etapu zostaje: brak cząstek śniegu i popiołu na obrazie portu (P2) oraz tryb
   zrzutu z bronią w 1. osobie i czarem w narzędziu MCP (porównanie broni i efektów czarów; księżyce w kadrze).
6. **Końcowe poprawki zgodności (2026-12-08, `RAPORT-ETAP10.md` § 12)**: walidacja pozycji testów jak kolizja
   OpenMW (koniec „postaci w modelu”), niebo nocne z NIF i księżyce zgodne na zrzutach, cząsteczki (wypieczone
   sceny, wiatr, rozmiar) – dym/śnieg/popiół na obrazie, nowe narzędzie MCP `fpcmp` (broń i czary w 1. osobie;
   łuk i przerwana animacja po strzale naprawione). Otwarte P2: mgła zamieci i tryby mgły, gęstość śniegu (opady
   wokół kamery), strzała na cięciwie, gotowość magii, efekt rzucania w 1. osobie, drzwi NPC w Ald-ruhn.
7. **Otwarte problemy etapu 10 (2026-12-09, `RAPORT-ETAP10.md` § 13)**: mgła jak fog.glsl w gamma (tryby
   wykładniczy, radialny, sky blending), śnieg wokół kamery, strzała na cięciwie i kontrolery modelu broni, animacje
   efektów czarów, chmury z kopuły sky_clouds_01, punktowe NiGravity, broń rzucana po ostatnim nożu, porównanie
   AiTravel przez drzwi (`travelcmp`, zgodne). Pozostaje P3: gotowość magii (pomiar), słońce przy zachmurzeniu.

8. **Bezwarunkowe domknięcie niezgodności (2026-12-09, `RAPORT-ETAP10.md` § 14)**: gotowość magii (narzędzie),
   broń rzucana i amunicja, słońce i woda jak profil OpenMW, NPC i drzwi (siatka z drzwiami i wodą, granice
   komórek, zwalnianie, klucze, zamki i pułapki). Otwarte przed zamknięciem etapu: czas synchronizacji mapy
   nawigacji świata, jasność ścian/nieba w ujęciach wody, porównanie AiWander.

9. **AiWander, nawigacja świata, oświetlenie (2026-12-14/15, `RAPORT-ETAP10.md` § 15–16)**: AiWander zgodny,
   synchronizacja siatki świata w sekundach, scenariusz muru (kontrola geometrii ujęć), niebo (walec atmosfery),
   `test_camera`, model oświetlenia MWLit zgodny z OpenMW 0.51 – etap 1 wdrożenia (teren, roślinność, budowle,
   wnętrza, światła, przedmioty). Pozostałe pozycje oświetlenia zamknięte w pkt 11.

10. **Migracja na Godot 4.8-stable (2026-12-15, `RAPORT-MIGRACJA-GODOT-4.8.md`)**: osobny etap techniczny bez nowych
    funkcji; 4.8 wersją bazową (launcher, `run_tests.sh`, profil MCP `openmwgodot`), porównania z 4.7.2 przez profil
    `openmwgodot-47`, powrót: tag `godot-4.7.2-baza`. Przy walidacji usunięte: wyczerpywanie puli zadań Jolt przez
    wypieki nawigacji, brak „Bounding Box” w danych syntetycznych, niestabilny `test_gamepad` na 4.8. Dalej: domknięcie
    oświetlenia i pozostałych prac etapu 10 (pkt 9).

11. **Domknięcie oświetlenia (2026-12-17, `RAPORT-ETAP10.md` § 17)**: mgła fog.glsl na obiektach przezroczystych,
    kolory gry bez dekodowania sRGB (niebo i mgła nocą = OpenMW), migotanie i pulsowanie świateł (LightController),
    OffDefault, tryby kolorów wierzchołków w konwerterze, MWLit etap 2 (postacie, wyposażenie, stworzenia), woda
    w gamma (noc: MAD 4,43 → 0,92). Następna pozycja etapu 10: efekt rzucania w 1. osobie przy kamerze poziomej
    (§ 17.9).

12. **Domknięcie etapu 10 (2026-12-18, `RAPORT-ETAP10.md` § 18–20)** – etap zamknięty.

## 1a. Etap 11 – obsługa modów (od 2026-12-18, `RAPORT-ETAP11.md`)

Zrobione (część 1): audyt (§ 1); pliki zawartości jak `ESMStore`/`EsmLoader` (DELE, Ignored, dialog między plikami,
brak/zła kolejność masterów i nieznane rekordy przerywają konwersję, walidacja, klucze), BSA TES4; warianty
pluginów, jawna kolejność ładowania i sortowanie zależności w launcherze, mody wielofolderowe; świat profilu jako
nakładka i dźwięki z bazy (profil z małym modem: 161 s / 261 MB → 17 s / 30 MB); dodatkowe źródła animacji;
MWScript – skrypt z błędem kompilacji niewykonany, operatory porównania jak `Compiler::Scanner`; pytanie
Yes/Copy/No przy brakujących plikach zawartości (obiekty zachowane – zasada 2.4); zasoby bazy w profilu z modami
(animacje NPC, tekstury, dźwięki – błąd); kroki fizyki bez spowalniania czasu symulacji (sprawdzone też na RTX 5090);
testy na prawdziwych modach z GitHuba (MIT).

Zrobione (część 11A, domknięcie – raport § 13): weryfikacja eksportu świata bazy v26 (kopia, 2887 komórek, 0 różnic),
porównanie rekordów z OpenMW z modem (2078 rekordów, 0 różnic), blokada modów z Lua/MWSE/MGE XE (zgoda tylko jawna),
konwersja przyrostowa na pełnej bazie (instalacja moda 20,8 s, aktualizacja, usunięcie, kolejność, czyszczenie
nakładki), zapisy przy wyłączeniu/włączeniu moda, duże syntetyczne zestawy modów.

Otwarte:
1. Patch for Purists, Tamriel Data + TR_Mainland – po uzyskaniu archiwów. *Użytkownik.*
2. Restart serwera MCP openmw-rlf (profil `official-ref-mta` – teraz porównanie przez czasową podmianę cfg). *Użytkownik.*
3. ~~`animations/animation-config.yaml` z modów~~ – zrobione w 11B (RAPORT-ETAP11 § 15.7; krzywe
   AnimBlendController zamiast liniowego przenikania – § 16.6).

## 1b. Etap 11B – Lua zgodne z API OpenMW 0.51 (od 2026-12-18, `RAPORT-ETAP11.md` § 14)

Kierunek: rdzeń Lua OpenMW (`components/lua`: LuaState z piaskownicą, ScriptsContainer, openmw.util, openmw.async,
serializacja, storage) i skrypty `files/data/scripts/omw` używane bez przepisywania, w GDExtension `mw_lua`
(sol3 i LuaJIT jak w OpenMW); powiązania silnika (`apps/openmw/mwlua`: core, world, types, self, nearby, ui, input)
przenoszone plik po pliku na warstwę mostu do stanu gry portu. MWSE i MGE XE – nie.

Zrobione (2026-12-20, § 15): budowa z przypiętymi zależnościami z czystego klonu (`tools/build_mw_lua.sh`),
tabela zgodności (`docs/LUA-API-ZGODNOSC.md`), most C++/Lua/GDScript (kontenery globalne, lokalne i gracza,
zdarzenia, opóźnione akcje, zapis), openmw.core/world/types/self/nearby w zakresie Dynamic Morag Tong Armor i
testów, porównanie z OpenMW 0.51 (`tools/lua_compare.py` – MTA zgodny), odblokowanie zweryfikowanych modów
(`lua_verified.json`), limit instrukcji skuteczny też w kodzie JIT, pomiary wydajności, animation-config.yaml.

Zrobione (2026-12-21, § 16): `world.pause` jak Engine::frame, 8 wbudowanych skryptów OpenMW (lista dozwolonych,
28 zablokowanych z powodem), storage/l10n (ICU)/markup/vfs/input/ui/ambient/core.stats/Actor.stats, skrypty MENU,
I.Settings, I.UI, I.SkillProgression, kamera i animacje (bez trybu statycznego, kolejki i VFX), krzywe
AnimBlendController, cykl życia (MWScript, zapis, śmierć, teleport, komórki, obiekty), limit instrukcji na
kosztownych skryptach, porównania api11b i pcp (zgodne, ze zrzutami okna PCP), 7 błędów portu znalezionych
porównaniem PCP.

Zrobione (2026-12-21, druga tura, § 17): zawieszanie procesów przy zamykaniu na RTX 5090 – wyścig wątku
„Wayland Events” w Godocie 4.8 (diagnoza gdb), wybudzenie sygnałem z rozszerzenia mw_lua (50/50 czystych zamknięć),
okna testów na Wayland (XWayland dławi niewidoczne okna); zwalnianie elementów UI Lua przy zamykaniu (16 tys.
wycieków z PCP → 0); kontrolowane środowisko audio (OpenAL „wave” / AudioEffectRecord) i porównanie dźwięku
ambient – zgodne; PCP z teksturami, oknami i komunikatami porównany i **odblokowany** (`lua_verified.json`);
music.lua/actor.lua/settings.lua zamiast playlist GDScript, MusicType jak SoundManager; I.AI (`ai.lua`);
`openmw.debug`; `nearby.castRay`/`COLLISION_TYPE` (porównane); wiele modów naraz (komunikacja, zapis, izolacja
błędów – porównane); 12 wbudowanych skryptów włączonych, 24 zablokowane z powodem.

Zrobione (2026-12-21, trzecia tura, § 18): obejście Waylanda wydzielone do `mw_platform` (Linux/4.8/Wayland,
przypięcie biblioteki, wolny sygnał RT; pusty projekt bez rozszerzeń: 5/60 zawieszeń bez obejścia, 0/60 z nim)
i zgłoszenie błędu dla Godota (`docs/GODOT-ZGLOSZENIE-WAYLAND-EXIT.md`); rejestr podziału mechanik
(`godot/mwlua/mechanics.json`, `lua_owns`, test pojedynczego wykonania); aktywacja, użycie przedmiotów,
przestępstwa i konsola przez oryginalne skrypty Lua (19 wbudowanych włączonych); nawigacja `nearby`
(częściowo); ~130 symboli `types`/`core` (brak 1312 → 1181); porównania activation i actortypes.

Zrobione (2026-12-21/22, § 19): bloki funkcjonalne – A: kamera z `camera/*.lua`, `self.controls`, sterowanie
myszą/klawiaturą/padem z wbudowanych skryptów; B: kolejka animacji, VFX, I.Combat, actorcontroller/globalcontroller;
C: `castRenderingRay`, nawigacja z rozmiarami aktorów i kosztami, `openmw.content` i LOAD (`esmfallbacks`),
`cellhandlers`, identyfikatory obiektów w formacie RefNum; D: `openmw.postprocessing` (.omwfx na kompozytorze),
`createRecord`, `core.dialogue`, wszystkie pola rekordów i rekordy core, zaklęcia i działające czary aktora,
zadania i dziennik, MWScript z Lua, pozostałe funkcje `types`; 36 wbudowanych skryptów włączonych (żaden
zablokowany); brak 844 → 118 symboli, porównania z OpenMW: controls, combat, world, constants, records, spells,
journal, types_d – zgodne.

Zrobione (2026-12-22, § 19.4 część 2, druga tura): `core.weather` (pogody jako stan gry portu, wiatr
`calculateWindSpeed`, `idlestorm`, dźwięki pogody z Fallback), pełny blok `omw` postprocessingu i przeładowanie
technik, szkice NPC/stworzeń z nowym aktorem w świecie, towary uzupełniane kupca, teleport obiektów między
komórkami (Lua i PositionCell), `debug.reloadLua`, touchpad kontrolera, fastForwardAi i czas efektów przy
odpoczynku, StartScript z celem; przegląd „częściowych” porównaniem
`partials`. Brak 118 → 0, częściowe 207 → 123; porównania weather, drafts, partials – zgodne.

Zrobione (2026-12-22, § 19.4 część 2, trzecia tura, i część 3): statystyki NPC/stworzeń z Lua w mechanice portu
(porównanie `npcstats`), AI i reputacja domyślne jak OpenMW, `getCurrentSpeed`, ścieżki obrazów przez VFS
(`correctResourcePath`), `activeSpells.add` z flagami i składnikami, czasy animacji w pliku KF, rodzaj kolizji
kamery, `castNavigationRay` jak `dtNavMeshQuery::raycast` (porównany), tryby `debug.toggleRenderMode` NavMesh /
ActorsPaths / RecastMesh. Częściowe 123 → 0 (zgodne 1447, zaimplementowane 575, oryginał 172 z 2194).

Zrobione (2026-12-22, § 19.5): porównania z OpenMW 0.51 dla symboli dotąd tylko „zaimplementowanych” – camera,
coreapi, localapi, content (LOAD), menu (MENU), reload, inputev (xdotool) – i poprawki wykrytych błędów: kolejność
rekordów jak w ESMStore (eksport świata 31), `input.setControlSwitch`, animacje NPC w `openmw.animation`, zapis
z `openmw.menu`, własne efekty magiczne z `openmw.content`, komórki poza sceną, stan przedmiotów przy przenoszeniu,
`nearby.findPath` jak Detour. Zaimplementowane bez porównania 575 → 18 (touchpad kontrolera, rekordy ESM4).

## 1c. Etap 11C – mody na danych gry i wydajność (od 2026-12-22, `RAPORT-ETAP11.md` § 20)

1. ~~Mody z GitHuba na danych gry~~ – Wayfinder, Off the Clock ×3, Custom Skill Caps, Skill Multiplier ×2: zgodne
   z OpenMW 0.51 i odblokowane.
2. ~~Duże mody (Patch for Purists, Tamriel Data, Tamriel Rebuilt)~~ – konwersja, porównania z OpenMW i objazd 140 komórek
   (`RAPORT-ETAP11.md` § 21). Zostaje: wydajność największych miast (Narsis, ok. 230 aktorów: ok. 15 klatek/s), Passwall
   i skrypty twierdz bez osobnego porównania, porównanie obrazu modeli z mapą otoczenia z OpenMW.
3. ~~Wydajność~~ – skrypty i interfejs Lua, animacje NPC, nawigacja, przejścia między komórkami (83–168 ms) i shadery
   przy pierwszym uruchomieniu (§ 20.5). Otwarta: pojedyncza klatka 544 ms przy pustej pamięci shaderów.

## 1e. OpenMW 0.52 (`RAPORT-OPENMW-0.52.md`)

* **A. API Lua i wbudowane skrypty – zrobione** (2026-12-26).
* **B. Walka, AI, pociski, magia – zrobione** (2026-12-26); `API_REVISION` = 167.
* **C. Obraz i ustawienia – zrobione** (2026-12-26).
* **Końcowa stabilizacja – zrobiona** (2026-12-26): własne atrybuty i umiejętności, kolidery cząstek, miękkie cząstki,
  41 kolejnych ustawień, odświeżone modele, zgodność zapisów, skrypty MWScript tłumaczone na GDScript.
* **Domknięcie stabilizacji – zrobione** (2026-12-26): klasyfikacja 482 ustawień i okna `[Windows]`, pomiar wobec OpenMW 0.52.0
  (port 2,7–4,1× wolniejszy), klatka krótsza o 10–24 %, sprawdzone tłumaczenie MWScript, usunięty wyciek warstw animacji.

## 1f. Etap 12 – natywna optymalizacja (`RAPORT-ETAP12.md`) – **zrobiony** (2026-12-27)

* AI, ruch, nawigacja, pętla magii i MWScript w module C++ `mw_native` (wymagany przez grę); klatka 1,7–2,4 razy krótsza.
* „Invalid navigation index”: przyczyna usunięta (własna mapa nawigacji).
* Rozmowy z Lua porównane z OpenMW 0.52 klik po kliku; dodane zdarzenie `DialogueResponse` i okna otwierane z Lua z celem.
* Okno diagnostyczne F10 i panel shaderów F2.

Otwarte: port z Lua jest nadal 1,5–2,0 raza wolniejszy od OpenMW 0.52; biblioteki natywne tylko dla Linuksa.

## 1g. Losowe porównania z OpenMW 0.52 (`POROWNANIA.md`, „Losowe sytuacje”) – **zrobione** (2026-12-27)

Losowa postać, zadania, rozmowy, czary, komórki, aktywacje i ruch w obu silnikach; różnice poprawione na bieżąco.
Największe zmiany: przeniesiony `MovementSolver`/`Stepper`, kolizja modeli `NC`, zamykanie rozmowy przez Lua, złoto w stosach,
upadki NPC, pogoda po teleporcie. Wynik ruchu: rozbieżne tory 30 z 40 → 3 z 40 (te same sytuacje). Pozostałe rozbieżności to
zaczepienia o krawędzie (inny silnik kolizji: Jolt, w OpenMW Bullet), NPC stojący na drodze i trafienia przypadku.

Druga seria (2026-12-28) dodała przypadek `random_ai` (walka, podążanie, podróż, wędrówka, przestępstwo). Poprawione m.in.: odwet
za czary, przenikający się aktorzy, twarda lawa, NPC z list stworzeń, uciekające ryby, cofanie stworzeń w trakcie czaru, szybszy
pierwszy czar w walce.

Trzecia seria (2026-12-29) dodała `random_ai_out` (AI na zewnątrz) i `random_magic` (losowe czary, mikstury, zaklęcia przedmiotów).
Poprawione: ściany jednostronne (przejście i widzenie od tyłu), przeliczanie kondycji i magii (kolejność efektów, podstawa po
wygaśnięciu czaru), przywołana broń u stworzeń bez ekwipunku, kolejność skryptów komórki, stosy rzeczy ze skryptem w pojemnikach,
trzy błędy API Lua.

Zadania (2026-12-29, `docs/ZADANIA.md`): każdy krok zadań wykonany w działającej grze. 521 z 530 zadań z wpisem kończącym da się
doprowadzić do końca, pozostałych 9 nie kończy się też w oryginale. Ciągłe przejście głównych wątków
Morrowinda, Tribunala i Bloodmoona jedną postacią, w procesach połączonych zapisem, przechodzi; wykryło i naprawiło `PositionCell` na
postaciach z niewczytanych komórek oraz `OnPCEquip` po zdjęciu rzeczy (Keening).

Zadania ciągiem (2026-12-30): gildie, rody, wampiry, wilkołak, Raven Rock obiema stronami i zadania poboczne (`quest_solver.gd`,
`quest_werewolf.gd`). Naprawione m.in.: `PCSkipEquip`, nazwa komórki zewnętrznej z nazwy regionu, przejmowanie aktywacji przez skrypt.

Interfejs po uwagach użytkownika (2026-12-31): postać w ekwipunku oświetlona od przodu, z kamerą i pozą `InventoryPreview`; mapa
świata z ikonami `door_icon`, kompasem i kolorowymi odwiedzonymi komórkami (`map_overlay` w zapisie), znaczniki wykrywania i Znaku
z tekstur gry; okna szersze niż 512 px bez linii na styku kafelków tła; pełne napisy zakładek w opcjach.

**Tło opcji i mapy, porównanie z OpenMW 0.52 (2026-12-31).** Pomiar na RTX, 3440 × 1384, Seyda Neen, zrzuty F12 z OpenMW:
- okno opcji nie jest trybem GUI (`toggleSettingsWindow`) – wcześniej chowało menu główne razem z obrazem tła i było
  widać puste niebo; średnie kolory tła i okna równe z OpenMW;
- skala interfejsu na X11 zawsze 1 × `gui_scaling_factor` (Godot 4.8 zgłasza tam skalę pulpitu, np. 1,15);
- znaczniki map: część 8 × 8 obrazu 16 × 16 (skórka `MarkerButton`) – wcześniej cały obraz, znacznik 4 × mniejszy;
  drzwi pod mgłą wojny, kompas nad nią, notatki i wykrywanie na wierzchu;
- widok map jak `ScrollView`: mapa mniejsza od okna na środku, większa nie wyjeżdża poza brzeg, zmiana rozmiaru okna
  zostawia środek widoku, bez pasków przewijania;
- obraz mapy okolicy (i odwiedzonych komórek na mapie świata): stałe światło mapy (`mw_map_lighting`), bez kodowania sRGB
  i bez mgły sceny. Mediana różnicy: ląd 1/255, woda 2/255; mapa świata i położenia znaczników co do piksela.
- mapa wnętrza: siatka od południowego zachodu (`requestInteriorMap`), granice z samej geometrii (bez zasięgu świateł),
  zapamiętane w zapisie (`map_bounds`), pusty segment z każdej strony; mgła ze starszych zapisów jest przeliczana;
- zachowanie map (2027-01-01, te same ruchy myszy w obu grach, 12 kroków, położenie mapy co do piksela): zmiana rozmiaru
  okna jak `onChangeScrollWindowCoord` + `ScrollView`, kółko bez przybliżania nie przewija mapy świata, w tytule mapy świata
  nazwa miejsca, wybór World/Local zapamiętany (`ui_map` w `window_settings.json`), prawy przycisk (A_Inventory) zamyka
  okna także z kursorem nad oknem;
- nieodwzorowane: przy `allow zooming` razem z odległym terenem OpenMW pokazuje więcej niż 3 × 3 komórki mapy okolicy.

## 2a. Remaster – osobna gra obok Classic (decyzja użytkownika z 2026-12-27, doprecyzowana 2026-12-28) – **nie rozpoczęty**

* **Dwie oddzielne gry**, między którymi gracz wybiera: Classic (stan obecny, zgodny z OpenMW 0.52) i Remaster. Do czasu
  powstania remastera launcher nie pokazuje takiej kontrolki.
* **Zapisy są osobne**: każda gra ma własny katalog i własny format zapisu. Zapis z Classic nie otwiera się w Remasterze
  ani odwrotnie; nie ma wymogu zgodności ani konwersji.
* **Remaster nie jest związany ograniczeniami oryginału**: może zmieniać także mechanikę, AI, fizykę, interfejs, świat
  i formaty danych, nie tylko grafikę. Zgodność z OpenMW nie jest jego kryterium odbioru.
* **Classic zostaje niezależny**: żadna zmiana remastera nie wpływa na jego kod gry, zasoby, ustawienia ani zapisy. Testy
  i porównania z OpenMW dotyczą tylko Classic i muszą dalej przechodzić.
* **Bez zmian obowiązuje**: zasoby Morrowinda pochodzą z lokalnej instalacji użytkownika i nie trafiają do repozytorium.
* **Do ustalenia przed rozpoczęciem**: osobny projekt Godota czy osobny katalog w tym repozytorium, co przejąć z kodu
  Classic na start, zakres zmian w mechanice i obsługa modów.

Zostaje poza remasterem (każde według potrzeb): wczytywanie z wyprzedzeniem celów szybkiej podróży, chowanie broni i
tarczy na plecach, obrót w kierunku ruchu, kolory okien, żyroskop, automatyczna ekspozycja shaderów `.omwfx`.

## 1d. Audyt portu względem OpenMW 0.51 (2026-12-23, `AUDYT-2026-12.md`) – **zrobiony**

Walka AI z kodu OpenMW, ruch stworzeń z animacji, odradzanie, stałe zaklęcia, śledzenie wzrokiem, skrzynia dowodów,
kolizje usuniętych aktorów i zmienionej broni; 47 nowych przypadków porównań. Baza użytkownika w wersji 32
(ponowny eksport 2026-12-23).

Część 2 (2026-12-24, `AUDYT-2026-12.md` § 6–12): ruch 45 stworzeń z dokładnością do 3,6 %, trasy AI i osiągalność (96 %
zgodnych), obrażenia wręcz i zamach NPC przy włączonym Lua, nawigacja gotowa przed odsłonięciem świata (pamięć na
dysku), `NightDaySwitch` / `HerbalismSwitch`, usta i mruganie, oświetlenie cząstek pogody, porównania z ziarnem i
testami statystycznymi, spis 483 ustawień (`USTAWIENIA-OPENMW.md`). Eksport świata 33.

Część 3 (2026-12-25, § 6 pkt 8–14): szansa trafienia i obrażenia stworzeń, kondycja NPC w ruchu, stworzenia stojące
w miejscu przy ataku, gracz i aktorzy na głowach innych. Pełny przebieg regresji: 227 kroków zaliczonych.

Zostaje:
1. ~~Ponowny eksport bazy użytkownika do wersji 33~~ (2026-12-25). Eksport świata 34
   i modele z mapą otoczenia – też zrobione (2026-12-25).
2. Śnieg: duże płatki tuż przed kamerą (w OpenMW ich nie ma).
3. Ustawienia OpenMW bez odpowiednika – według potrzeb, z listy C i D spisu.

## 5. Optymalizacja (na końcu – rozpoczęta)

Miasta Tamriel Rebuilt z działającym Lua (2026-12-25): RAPORT-ETAP11 § 21.7; osobny wątek rysowania – § 21.8.

Wczytywanie komórek i spadki FPS po podróży – zrobione w § 20.5. Pomiar i dwie tury poprawek – RAPORT-ETAP10 7.21x i 7.21y (~62 → ~90 FPS w Seyda Neen na RTX 5090);
profiler funkcji GDScript: `tools/profile_server.gd`; small feature culling kamery (7.21z). Skrypty MWScript
wykonywane co klatkę są od 2026-12-27 programami w C++ (`MWScriptProgram`). Dalsze kandydaty według pomiaru: warstwy animacji, światła, liczba wywołań rysowania
(łączenie statycznych siatek; osobne small feature culling odbicia wody – 20 px, jak `[Water]`), skoki pojedynczych klatek (`ai.wander.idle` do ~30 ms, start skryptów).

## Zrobione w tym audycie

* OnDeath i skutki śmierci po końcu animacji (notifyDied).
* Księżyce Masser i Secunda, GetMasserPhase/GetSecundaPhase, TurnMoonRed/White – MWScript bez brakujących funkcji.
* Poprawka modułu MCP (autoryzacja XWayland) – czeka na restart serwera.
