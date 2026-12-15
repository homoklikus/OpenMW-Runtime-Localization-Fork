# Migracja OpenMWGoDot: Godot 4.7.2 → Godot 4.8-stable (2026-12-15)

Osobny etap techniczny – bez nowych funkcji gry i bez zmian mechanizmów niezwiązanych z migracją. Gałąź
`migracja-godot-4.8` (od `OpenMWGoDot` po etapie 10 § 16); działające środowisko 4.7.2 pozostało nietknięte
(Godot 4.8 i drzewo robocze gałęzi w `.mwgodot-godot48/`, profil MCP `openmwgodot-48`).

## 1. Wersje i źródła

- Godot 4.8-stable (wydany 10.12.2026), `4.8.stable.official.6b1d9928d`; Godot 4.7.2-stable
  `4.7.2.stable.official.ed1daf0bf` (dotychczasowa wersja użytkownika). Oba z oficjalnych wydań GitHub, sumy
  SHA-512 zgodne z `SHA512-SUMS.txt` wydań.
- Przewodnik „Upgrading from Godot 4.7 to Godot 4.8” (docs.godotengine.org) i informacja o wydaniu 4.8 beta 1.
- Uwaga: wcześniejsze przebiegi chmurowe `run_tests.sh` (etapy 8–10) używały Godota 4.5.1 (domyślny `godot`
  w środowisku chmury), a biblioteka GDExtension nie była tam zbudowana. W tej migracji oba pełne przebiegi
  (4.7.2 i 4.8) wykonano oficjalnymi binarkami tych wersji, z GDExtension zbudowanym z godot-cpp 4.5.

## 2. Przegląd zmian 4.8 względem projektu

| Zmiana w 4.8 | Projekt | Działanie |
|---|---|---|
| Wbudowany skrót pełnego ekranu włączony domyślnie (Alt+Enter, GH-39708) | gra steruje trybem okna sama (`window_mode`), F11 = HUD | `display/window/size/enable_toggle_fullscreen_shortcut=false` – zachowanie jak 4.7; `test_engine_settings` |
| Rozwiązywanie bufora głębi po przebiegu przezroczystym tylko z `access_resolved_depth` (GH-124378) | MSAA wyłączone; woda czyta głębię w przebiegu przezroczystym, efekty kompozytora POST_SKY/POST_TRANSPARENT bez MSAA | bez zmian |
| `Node3D._enter_world/_exit_world` usunięte, `ClassDB.can_instantiate`, dziedziczenie po własnej klasie wewnętrznej, łańcuchy jako komentarze | nieużywane (przeszukanie kodu; parsowanie wszystkich skryptów w pełnym przebiegu) | bez zmian |
| `Image.compress`, `Skeleton3D.reset_bone_pose(s)` (nowy parametr opcjonalny), `RenderingDevice.texture_create_shared_from_slice` | `compress` nieużywane; `reset_bone_poses()` bez argumentów (narzędzie) | bez zmian |
| GDExtension: zakaz przesłaniania składowych nadklasy (GH-122751) | `mw_native` (godot-cpp 4.5) – bez przesłaniania | `test_gdextension` 4.7.2 i 4.8 |
| Jolt Physics 5.6.0 | te same ustawienia domyślne `physics/jolt_physics_3d/*` (porównane w obu wersjach) | bez zmian |
| Nowe ustawienia domyślne (AO wielokrotnych odbić, autofokus GUI, pady w oknie bez fokusu) | dotyczą tylko nowych projektów; w obu wersjach te same wartości efektywne (zrzut wszystkich ustawień projektu) | bez zmian |
| Nowe ustawienia (strumieniowanie tekstur, cienie kontaktowe, dźwięki interfejsu) | domyślnie wyłączone | bez zmian |

Wtyczka CS 2.0 w edytorze 4.8 (`--editor --headless`): ładuje się bez błędów, `project.godot` nie jest
przepisywany; `test_cs2` zaliczony. Launcher (`find_godot`) wybiera najnowszą binarkę `Godot_v4*` obok projektu –
po położeniu 4.8 obok 4.7.2 wybierze 4.8 bez zmian w kodzie.

## 3. Testy automatyczne (chmura: Xvfb, lavapipe/llvmpipe, te same dane syntetyczne)

