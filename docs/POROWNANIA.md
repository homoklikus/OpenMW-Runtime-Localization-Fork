# Porównania z OpenMW (stanowisko etapu 0)

Narzędzie: serwer MCP-openMW (`OpenMW RLF/MCP-openMW`) + profil **`openmwgodot`** (rodzaj `external`).

* `openmw_capture_plan` / `openmw_capture_start` z `profile_list=["official-ref", "openmwgodot"]` wybiera
  ujęcia (kamera, kierunek, pora, pogoda), robi zrzut w oryginalnym OpenMW, potem w OpenMWGodot, i liczy
  metryki (różnica obrazu RGB, udział pikseli roślinności) oraz arkusze obok siebie.
* Po stronie gry: `tools/capture_godot.py` – dla każdego ujęcia uruchamia Godota w trybie zrzutu
  (`main.gd`: `--camera --look --hour --weather --fov --screenshot`), wynik `shot-<id>.png` + `result.json`.
* Konwencja kamery jak w API Lua OpenMW: yaw = kurs (0 = +Y MW, rośnie w stronę +X), pitch > 0 = w dół;
  pole widzenia 60° pionowo, 1920×1080, 12:00, czyste niebo.
* Wyniki zostają lokalnie: `OpenMW RLF/Raporty/mcp/zrzuty/<przebieg>/` (zrzuty z prawdziwych danych nie
  trafiają do repozytorium).
* Serwery MCP uruchamiane przez Claude Desktop potrzebują zmiennych ekranu (`DISPLAY`, `XAUTHORITY`,
  `WAYLAND_DISPLAY`, `XDG_RUNTIME_DIR`) w sekcji `env` wpisu w `claude_desktop_config.json`.

Zgodnie z planem (rewizja 2.0, §2.7 i §6): porównania wizualne są **referencyjne** – nie blokują rozwoju
progami podobieństwa obrazu. Zgodność obowiązkową (dane, rozmieszczenie, ID, mechanika, skrypty, zapisy)
sprawdzamy liczbowo (np. `openmw_remiros_compare`, porównania rekordów).

## Ujęcia NPC (etap 2d, MCP-openMW 0.9.0)

* `openmw_capture_npcs(cells=["-2,-9","-3,-2"], start=True)` – kamera przed każdym NPC (do 4 na komórkę albo
  lista `npcs`), w odległości 230 jednostek, pole widzenia 55°. W OpenMW aktor jest na czas ujęcia **zamrażany**
  (skrypt `actor.lua`: bez pakietów AI, bez ruchu, teleport na pozycję z danych) – jak w porcie, gdzie NPC stoją.
  Pozy mogą się różnić (zamrożona klatka chodu albo pływania) – porównanie dotyczy wyglądu i ekwipunku.
* Kolejka ujęć: plik `Raporty/mcp/zrzuty/kolejka-ujec.json` (`{"shots": [...]}`) zastępuje ujęcia następnego
  `openmw_capture_start` – np. ujęcia wyliczone skryptem, bez restartu serwera MCP; po użyciu plik trafia do
  katalogu przebiegu.
* Zrzuty Godota są robione bez vsync: przy zablokowanym ekranie kompozytor dławi klatki okna z vsync.

## Porównania audytu 2026-12

* `tools/openmw-xvfb/mwscript_cases/aud_*.json` (40) – MWScript na danych gry: walka, magia, obiekty, teleporty, więzienie.
* `tools/lua_compare/cases/audit_*.json` (7) – Lua z `--real-cfg` (konfiguracja OpenMW tylko do odczytu, wyniki lokalnie):
  `cells`, `actors`, `combat`, `paths`, `objects`, `respawn`, `creature_speed`. W zestawie testów na danych syntetycznych
  działają `objects` i `respawn`.
* Diagnostyka portu: `MWGODOT_TRACE=id,id` – co 0,5 s położenie, pakiety AI i zderzenia aktorów o tych rekordach;
  `MWGODOT_STALL_DUMP=s` – utrata zdrowia gracza, przyczyna długiej pauzy i zrzut stosu przy zawieszeniu.
* Przypadki losowe (walka, ucieczka, efekty z losową wielkością) porównuje się rozkładem, nie wartość po wartości.

## Narzędzia części 2 audytu (2026-12-24)

