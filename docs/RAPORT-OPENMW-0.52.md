# Dostosowanie portu do OpenMW 0.52

## Etap A – API Lua i wbudowane skrypty (2026-12-26)

Rdzeń Lua (`gdextension_lua`) jest zbudowany z plików OpenMW 0.52.0 (tag `openmw-0.52.0`, commit przypięty w
`tools/build_mw_lua.sh`), a gra używa wbudowanych skryptów z tego wydania. Mechaniki GDScript (gra bez modów Lua)
opisuje etap B.

### Co działa
* **Rdzeń**: timery czasu rzeczywistego (także w pauzie), `onDropped`, `onPlaced`, `onViewportResized`, `_onProjectileHit`.
* **openmw.content**: klasy, rasy, frakcje, atrybuty, umiejętności, listy poziomowane, pogody, wytrychy, młotki, aparaty.
* **Pogoda**: magazyn pogód tworzony przez skrypty LOAD, nowe pola, prawdopodobieństwa regionów, księżyce wg 0.52
  (`tools/moon_ref.cpp`: 2448 stanów bez różnic).
* **Świat i obiekty**: `getObjectsInRange`, `getObjectsByRecordId`, `saveState`/`setSaveState`, `hasBeenLoaded`,
  sterowanie skryptami MWScript, listy poziomowane i składniki w `createRecord`, `types.BodyPart`.
* **openmw.ui**: `gap` i `wrap` w Flex, `padding`, `ignorePointerEvents`, `mouseWheel`, kursory, `getElements`.
* **Walka** (I.Combat 5): powalenie i odrzut liczone z obrażeń sprzed pancerza, nie przy śmiertelnym ciosie; kwestia
  „Hit” po powaleniu. Ta sama kolejność obowiązuje w ścieżce GDScript, więc zmienia też grę bez modów.
* **Czary** (I.SpellCasting, I.Projectiles): z modami Lua każdy czar, mikstura, zaklęcie i pocisk idzie przez zdarzenie
  `ApplyMagicEffects`; efekty trafienia i wybuch liczą skrypty. Zamki – `lockable.lua`.

### Naprawione przy okazji
* `world.getRealTime` – brakowało go w porcie.
* `activeSpells:add`: czar dodany przez Lua odgrywał efekt trafienia (Flag_Lua powinna go wyłączać).
* Konwerter pomijał statykę `VFX_Absorb`.
* Godot 4.8 potrafi ponownie uruchomić inicjalizatory `static var`, gdy kompiluje się skrypt zależny. Pogody ze
  skryptów LOAD trzymane są dlatego w metadanych `Engine`.

### Sprawdzenie
Port i oficjalne wydanie OpenMW 0.52.0 uruchamiane są na tych samych danych (`tools/lua_compare.py`), w tym nowy
przypadek `api052`. Nowe testy: `test_lua_spellcast.gd`, `test_lua_ui052.gd`. Tabela: `LUA-API-ZGODNOSC.md`.

### Znane różnice i braki
* `openmw.content`: nie można dodać nowego atrybutu ani umiejętności; próba kończy się jawnym błędem.

## Etap B – walka, AI, pociski i magia (2026-12-26)

Mechaniki z `mwmechanics`, `mwworld` i `mwscript` działają według 0.52 także bez modów Lua. `core.API_REVISION` = 167.

### Zmiany zachowania z 0.52
* **Walka wręcz**: aktor w zasięgu broni idzie dalej, aż stanie 64 j. od celu; celuje co klatkę, bez wyprzedzania ruchu.
* **Wybór celu**: najbliższy przeciwnik, z którym da się walczyć (wcześniej: najwyższa ocena działań).
* **Uspokojenie**: uspokojony aktor nie pomaga swojej stronie, uspokojony strażnik nie interweniuje. Stworzenia
  nieruchome nigdy same nie zaczynają walki i nie wędrują.
