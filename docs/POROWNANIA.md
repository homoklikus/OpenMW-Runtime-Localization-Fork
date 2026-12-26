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