* **Ziarno i powtórzenia**: `lua_compare.py … --seed N`, `--runs N` (N przebiegów z ziarnami 1…N i statystyka);
  `RUNS=8 mwscript_case.sh PRZYPADEK.json stats [ekran]`; port: `--seed=N`.
* `tools/compare_stats.py --a … --b …` – pola stałe porównywane wprost, losowe testem permutacyjnym (średnia i rozkład,
  poprawka Holma), z podaną najmniejszą wykrywalną różnicą. W OpenMW ziarno nie zmienia wszystkiego: np. broń z list
  losowych strażników jest za każdym razem ta sama – takie źródła losu trzeba wyrównać w sondzie.
* `tools/compare_routes.py omw.log godot.log` – wynik `det_routes`: osiągalność, długość tras, przejazdy.
* `tools/visual_compare.py shots|omw|port|compare` – te same ujęcia w obu silnikach, metryki liczbowe. Gracz staje poza
  kadrem (OpenMW rysuje jego ciało także przy kamerze statycznej). Pogodę z cząstkami porównywać po kilku zrzutach.
* `godot/tools/long_session.gd` – długa sesja (wnętrza, rozmowy, podróże, walka, czary, zapis i odczyt) z pomiarem każdej
  klatki i sprawdzeniem stanu po odczycie.
* Przypadki Lua: `det_creature_motion`, `det_creature_fly`, `det_routes`, `npc_brawl`, `held_lights`, `inv_stacks`,
  `switches`, `alt_npc_ai`, `alt_save_load`, `alt_sound`, `det_ai052`. MWScript: `det_travel_start`.

## Losowe sytuacje (2026-12-27)

Dotychczasowe przypadki sprawdzały wybrane mechaniki. Losowe łączą je tak, jak gracz: ta sama sonda Lua losuje sytuacje
własnym generatorem, więc OpenMW 0.52 i port dostają identyczny ciąg zdarzeń na danych gry.

| Przypadek | Co losuje | Co porównuje |
|---|---|---|
| `random_state` | wnętrze ze spokojnymi NPC, poziom, atrybuty, umiejętności, gildie, zadania, grzywna, 2–6 przedmiotów, sześć rozmów, trzy czary | statystyki, udźwig, prędkości, działające czary i efekty, ekwipunek, postawa, wybrane powitanie |
| `random_world` | komórka (wnętrze albo świat), sześć aktywacji | wszystkie obiekty komórki po uruchomieniu skryptów, okna, zabrane rzeczy, zawartość pojemników, grzywna, miejsce gracza |
| `random_move` | start w celu losowych drzwi, kierunek, bieg, skradanie, skok, skręt, krok w bok, atrybuty | położenie, prędkość, podłoże, pływanie i zdrowie co sekundę przez 4 s |
| `random_ai` | wnętrze, dwóch aktorów i jedno z poleceń: atak na gracza, bójka, podążanie, podróż, wędrówka, przestępstwo gracza | pakiet AI, cel, broń, czar, postawa, zdrowie, przebyta droga i położenie po 12 s |

* Uruchomienie: `lua_compare.py omw|godot … --case random_state --scenario N --count M --seed S`; scenariusz ustala sytuacje,
  ziarno – losowość silnika. OpenMW uruchamia się trzy razy z różnymi ziarnami.
* `tools/random_report.py omw_a.json omw_b.json omw_c.json port.json` pokazuje tylko pola, które we wszystkich przebiegach
  OpenMW są takie same, a w porcie inne. Reszta to losowość samego OpenMW.
* W raporcie zostają trafienia przypadku: powitania z `Random100`, ekwipunek NPC z list losowych, udane i nieudane
  zjedzenie składnika. Trzy przebiegi mogą mieć ten sam wynik rzutu, a port inny.

### Różnice znalezione i poprawione