* **Strażnicy** atakują walczące stworzenie tylko wtedy, gdy jest wrogie graczowi (`getFightTerm` ≥ 100).
* **Pociski czarów AI** lecą z wyprzedzeniem: cel szybszy niż 30 j./s i dalej niż 512 j. Strzały – bez wyprzedzenia.
* **Magia**: tarcze żywiołów ranią też strzelca; Kameleon ma wartość dla AI; odbitego czaru nie można pochłonąć; czary
  NPC z flagą Autocalc są poza rekordem; moc rasy bez rekordu jest pomijana.
* **Skradanie**: postęp liczony co klatkę, także bez obserwatorów; zauważenie zeruje licznik.
* **Topienie się**: nieprzytomny aktor stojący na wodzie też się topi.
* **Animacje**: strzał gra bez przerwy do końca odprowadzenia; powalenie przerywa atak, czar i dobywanie; czar stworzenia
  bez własnej animacji używa `attack1`.
* **MWScript**: obrót w `Position`/`PositionCell` obiektów (stopnie zamieniane na radiany dwa razy, jak Morrowind.exe);
  `Get/Set/ModCastPenalty` ma znak przeciwny do efektu Dźwięk.
* Wilkołak: kroki milkną tylko, gdy gra pętla „WolfRun”. Drzwi do nieistniejącej komórki – podpowiedź bez „to”.

### Błędy portu znalezione przy porównaniach
* Aktorzy obracali się dwa razy za wolno (8 zamiast ok. 16–27 rad/s) i ruszali do walki łukiem.
* Aktor utworzony z Lua nie pamiętał własnych czarów: rzucał ten sam czar, choć nadal działał. Nie mógł też być celem
  pakietu AI.
* Stworzenia bez broni rzucały czary bez animacji; atronachy, duchy i wampiry Szóstego Domu mają teraz `spellcast`.
* Magia znikała przy wyzwoleniu czaru zamiast na początku rzucania.
* Stworzenie bez animacji cofania nie cofało się w czasie rzucania czaru; po zatrzymaniu grało dawne `idle2`.
* Po wyłączeniu, usunięciu albo wyładowaniu aktora jego czary tymczasowe działały dalej, a przywołane stworzenia
  zostawały w świecie (`Actors::removeActor`, `dropActors`).
* Stworzenie trafione w trakcie ataku przerywało cios; gracz bez magii nie widział komunikatu przy animacji rzucania.
* Przeciwnik bez drogi do gracza stał w miejscu; teraz szuka punktu, z którego dosięgnie celu, a gdy go nie ma – ucieka.

### Sprawdzenie na danych gry (OpenMW 0.52.0 i port, te same scenariusze)

Średnia odległość od gracza w 25 s walki (`audit_combat`, Vivec, Arena Pit); jedna para przebiegów, więc drobne różnice
to los:

| Przeciwnik | OpenMW 0.52 | Port przed etapem B | Port po etapie B |
|---|---|---|---|
| strażnik cesarski | 112 | 246 | 114 |
| ordynator | 149 | 204 | 191 |
| strażniczka Redoran | 104 | 153 | 139 |
| lord dremora | 190 | 291 | 206 |
| atronach ognia | 169 | 310 | 171 |
| bonelord | 175 | 484 | 177 |
| ogrim | 176 | 220 | 199 |

Wybierane czary i ich kolejność są takie same. `det_ai052` (strażnicy, uspokojenie, najbliższy cel, podejście) i
porównania Tamriel Data: 0 różnic. Ruch stworzeń: 366 z 376 pomiarów zgodnych do 2 %. Z 53 przypadków MWScript i magii
27 jest zgodnych, a 26 różni się wynikiem losowym (wielkość efektu, broń z listy, trafienia) albo sprawami opisanymi w
`AUDYT-2026-12.md` (korytarz trasy, chwila odczytu względem wędrówki).
Trasy AI (`det_routes`): do celu dotarło 80 ze 105 NPC w OpenMW i 85 w porcie; wynik różny w 11 przejazdach (na 0.51: 12).
Regresja: 237 kroków; 236 zaliczonych za pierwszym razem, `test_v052_combat` po odsunięciu innych aktorów od sceny testu.