| | Godot 4.7.2 | Godot 4.8 |
|---|---|---|
| `tools/run_tests.sh --keep-going` | wszystkie zaliczone¹ | **wszystkie zaliczone** (122 testy Godota + pytest konwertera, launchera i MCP) |
| Czas testów Godota (suma `timings.tsv`) | 878 s | 781 s |
| Błędy skryptów / shaderów / parsowania | 0 | 0 |
| Ostrzeżenia silnika | jak 4.8; dodatkowo 85 × „resources still in use at exit” | bez „resources still in use at exit” |

¹ W przebiegu 4.7.2 część renderująca (§ 7 skryptu) najpierw działała bez sterownika Vulkan (nowe środowisko
chmury bez lavapipe – fallback OpenGL, `test_water_coplanar` niezaliczony); po instalacji `mesa-vulkan-drivers`
część renderującą powtórzono: wszystkie zaliczone. Przebieg 4.8 miał już Vulkan w części renderującej.

Porównanie wyników testów renderujących (4.7.2 → 4.8): `render_lit` – wartości portu bliżej wzoru OpenMW o 1/255
(np. 0,498 → 0,501 przy oczekiwanych 0,501; różnica odczytu/kwantyzacji), `render_fog`, `render_night_sky`,
`moons`, `sunglare`, `first_person`, `water_coplanar`, `loading_render` – identyczne lub w granicy 1/255;
`render_ripples` i zrzut `effects` – zależne od czasu animacji (rozrzut 4.7.2 ↔ 4.7.2 1,73, 4.7.2 ↔ 4.8 1,97–3,26).

Ostrzeżenia obecne w obu wersjach (nie regresje migracji): „Jolt Physics job system exceeded the maximum number
of jobs” (21 ×, 2 rdzenie chmury), brak meta `mw_half_extents` (2 ×), zaokrąglenie promienia agenta nawigacji.

## 4. RTX 5090 – obraz i wydajność na identycznych scenach

MCP `openmw_capture_start`, profile `official-ref` (OpenMW 0.51), `openmwgodot` (4.7.2) i `openmwgodot-48`
(4.8), 3400×1300, ta sama kamera, godzina, pogoda i ustawienia (`zrzuty/2026-12-15-102614`). Okna bez fokusu
(X11), bez błędów skryptów i shaderów; GDExtension ładuje się na hoście w obu wersjach.

| Ujęcie | Śr. różnica 4.7↔4.8 | OpenMW↔4.7 | OpenMW↔4.8 | GPU [ms] 4.7 / 4.8 | p50 klatki [ms] 4.7 / 4.8 | Wywołania rysowania |
|---|---|---|---|---|---|---|
| Dzień | 1,49 | 3,68 | 4,32 | 1,13 / 0,91 | 10,0 / 9,7 | 3688 / 3690 |
| Świt | 0,43 | 3,23 | 3,22 | 0,96 / 0,92 | 9,7 / 8,3 | 3688 / 3688 |
| Noc | 0,15 | 4,44 | 4,44 | 0,90 / 0,89 | 8,3 / 9,7 | 3686 / 3687 |
| Deszcz | 3,77 | 5,84 | 5,93 | 1,27 / 1,07 | 10,6 / 8,5 | 3688 / 3687 |
| Zachmurzenie | 0,92 | 3,56 | 3,56 | 0,93 / 0,87 | 7,8 / 7,4 | 3688 / 3688 |
| Wnętrze 1 | 0,00 | 1,79 | 1,79 | 0,33 / 0,33 | 2,2 / 2,1 | 356 / 356 |
| Wnętrze 2 | 0,05 | 2,30 | 2,31 | 0,30 / 0,30 | 2,1 / 2,1 | 163 / 163 |

Różnice dzienne i deszczu dotyczą wyłącznie animowanej wody, odblasków i kropli: powtórka (`…-103426`, dwa
ujęcia na wersję) – rozrzut 4.7↔4.7 0,90, 4.8↔4.8 1,15, 4.7↔4.8 1,35–1,58; poza wodą różnica 0,07 (chmury),
mur 0,00; średnia barwa wody w obu wersjach w granicy rozrzutu (±0,5). Czas klatki ograniczony przez CPU (logika
gry) i zmienny między ujęciami; GPU 4.8 ≤ 4.7.