| Obszar | Co było inaczej niż w OpenMW 0.52 |
|---|---|
| ruch | własny poślizg i stopień zamiast `MovementSolver`/`Stepper`; teraz przeniesiony cały algorytm (`gdextension/src/actor_body.cpp`): stopnie, szczeliny, `unstuck`, `traceDown`, bryła w osiach świata |
| ruch | skok nie zachowywał rozpędu poziomego; skradający się mógł skakać; bieg ze skradaniem dawał prędkość biegu; skok w wodzie wynurzał |
| ruch | trawa, liny i lampiony ze znacznikiem `NC` zatrzymywały aktorów, gdy scena była wypieczona przed obsługą znacznika (907 brył w danych użytkownika) |
| ruch | gracz zagłębiony bokiem w ścianie po przejściu przez drzwi spadał przez podłogę |
| obiekty | obiekt obracany skryptem albo prowadzony przez AI tracił skalę z danych |
| złoto | stos `gold_025` o liczbie 25 dawał 625 monet; upuszczone złoto nie zmieniało wyglądu z liczbą |
| okna | rozmowa zamknięta przez Lua w trakcie pytania zostawiała `MenuMode = 1`: strażnicy nie zaczynali rozmowy, łóżka nie działały; okna tworzenia postaci nie były trybami GUI |
| rozmowy | warunki ubioru, trafień przyjaciela, chorób, zdrowia i poziomu rozmówcy, reakcji frakcji, pogody i komórki; kara za dobytą broń |
| magia | Dispel, Lock/Open na aktorach, broń przywołana, Charm, Recall, stałe Fortify Health/Magicka/Fatigue, usuwanie efektu z Lua |
| przedmioty | broń dwuręczna i tarcza razem, dwa jednakowe pierścienie, tożsamość podniesionego przedmiotu w Lua |
| upadek | za duże obrażenia od upadku nie powalały gracza; NPC i stworzenia nie traciły zdrowia od upadku |
| pogoda | teleport do innego regionu zostawiał poprzednią burzę (i jej wpływ na chód) na czas przejścia; `ChangeWeather` nigdy nie wygasał; komórka bez regionu zmieniała pogodę |
| NPC | skradający się NPC: prędkość × `fSneakSpeedMultiplier` i animacje `sneak…`/`idlesneak`; udźwig 0 nie zeruje wzoru prędkości |

Druga seria (2026-12-28):

| Obszar | Co było inaczej niż w OpenMW 0.52 |
|---|---|
| walka | czar rzucony przez NPC albo stworzenie nie wywoływał odwetu ofiary; teraz każdy szkodliwy efekt liczy się jako trafienie |
| walka | na początku walki NPC dobywał broni, nawet gdy pierwszą akcją był czar – musiał ją schować i rzucał ok. 0,7 s później |
| walka | niedwunożne stworzenie bez animacji cofania stało w miejscu, gdy miało odsunąć się w trakcie czaru |
| listy stworzeń | lista wskazująca NPC nie dawała nikogo (zabójcy Mrocznego Bractwa na dziedzińcu Moril Manor) |
| AI | ryby i inne stworzenia tylko wodne albo tylko latające szukały drogi po siatce nawigacji; głęboko pod powierzchnią jej nie znajdowały i uciekały zamiast atakować |
| AI | uniki przy utknięciu szły po kolei w siedmiu kierunkach; w 0.52 zawsze w lewo do przodu (`ObstacleCheck` nie zapisuje nowego kierunku) |
| strażnicy | po rozpoczęciu rozmowy o grzywnie strażnik w tej samej klatce dostawał nowy pościg |
| kolizje | lawa i gorący olej (`AvoidNode`) były twardą podłogą; teraz omija je tylko siatka nawigacji |
| kolizje | nachodzący na siebie aktorzy wciskali się w podłogę i podskakiwali; teraz jak w `ActorConvexCallback`: zatrzymuje tylko ruch poziomy w swoją stronę |
| kolizje | rogi brył zaokrąglane przez Jolt, start pod belką albo w drzwiach, głębokie zagłębienie w zboczu |
| AI | podążający stawali za blisko; eskorta bez celu i między komórkami; zasięg wędrówki zostawał z poprzedniego pakietu |
| AI | powitanie bez animacji `idle2`, wędrówka w trakcie powitania; królowa kwama przesuwana mimo braku ruchu |
| AI | spacer przy braku siatki ścieżek szedł prosto do przypadkowego punktu; teraz do punktu osiągalnego po siatce nawigacji |
| Lua | przedmioty ze skryptem są osobnymi obiektami; prędkości niewczytanych aktorów; puste `idle` pakietu Wander |

### Znane różnice, które zostają