Balmora na RTX 5090, 1920×1080 z modem testowym Lua: 15,3 ms na klatkę wobec 15,2 ms przed etapem B (przy innych
zadaniach w tle; bez nich 11,6 ms). Objazd 9 komórek bez błędów i wycieków.

Nowe przypadki i testy: `tools/lua_compare/cases/det_ai052.json`, `test_v052_combat.gd`, rozszerzone
`test_npc_weapon_anim.gd`, `test_ai_engage.gd`, `test_lua_api.gd`.

### Pozostałe różnice
* Wyniki losowe (trafienia, wielkości efektów, broń z list) porównywane są jako rozkłady, nie wartości.
* Prędkość 10 z 376 pomiarów ruchu stworzeń różni się o 2–4 %.

## Etap C – obraz i ustawienia (2026-12-26)

### Zmiany zgodne z 0.52
* **Woda**: osobny przełącznik załamania (`refraction`) wpływa tylko na zniekształcenie; barwa głębi, rozproszenie i
  „wobbly shores” działają także bez niego. Mgła pod wodą liczona z głębokości, przezroczyste obiekty za powierzchnią
  wody są przyciemniane wg współczynnika Fresnela.
* **Niebo**: gwiazdy obracają się w przeciwną stronę, 360° na 4 dni gry, z położeniem zależnym od daty; rozmiar księżyców.
* **Cienie**: przełączniki aktorów, gracza, terenu, obiektów i wnętrz, rozdzielczość mapy i zasięg. We wnętrzach cień
  rzucają tylko aktorzy i gracz.
* **Światła**: mnożnik promienia; ukrywanie aktora z zanikaniem obejmuje jego efekty i światło.
* **Modele**: tryby `NiBillboardNode`, `NiLookAtController`, `NiRollController`, LOD, wybór `RootCollisionNode`, barwy
  wierzchołków cząstek, oświetlenie efektów.
* **Mapa lokalna**: własny przebieg wody i kamera bez trawy i cząstek; zmiana skali nie przełącza map.
* **Okno ustawień**: karty Lights i Shadows, filtrowanie anizotropowe, kursor emulacji myszy, podpowiedzi, Reset, teksty
  z 0.52 we wszystkich językach.
* **Interfejs**: kursor skalowany z GUI, podpowiedzi efektów („min to max”), odmowa wilkołaka przy przedmiotach w świecie,
  przeciągana porcja składnika, konsola: Shift + klawisz konsoli, `ori` wypisuje części NPC.
* `USTAWIENIA-OPENMW.md` – spis przeliczony dla 482 ustawień z 0.52.

### Błędy portu znalezione przy porównaniach
* Prosta woda (bez shadera) była czarna albo niewidoczna w trybie gamma.
* Efekty z `NiBillboardNode` ustawiały się krawędzią do kamery, więc nie było ich widać.
* Aktor lewitujący był traktowany jak stojący na obiekcie lub lawie.
* Wtyczka edytora `mw_cs2` zgłaszała błąd przy światłach otwartej komórki.
* Narzędzie `visual_compare.py` mogło przypisać zrzut OpenMW do sąsiedniego ujęcia; każde ujęcie jest robione raz.

### Porównanie obrazu na danych gry (RTX 5090, 1280×720, ukryty ekran)

Średnia różnica na kanał w skali 0–255, OpenMW 0.52.0 i port, te same ujęcia:

| Ujęcia | Różnica |
|---|---|
| 4 wnętrza | 1,2–1,3 |
| Balmora: dzień, wieczór, noc, deszcz, burza popiołowa | 0,8–2,6 |
| Balmora i wnętrza z cieniami | 1,2–2,6 |
| nocne niebo bez chmur, 5 ujęć w różnych dniach | 0,2–0,4 |

Dla wody miarą są średnie barwy w siatce 4×4, bo fale mają losową fazę: z shaderem 0,5–1,5, prosta 0,6–2,7, widok z góry
4,0. Na samym niebie z chmurami różnica pikseli wynosi 6–9, bo chmury mają inną fazę ruchu.