## 5. Scenariusze na prawdziwych danych (RTX 5090, OpenMW 0.51 jako odniesienie)

- Broń i czary w pierwszej osobie (`fpcmp`, 6 scenariuszy, 10 ujęć; `rekordy/2026-12-15-105402` – 4.8,
  `…-105851` – 4.7.2): w obu wersjach wszystkie klucze tekstowe animacji w tych samych grupach co OpenMW, największa
  różnica czasu klucza 4.8: 0,048 s, 4.7.2: 0,243 s (jeden klucz; pozostałe ≤ 0,066 s); ujęcia (efekty czarów,
  cząsteczki, strzały) – różnice w granicy losowości cząsteczek i fazy animacji, także w OpenMW między przebiegami.
- NPC przez granicę komórek (`travelcmp` t5, Pelagiad; `…-110329` – 4.8, `…-110858` – 4.7.2): ta sama trasa
  (położenia co 2 s różnią się o ~20–35 j.), najbliżej celu 255,5 / 274,6 j. (OpenMW 187–190 j.; znana różnica
  objazdu z § 15.2), bez błędów.
- Wykryta i naprawiona przy tym usterka narzędzia (dotyczyła obu wersji, poza migracją): port `fpcmp` startował bez
  środowiska X11 (przejście na Waylanda – możliwe przejęcie fokusu, zawieszenie zasłoniętego okna na
  `frame_post_draw`); commit „fpcmp: port w pierwszej osobie ze środowiskiem X11…”, test.

## 6. Ograniczenia

- Powłoka urządzenia działa w maszynie wirtualnej z glibc 2.35 – GDExtension (zbudowany pod Debiana 13) nie ładuje
  się tam w żadnej wersji; na hoście (zrzuty MCP) ładuje się w 4.7.2 i 4.8.
- Wyniki chmurowe (lavapipe) nie są równoważne RTX 5090; obraz i wydajność porównano na RTX 5090 zrzutami MCP.
- Nie porównano: porównania AI (AiWander) – port tego narzędzia startuje przez MCP Godota z 4.7.2; logika AI
  sprawdzona testami `test_ai*` i scenariuszem `travelcmp` w obu wersjach.

## 7. Decyzja

**Godot 4.8-stable może zostać nową wersją bazową.** Decyzja przyjęta przez użytkownika 15.12.2026 – integracja w § 8. Wszystkie testy automatyczne zaliczone, obraz i czas GPU
na RTX 5090 zgodne z 4.7.2 w granicy rozrzutu animacji (wnętrza identyczne), scenariusze na prawdziwych danych bez
różnic, brak regresji wymagających poprawek w kodzie gry (jedyna zmiana projektu: wyłączenie nowego skrótu pełnego
ekranu). Przyjęcie: commit „Godot 4.8 wersją bazową” na gałęzi `migracja-godot-4.8` (profil MCP `openmwgodot` →
`Godot_v4.8-stable_linux.x86_64` obok projektu, profil porównawczy `openmwgodot-47`, dokumentacja), scalenie gałęzi
i przeniesienie binarki z `.mwgodot-godot48/` do katalogu głównego repozytorium. Do tego czasu gałąź `OpenMWGoDot`
działa na 4.7.2 bez zmian.

## 8. Integracja z `OpenMWGoDot` (2026-12-15)

- Stan wyjściowy: oba drzewa robocze czyste (poza plikami generowanymi), gałąź `migracja-godot-4.8` zawierała wszystkie
  commity `OpenMWGoDot` (z oświetleniem etapu 10 § 16). Punkt powrotu: lokalny tag `godot-4.7.2-baza` (`90df2aec71`).
- Scalenie `--no-ff` (commit integracyjny), historia gałęzi zachowana.
- Binarka: `Godot_v4.8-stable_linux.x86_64` w katalogu głównym repozytorium (ignorowana przez Gita, `/Godot_v4*`),
  SHA-512 zgodna z wydaniem; obok zostaje `Godot_v4.7.2-stable_linux.x86_64`. Launcher wybiera najnowszą binarkę obok
  projektu (4.8), `tools/run_tests.sh` bez `--godot` i bez `godot` w PATH – tak samo. Profil MCP `openmwgodot` → 4.8,
  `openmwgodot-47` → 4.7.2 z drzewa roboczego `.mwgodot-godot47/repo` (tag `godot-4.7.2-baza`, własny katalog danych
  użytkownika). Serwer MCP wczytuje profile przy starcie – nowe nazwy są widoczne po ponownym uruchomieniu aplikacji.