* W OpenMW animacja bezczynności przesuwa położenie aktora o kilka–kilkadziesiąt jednostek w tę i z powrotem; w porcie widać to
  tylko w pozie (poza stworzeniami, których korzeń naprawdę idzie). Dlatego postać postawiona w ścianie jest w OpenMW wypychana
  od razu, a w porcie przy pierwszym ruchu.
* Skok przy samej ścianie w OpenMW czasem się nie udaje (inny punkt styku w Bullet).
* Bryły zderza Jolt, nie Bullet: przy zaczepieniu o krawędź albo szczelinę tor ruchu potrafi się rozejść o kilkadziesiąt jednostek.
* Zdarzenie okna „Loading” w środku gry pojawia się w OpenMW, gdy silnik czeka na siatkę nawigacji – w innych chwilach niż w porcie.

### Wyniki końcowe

Dane gry użytkownika, OpenMW 0.52 trzy razy, port raz; po 40 sytuacji na scenariusz.

| Przypadek | Wynik |
|---|---|
| `random_state` 6 | 10838 zgodnych, 15 różnych: wynik rzutu przy zjedzeniu składnika, wzór prędkości przy udźwigu 0 (poprawiony), efekt czaru w zatrzymanym świecie |
| `random_state` 7 | 3824 zgodne, 1 różna: broń przywołana u NPC w zatrzymanym świecie (3 sytuacje pominięte – próba nie kończy się też w OpenMW) |
| `random_world` 5 | 4628 zgodnych, 6 różnych: długość kwestii mówionej (OpenMW bez dźwięku kończy ją od razu) i zdarzenie „Loading” |
| `random_world` 6 | 3840 zgodnych, 15 różnych: złoto o nominale > 1 jako jedna sztuka (poprawione po tym przebiegu), stosy przedmiotów ze skryptem, „Loading” |
| `random_move` 1 | rozbieżne 30 z 40 przed zmianami, 3 z 40 po (jeden z późniejszych przebiegów, z inną pogodą: 7) |
| `random_move` 2 | 17 z 40 → 5 z 40 |
| `random_move` 3 | 10 z 40 → 6 z 40 |

Druga seria (nowe zestawy, wynik na końcowym kodzie):

| Przypadek | Wynik |
|---|---|
| `random_state` 8 | 19931 zgodnych, 87 różnych: rzuty (składniki, czary, powitania z `Random100`) i prędkość niewczytanego aktora (poprawiona) |
| `random_state` 9 | 3673 zgodne, 6 różnych: `Random100` i losowe obrażenia miny (jedna sytuacja pominięta – próba nie kończy się też w OpenMW) |
| `random_world` 7 i 8 | 3823 i 4362 zgodnych, 3 i 1 różna: zdarzenie „Loading” |
| `random_move` 4, 5, 6 | rozbieżne 4, 9 i 3 z 40: stworzenie na drodze albo trafiające gracza, skok przy ścianie, klin między skałą a zboczem, w którym OpenMW się zatrzymuje |
| `random_ai` 3, 4, 5 | 1399, 1396 i 1400 pól zgodnych, 40, 42 i 40 różnych |

W `random_ai` walka i wędrówka zależą od rzutów, więc sama liczba różnic niewiele mówi: przed poprawkami było 49, 40 i 34. Błędy
znajdowało porównanie kilku przebiegów portu z różnymi ziarnami (co jest inne **zawsze**), a potem ślad co 0,25 s. Wydajność w Balmorze, Firewatch
i Narsis bez pogorszenia (238–253, 123–146 i 85–86 FPS). Losowość sprawdzona osobno: w 193 przypadkach NPC po 25 s od wejścia do komórki ruszyło 70 w OpenMW i 65 w porcie.

`random_move`: tor „rozbieżny” to różnica ponad 25 j. po którejś sekundzie, większa niż rozrzut samego OpenMW. Trasy NPC (`det_routes`):
czas przejazdów bliżej OpenMW niż przed zmianą, pojedyncze przejazdy kończą się inaczej (4 z 14 miejsc). Prędkości stworzeń
(`det_creature_motion`): 1 ze 139 ponad 3 % od OpenMW (wcześniej 3). Wydajność w Balmorze, Firewatch i Narsis bez zmian.