### Dane gry
Modele (cząstki, billboardy) do ponownej konwersji i brakujące funkcje z tego etapu (`NiPlanarCollider`, miękkie
cząstki, część ustawień) są zrobione w końcowej stabilizacji (niżej).

### Sprawdzenie
Pełna regresja: 238 kroków; 237 zaliczonych za pierwszym razem. `test_weather` oczekiwał wnętrz bez cieni, a w 0.52
domyślnie rzucają tam cień aktorzy i gracz; po uwzględnieniu tego test przechodzi. Objazd 9 komórek na RTX 5090: 0 błędów
i wycieków. Balmora na RTX 5090, 1920×1080 z modem testowym Lua: najlepszy wynik 15,2 ms
na klatkę, przed etapem C 14,7 ms. Komputer był wtedy zajęty innymi programami, a rozrzut między przebiegami sięgał
kilku ms, więc pomiar nie rozstrzyga, czy różnica jest prawdziwa.

## Końcowa stabilizacja (2026-12-26)

### Własne atrybuty i umiejętności z modów
`openmw.content` może dodawać i usuwać atrybuty oraz umiejętności (API 167). Nowe statystyki działają w tworzeniu
postaci, awansie, treningu, czarach, efektach wzmocnienia i osłabienia, oknach, dialogach i skryptach. Przypadek
`customstats` porównany z OpenMW 0.52.0: 0 różnic. Zapis przechowuje ich identyfikatory (`FORMAT-ZAPISU.md`).

Naprawione przy okazji:
* zdolności rasy i znaku zmieniały tylko wartość zmodyfikowaną, a w OpenMW zmieniają podstawową;
* postęp umiejętności w oknie statystyk zawsze pokazywał 0 %;
* pogoda dodana przez mod ginęła po wczytaniu gry.

### Cząstki
* `NiPlanarCollider`, `NiSphericalCollider` i `NiParticleBomb` – `mw_particle_sim.gd`.
* Miękkie cząstki – ustawienie `soft_particles`, domyślnie wyłączone jak w OpenMW.
* **Błąd portu:** około 100 systemów cząstek z emisją w pierścieniu lub stożku (lewitacja, przyzwania, para centurionów,
  iskry lawy i Sothy) wysyłało wszystkie cząstki jednym promieniem. Teraz rozkład kierunków jest taki jak w
  `ParticleShooter`. Komnata Sohleh, 8 ujęć: pikseli jaśniejszych niż 200 było 305–320, jest 25–63, w OpenMW 37–88.

### Ustawienia
Klasyfikacja wszystkich 482 ustawień: sekcja „Domknięcie stabilizacji” niżej i `USTAWIENIA-OPENMW.md`.
* Obraz: wygładzanie krawędzi, kontrast, gamma, numer ekranu, daleka mgła, trawa rozchylana nogami i poruszana wiatrem.
* Dźwięk i sterowanie: urządzenie dźwięku, słuchacz w kamerze, mnożnik osi Y.
* Rozgrywka: 21 ustawień z grupy `[Game]`, między innymi oznaczanie cudzych rzeczy i omijanie się postaci.

`clustered lighting` nie potrzebuje przełącznika: Forward+ Godota dzieli światła na klastry, a materiały portu liczą
wszystkie światła w zasięgu bez limitu na obiekt. MSAA zastępują FXAA i SMAA, bo mgła i postprocessing czytają bufor
bez wielu próbek.

Zmiana zachowania: postacie domyślnie nie omijają się nawzajem (`NPCs avoid collisions`), tak jak w OpenMW. Port omijał
je zawsze.

Naprawione przy okazji: klejnoty dusz z duszą sprzedawały się po cenie pustych, a handel i trening liczyły kupca bez
jego czarów, zaklętych rzeczy i zmęczenia.

### Dane gry
Baza została skopiowana (`base-pelna-przed-modele-0.3.2-2026-12-26`), potem odświeżona: 84 modele i 84 wypieczone sceny,
żaden inny plik się nie zmienił. Weryfikacja: 2887 komórek bazy i 9075 komórek profilu Tamriel Rebuilt zgodnych z danymi.