- Serwer MCP Godota (`godot-openmwgodot`, konfiguracja aplikacji Claude) nadal wskazuje binarkę 4.7.2 – do zmiany
  w jego konfiguracji (`GODOT_PATH`) poza repozytorium.

### 8.1 Błędy wykryte i usunięte podczas walidacji

| Problem | Przyczyna | Poprawka |
|---|---|---|
| „Jolt Physics job system exceeded the maximum number of jobs” (4.7.2 i 4.8, raz na każdy przebieg bez okna z wczytywaniem świata – testy, `travel_compare`) | wypieki siatek nawigacji (NavMeshGenerator3D na wątkach wysokiego priorytetu) zajmowały wszystkie wątki puli; zadania JoltJobSystem czekały, pula 2048 zadań się wyczerpywała, krok fizyki stał do końca wypieków. Potwierdzone: z wypiekami na wątkach niskiego priorytetu ostrzeżenie znika | `mw_navmesh`: najwyżej max(1, rdzenie − 1) wypieków naraz, reszta w kolejce; test w `test_navmesh`; `run_tests.sh` traktuje to ostrzeżenie jako błąd. Pełny przebieg: 0 ostrzeżeń (wcześniej 21) |
| `get_meta('mw_half_extents')` – błąd w `test_werewolf` | syntetyczny `base_anim.nif` bez węzła „Bounding Box” (prawdziwy go ma) – sprawdzenie kolizji wilkołaka porównywało null z null | szkielet syntetyczny z prostopadłościanem 29,4 × 28,7 × 66,5 j.; test sprawdza obecność i niezmienność półwymiarów |
| `test_gamepad` niestabilny na 4.8 (2/6 niezaliczonych; 4.7.2: 0/6) | `move_input` gracza liczony w `_physics_process`, test czekał klatki procesu – bez okna w 4.8 klatki procesu bywają szybsze niż takty fizyki | test czeka na takty fizyki; 4.8: 0/10 niezaliczonych |
| AiWander dla wybranej wersji Godota wymagał ręcznego startu portu przez MCP Godota (stała binarka 4.7.2) | narzędzie | `aicmp`: strona portu z profilu (`godot_profile`), porównanie w `report.json`; test |

### 8.2 Walidacja scalonego kodu

- `tools/run_tests.sh --keep-going` (Godot 4.8, chmura, Xvfb + lavapipe) na drzewie scalenia: **wszystkie testy
  zaliczone**, 0 ostrzeżeń Jolt.
- RTX 5090 (MCP, scalony kod, profil `openmwgodot` = 4.8): GDExtension ładuje się na hoście bez błędów; CS 2.0 –
  edytor 4.8 wczytuje wtyczkę, `project.godot` bez zmian; brak błędów skryptów i shaderów.
- Zrzuty (`zrzuty/2026-12-15-171302`): dzień, świt, noc, deszcz, zachmurzenie, wnętrza – różnica do porannego 4.8
  i 4.7.2 tylko w animowanej wodzie i kroplach (0,1–3,5), wnętrza 0,02–0,07; do OpenMW jak wcześniej. Wydajność
  w tej samej sesji (`…-172553`): dzień p50 11,7–12,1 ms (4.8) wobec 12,1–12,9 ms (4.7.2), GPU 1,23–1,29 wobec
  1,21–1,32 ms; wnętrze 2,5 wobec 3,0 ms.
- FPP (`rekordy/2026-12-15-173024`): 10/10 ujęć, klucze animacji w tych samych grupach co OpenMW, największa różnica
  czasu 0,039 s.
- AiWander (`…-173525`, 4.8): pakiety 27/27, promień 24/24, ruch 27/27, wszyscy w promieniu – zgodne z OpenMW;
  4.7.2 (`…-174026`): 28/28, 25/25, 28/28, jeden aktor poza promieniem także w OpenMW (Teleri, § 15.1 raportu
  etapu 10).