### Zapisy gry
Sprawdzone na kopiach narzędziem `save_compat.gd` (wczytanie, zapis bez upływu czasu, porównanie pól, drugi cykl):

| Zapis | Wynik |
|---|---|
| 3 zapisy użytkownika z listopada | bez ostrzeżeń i utraconych danych |
| Balmora i Seyda Neen, kod sprzed 0.52 | bez ostrzeżeń i utraconych danych |
| Firewatch z trzema modami, kod sprzed 0.52 | bez utraconych danych; stan Lua zmienia tylko kolejność kluczy i usunięty w 0.52 skrypt `combat/interface.lua` |
| ten sam zapis bez modów i znów z modami | obiekty modów wróciły, 4 ostrzeżenia o brakujących plikach |

W drugim cyklu zapisu żadne pole się nie zmienia (poza kolejnością kluczy w danych Lua). Znaleziony błąd: ciało aktora
bez animacji śmierci przesuwało się o 0,3 m przy każdym wczytaniu.

### Długie testy na Tamriel Rebuilt
Dwie sesje po 25 minut (9 miast, 7 wnętrz, rozmowy, walka, czary, zapis i odczyt):

| | Pętle | Czary | Walki | Zapisy i odczyty | Błędy stanu |
|---|---|---|---|---|---|
| Lua włączone | 17 | 102 | 17 | 17 | 0 |
| Lua wyłączone | 18 | 108 | 18 | 18 | 0 |

Sesje wykryły błąd silnika „Parameter "material" is null” przy zakładaniu zaklętych rękawic; jest naprawiony. W osobnym
przebiegu 108 czarów raz padł komunikat nawigacji Godota „Invalid navigation index”, bez skutku w grze i bez powtórki.

### Wydajność (RTX 5090, 1920×1080, bez V-Sync, profil Tamriel Rebuilt)
Komputer nie był wolny: działały na nim inne programy, zajmujące chwilami ponad 10 rdzeni. Dlatego wersja sprzed 0.52
(`17bc954b59`) i obecna działały jednocześnie, w tych samych warunkach, a miarą jest iloraz czasów klatki. Siedem par
przebiegów z Lua i siedem bez, po 24 s w mieście; część przebiegów nie ma wyniku dla wszystkich miast.

| Miasto | Najlepszy czas klatki teraz, z Lua | Teraz / przed 0.52, z Lua (mediana) | Najlepszy czas teraz, bez Lua | Teraz / przed 0.52, bez Lua (mediana) |
|---|---|---|---|---|
| Seyda Neen | 12,4 ms | 1,04 | 6,8 ms | 0,91 |
| Balmora | 11,8 ms | 0,99 | 7,1 ms | 0,85 |
| Firewatch (66 aktorów) | 20,5 ms | 1,02 | 13,8 ms | 0,94 |
| Narsis (225 aktorów) | 43,0 ms | 1,00 | 25,9 ms | 0,89 |

Bez Lua gra jest szybsza o 6–15 %. Z Lua wychodzi mniej więcej na zero, bo wbudowane skrypty 0.52 robią na klatkę więcej
niż w 0.51. Czas ogranicza procesor: karta potrzebuje około 1–3 ms. Podział klatki w Narsis z Lua (43 ms, najlepszy pomiar):

| Część | Przed 0.52 | Teraz |
|---|---|---|
| Lua | 9,2 ms | 11,5 ms |
| AI i nawigacja | 9,5 ms | 10,2 ms |
| skrypty MWScript | 7,5 ms | 4,9 ms |
| magia | 3,5 ms | 2,8 ms |
| animacje | 2,4 ms | 2,5 ms |

Zmiany:
* skrypty MWScript wykonywane co klatkę są tłumaczone na GDScript (`mw_script_compile.gd`). Wynik porównany
  z interpreterem na 5766 skryptach danych, bez różnic;
* tonięcie aktorów nad wodą nie jest liczone; Lua pyta o czary aktorów jednym wywołaniem na klatkę;
* `--lua-sample=N` – próbkowanie kodu Lua od N-tej sekundy (diagnostyka).

### Awaria przy podróży
Podczas pomiarów gra dwa razy przerwała działanie w trakcie podróży między miastami: raz wersja obecna, raz sprzed 0.52.
Przyczyna jest w Godocie 4.8: przy rysowaniu w osobnym wątku lista shaderów jest zmieniana bez blokady. Port przestał
zwalniać shadery materiałów, więc do tego nie powinno dochodzić (`GODOT-LISTA-SHADEROW-WATEK.md`).
Po poprawce: 96 podróży między czterema miastami bez awarii. Gdyby awaria wróciła, ustawienie „Rysowanie w osobnym
wątku” można wyłączyć.

### Sprawdzenie
Pełna regresja na końcowym kodzie: 246 kroków, wszystkie zaliczone, w tym 40 porównań Lua z OpenMW 0.52.0.

Port porównany też ponownie z zapisanymi wynikami OpenMW 0.52.0 na danych gry (53 przypadki MWScript i magii):
31 daje wynik identyczny z poprzednim, w 22 zmieniły się wartości losowe albo zależne od chwili odczytu (wielkości
efektów, trafienia, wędrówka).
Trasy AI po wyłączeniu domyślnego omijania się postaci: do celu dotarło 79 ze 105 NPC (OpenMW: 80, przed zmianą: 85),
wynik różny w 9 przejazdach (przed zmianą: 11). Osiągalność zgodna w 804 z 832 tras.

## Domknięcie stabilizacji (2026-12-26)

### Wszystkie 482 ustawienia
Poprzedni raport wymieniał 278 + 59 + 34 + 20 = 391. Pominął piątą grupę, 91 wewnętrznych parametrów silnika. Przegląd
pokazał też, że podział był miejscami błędny, więc został poprawiony (`USTAWIENIA-OPENMW.md`, z rozbiciem na sekcje):

| Grupa | Było | Jest |
|---|---|---|
| A – działa i da się zmienić | 278 | 207 |
| B – ten sam skutek innym mechanizmem albo stała równa domyślnej | 59 | 134 |
| C – działa tylko wartość domyślna OpenMW | 34 | 30 |
| D – brak funkcji | 20 | 39 |
| E – wewnętrzny parametr silnika OpenMW, nie dotyczy portu | 91 | 72 |

Skąd zmiany:
* 152 ustawienia `[Windows]` były w całości w grupie A, a port zapamiętywał tylko część okien. Teraz każde okno ma własny
  prostokąt (78 ustawień w A). Prostokąt maksymalizacji jest stały i równy domyślnemu (56 w B). Okna diagnostycznego F10
  i panelu shaderów F2 port nie ma (18 w D).
* 4 ustawienia (kontrast, gamma, urządzenie dźwięku, mgła mapy na HUD) działały, a były w C.
* 19 ścieżek modeli (`[Models]`) przeszło z E do B: port używa tych samych, stałych ścieżek.
* Próg drobnych obiektów w odbiciu wody był w A, a port go nie ma (D).
* 18 ustawień z grupy A ma w porcie inną wartość początkową (na przykład cienie i V-Sync włączone) – spis je zaznacza.

Błędy znalezione przy przeglądzie i naprawione:
* Argonianie pływali animacją Khajiitów – brakowało źródła `xargonian_swimkna`;
* tancerki w Suran nie miały własnego tańca (`xanim_dancinggirl`);
* okno pojemnika zapisywało położenie, ale go nie odtwarzało, a maksymalizacja nadpisywała zwykły rozmiar okna;
* okno towarzysza otwierało się w złym miejscu; rozmowa, alchemia, konsola i opcje nie miały zmiany rozmiaru.

### Wydajność: OpenMW 0.52.0 i port
Po raz pierwszy pomiar obu gier w tych samych warunkach: te same dane i trzy mody, to samo miejsce i kierunek patrzenia, południe, czyste niebo,
1920×1080, zasięg 7168 jednostek, bez cieni, shadera wody, trawy i V-Sync, ukryty ekran, jedna gra naraz. Trzy rundy na przemian, po 20 s
w każdym miejscu. Przyjęte są tylko przebiegi, w których inne programy zajmowały średnio poniżej 1,5 z 16 wątków procesora.
Narzędzia: `tools/perf_openmw.py` i `godot/tools/city_perf.gd`.

| Miasto | OpenMW 0.52.0 | Port z Lua | Port bez Lua | Port z Lua / OpenMW |
|---|---|---|---|---|
| Seyda Neen | 2,2 ms (p95 2,5) | 8,3 ms (11,8) | 4,6 ms (5,6) | 3,7× |
| Balmora | 2,2 ms (2,4) | 8,2 ms (11,5) | 4,4 ms (5,4) | 3,8× |
| Firewatch (66 aktorów) | 5,9 ms (7,0) | 15,8 ms (19,8) | 10,4 ms (12,5) | 2,7× |
| Narsis (225 aktorów) | 7,1 ms (8,3) | 29,1 ms (36,5) | 18,1 ms (21,2) | 4,1× |

Podane są mediany czasu klatki; OpenMW zawsze działa z Lua. Port jest więc 2,7–4,1 raza wolniejszy, choć w Narsis utrzymuje ok. 34 klatki na sekundę.
Ogranicza go wątek główny procesora. Zajmuje też więcej pamięci RAM: 2,3–3,5 GB danych Godota wobec 0,9–1,3 GB całego procesu OpenMW.

### Optymalizacja Lua, AI i MWScript
Ten sam pomiar dla kodu sprzed tej sesji (`aa7d4e2d93`) i obecnego, dwie rundy na wolnym komputerze, średnia z median klatki:

| Miasto | Z Lua: przed → teraz | Bez Lua: przed → teraz |
|---|---|---|
| Seyda Neen | 9,5 → 8,2 ms (−14 %) | 5,3 → 4,6 ms (−13 %) |
| Balmora | 9,9 → 7,5 ms (−24 %) | 5,2 → 4,4 ms (−15 %) |
| Firewatch | 18,5 → 15,8 ms (−15 %) | 12,0 → 10,7 ms (−10 %) |
| Narsis | 36,3 → 30,0 ms (−17 %) | 22,8 → 18,9 ms (−17 %) |

* Lua: stan aktorów sceny zbierany z gotowej listy, typy obiektów jako tabele tylko do odczytu (jak w OpenMW), krótsza droga
  pytań skryptów do gry.
* MWScript: gotowe opisy skryptów obiektów zamiast budowania co klatkę; częste funkcje (GetDistance, Random, PlayGroup, Rotate) wołane prosto.
* AI i magia: mniej powtórnych odczytów stanu i bez podwójnego kopiowania ekwipunku co klatkę.
* Animacje: postać z jedną animacją całego ciała (w Narsis prawie wszyscy w zasięgu) nie składa czterech warstw.

Mechaniki działają nie rzadziej niż dotąd. Aktorzy poza zasięgiem przetwarzania, z chorobą albo stałym zaklęciem, są teraz liczeni co klatkę, jak w
OpenMW (wcześniej co ósmą), a zmiana czarów lub ekwipunku ze skryptu działa u nich od razu. Co ósmą klatkę liczy się tylko odnowa kondycji
pozostałych niewidocznych aktorów, z sumą czasu.

Dalsze duże przyspieszenie wymaga przeniesienia AI i mostu Lua z GDScript do C++; to osobna praca.

### Tłumaczenie MWScript na GDScript
Trzy niezależne sprawdzenia:
* `test_script_compile`: 5766 skryptów Morrowinda, Tamriel Data i Tamriel Rebuilt, funkcje gry zastąpione rejestratorem,
  po 4 losowe stany: 0 różnic między interpreterem a tłumaczeniem;
* `test_script_live` (nowy): prawdziwe funkcje gry na prawdziwych obiektach. Skrypty lokalne i globalne z 18 miejsc (9 z modami, 9 z podstawowymi
  danymi) wykonane z tego samego stanu dwa razy, w wariantach: zwykła klatka, gracz przy obiekcie, aktywacja, zmiana komórki, losowe
  zmienne. 2924 pary przebiegów, porównany cały stan trafiający do zapisu: 0 różnic;
* 53 przypadki porównane z zapisanymi wynikami OpenMW 0.52.0, osobno interpreter i tłumaczenie: 38 ma identyczny wynik, w 15
  różnią się wartości losowe (wędrówka, trafienia, wielkości efektów, chwila odczytu). Dwa przypadki powtórzone po cztery razy w obu
  trybach dają ten sam zakres wyników.

Zapisy: tłumaczony skrypt zostawiał w zapisie puste wpisy zmiennych obiektów, które ich nie ustawiły. Nie zmieniało to gry, ale
`getSaveState` w Lua mógł uznać taki obiekt za zmieniony. Puste wpisy nie trafiają już do zapisu; format bez zmian.

### Pamięć RAM i karty w długich sesjach
`tools/leak_check.gd`: ta sama trasa (Firewatch, Narsis, Balmora i dwa wnętrza) w pętli, pomiar po każdym obiegu w tym samym
miejscu, rysowanie w osobnym wątku.

| | Obiegi | Podtrzymane shadery | Przyrost na obieg: RAM procesu | Pamięć karty |
|---|---|---|---|---|
| z obejściem błędu Godota | 16 | 58, bez zmian od pierwszego obiegu | 0,4 MB | 1,4 MB |
| bez obejścia (`--shader-pin=0`) | 16 | 0 | −5,2 MB | 0,0 MB |

Obejście trzyma więc stałą liczbę pustych materiałów i nie powoduje wycieku. Różnice przyrostów mieszczą się w wahaniach pomiaru.
Test wykrył za to inny wyciek: warstwy i kolejka animacji zwolnionych modeli trzymały się nawzajem, ok. 270 obiektów na
obieg trasy (ok. 50 na podróż). Jest usunięty; liczba obiektów stoi w miejscu.

### Długie sesje na końcowym kodzie
Tamriel Rebuilt, po 25 minut, jedna gra naraz, 9 miast i 7 wnętrz:

| | Pętle | Czary | Walki | Zapisy i odczyty | Błędy stanu | Komunikaty silnika |
|---|---|---|---|---|---|---|
| Lua włączone | 18 | 108 | 18 | 18 | 0 | 1 |
| Lua wyłączone | 19 | 114 | 19 | 19 | 0 | 0 |

Pamięć Godota rosła przez pierwsze 13 minut, gdy wczytywały się kolejne miasta, potem stała (5,2–5,6 GB). Pamięć karty: ok. 1,0 GB.

Sesja z Lua otworzyła 24 rozmowy i tylko 1 temat, bez Lua 25 rozmów i 46 tematów. To losowość, nie błąd: w osobnej próbie 12 postaci
z dwóch wnętrz miało w obu trybach tyle samo tematów, a to, które gracz zna, zależy od wylosowanego powitania. Tematy były więc w sesji z Lua słabo sprawdzone.

Zgodność zapisów powtórzona na ostatecznym kodzie: 3 kopie zapisów użytkownika, 2 zapisy starego kodu bez modów i 1 z modami, ten ostatni także
wczytany bez modów i ponownie z nimi. Bez błędów. W drugim cyklu różnią się tylko dane dwóch skryptów Lua z modów, jak w poprzednim sprawdzeniu.

**Nierozwiązane:** komunikat silnika „Invalid navigation index” pojawił się raz podczas czarów (wcześniej też raz). Pochodzi z wyszukiwania drogi w
Godocie; tamto jedno pytanie o drogę zostaje bez pełnego wyniku. Próba odtworzenia, 120 000 losowych pytań w Firewatch i Narsis, nie dała
żadnego błędu, więc przyczyna nie jest znana.

### Sprawdzenie
Pełna regresja na końcowym kodzie: 249 kroków (246 dotychczasowych i 3 nowe), wszystkie zaliczone. We wcześniejszym przebiegu nie przeszło
porównanie `api052`: przy zajętym procesorze sonda czytała zamek skrzyni, zanim minęło kilka klatek. Sonda czeka teraz także na
klatki; oczekiwane wyniki się nie zmieniły.
