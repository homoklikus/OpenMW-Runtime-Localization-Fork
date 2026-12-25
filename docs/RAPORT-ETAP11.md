# Raport etapu 11 – obsługa modów (OpenMWGodot, Godot 4.8-stable)

Polecenie: 2026-12-18 13:38. Odniesienie: OpenMW 0.51.0 (`openmw-0.51.0`, kod w `OpenMW RLF/OpenMW/repo`,
czytany tylko do porównania). Etap nie obejmuje modernizacji grafiki ani interfejsu. Push – użytkownik.

Zasady etapu: dane gry i konfiguracja użytkownika tylko do odczytu; mody testowe w katalogach roboczych poza
repozytorium (nie trafiają do repozytorium ani raportów); gra bez modów działa jak przed etapem (profil bez modów =
sama konwersja bazowa).

## 1. Audyt obsługi modów względem OpenMW 0.51 (stan na `c7dbd5811e`, przed zmianami etapu)

Źródła audytu: kod portu (konwerter `converter/mwconv`, `converter/mwcore`, launcher, gra `godot/scripts`) i kod
OpenMW 0.51 (`apps/openmw/mwworld/esmstore.cpp`, `esmloader.cpp`, `store.cpp`, `components/vfs`,
`apps/openmw/mwrender/animation.cpp`). Oznaczenia: **działa** – zachowanie jak w OpenMW (potwierdzone kodem
i istniejącymi testami), **częściowo** – działa z odstępstwem opisanym w kolumnie, **brak** – nie ma.

### 1.1 Pliki zawartości, kolejność, zależności

| Funkcja | OpenMW 0.51 | Port przed etapem | Stan |
|---|---|---|---|
| ESM/ESP TES3 | `EsmLoader::load`, kolejność z `content=` | `world.load_world` w kolejności z konfiguracji | działa |
| `.omwaddon` / `.omwgame` (format TES3) | jak ESM/ESP; `.omwgame` = plik gry | czytnik umie, ale instalator modów rejestruje tylko `.esm`/`.esp` | częściowo |
| Kolejność ładowania | dowolna kolejność z `content=` (launcher sortuje wg zależności) | wymuszone: wszystkie ESM przed wszystkimi ESP, w obrębie moda alfabetycznie; brak kolejności na poziomie wtyczek | częściowo |
| Włączanie pojedynczych wtyczek moda | tak (lista Data Files) | nie – mod włącza wszystkie swoje ESP/ESM (mody z wariantami wtyczek nie dają się poprawnie ustawić) | brak |
| Brakujący master / zła kolejność | wyjątek „asks for parent file … wrong order” – gra nie startuje | konwerter tylko ostrzega i konwertuje dalej; launcher blokuje przy brakujących (nie przy złej kolejności z bazy) | częściowo |
| Rekordy z flagą Ignored (0x1000) | pomijane | wczytywane | brak |
| Usuwanie rekordu | tylko podrekord `DELE` | `DELE` **lub** flaga nagłówka 0x20 (OpenMW jej nie używa) | częściowo |
| Nieznany typ rekordu | wyjątek – plik się nie wczytuje | pomijany po cichu | częściowo |
| Rekord `LUAL` (skrypty Lua w omwaddon) | `mLuaContent` | pomijany | brak (Lua – § 1.5) |
| Rekordy ESM4 (TES4) | czytnik ESM4 | brak | poza zakresem (mody Morrowinda to TES3) |

### 1.2 Nadpisywanie, usuwanie, scalanie

| Funkcja | OpenMW 0.51 | Port | Stan |
|---|---|---|---|
| Nadpisanie rekordu | cały rekord z późniejszego pliku (`insert_or_assign`) | cały rekord (`records.merge`, `objects`) | działa |
| Usunięcie rekordu | `eraseStatic` | `pop` | działa (z odstępstwem flagi 0x20 – § 1.1) |
| Komórka: nagłówek | `mData` i `mName` z ostatniego pliku, pozostałe podrekordy nadpisywane, gdy są | jw. (`_merge_cell`) | działa |
| Komórka: referencje | po RefNum (plik + indeks), późniejszy plik wygrywa, `DELE` usuwa | po „plik#refnum” | działa |
| Przeniesione referencje (MVRF) | `handleMovedCellRefs`, scalanie przy konflikcie | przenoszenie między komórkami | działa |
| Usunięcie komórki | cała komórka | cała komórka | działa |
| Dialogi (DIAL/INFO) | INFO wstawiane wg PNAM, ponowny DIAL dopisuje, `DELE` | `dialogue.DialogueStore` (wg infoorder.hpp) | działa |
| INFO na początku pliku bez DIAL | dopisywane do dialogu z poprzedniego pliku | gubione (bieżący dialog zerowany na początku każdego pliku) | brak |
| Rekordy zerujące bieżący dialog | tylko rekordy ze sklepu, nieusunięte; MGEF/SKIL/LUAL/INFO nie zerują | każdy inny rekord | częściowo |
| Listy poziomowane | bez scalania (cały rekord) | bez scalania | działa |
| Walidacja po wczytaniu (`ESMStore::validate`) | NPC z brakującą frakcją/klasą/rasą/skryptem poprawiane, stworzenia bez skryptu, efekty czarów z błędnymi argumentami, klucze (flaga Key przedmiotów otwierających drzwi) | brak | brak |

### 1.3 Zasoby (VFS)

| Funkcja | OpenMW 0.51 | Port | Stan |
|---|---|---|---|
| Kolejność | najpierw archiwa (ostatnie wygrywa), potem katalogi danych (ostatni wygrywa) | jw. (`Vfs.from_install`) | działa |
| Indeksowane katalogi | wszystkie pliki katalogu danych | tylko `meshes textures icons bookart splash localization sound music video` | częściowo (`fonts`, `animations`, `l10n`, `scripts`, `mygui`, `shaders` pomijane) |
| BSA Morrowinda (0x100) | tak | tak | działa |
| BSA skompresowane (TES4 v103/104/105) i BA2 | tak (`makeBsaArchive`) | błąd „nieobsługiwana wersja BSA” | brak |
| Tekstury DDS/TGA/BMP, zamiana rozszerzenia na .dds | tak | tak | działa |
| Nowe modele, tekstury, dźwięki, muzyka, filmy | z VFS | z VFS, konwersja zasobów różnych od bazy | działa |
| Animacje `.kf` obok modelu (`x<model>.kf`) | tak | tak | działa |
| Dodatkowe źródła animacji (`animations/<kf>/…`, ustawienie `use additional anim sources`, w profilu odniesienia włączone) | tak | brak | brak |
| Konfiguracja przejść animacji (`animations/animation-config.yaml`, `.yaml` obok `.kf`) | tak | wartości wbudowane | brak |

### 1.4 Zawartość z modów w grze

| Funkcja | Port | Stan |
|---|---|---|
| Nowe komórki, NPC, stworzenia, przedmioty, dialogi, zadania, listy poziomowane | z eksportu świata profilu (`world/`) – ten sam kod co dla gry podstawowej | działa (sprawdzone w testach na danych syntetycznych `mwg_synthtown_patch*.esp`) |
| Skrypty MWScript z modów | kompilowane w konwersji jak skrypty gry; przy błędzie kompilacji wiersz z błędem pomijany, reszta skryptu wykonywana (OpenMW: skrypt z błędem nie jest wykonywany wcale – `ScriptManager::run`); operatory porównania inaczej niż `Compiler::Scanner` (`<==` – błąd zamiast `<=` z ostrzeżeniem, `<>` jako `!=` zamiast `<`) | częściowo – § 9 |
| Wtyczki roślinności (`groundcover=`) | osobna lista | działa |
| Lokalizacja YAML forka RLF | tak | działa |

### 1.5 Formaty i rozszerzenia OpenMW oraz inne silniki

| Funkcja | Port | Stan |
|---|---|---|
| Lua OpenMW (`.omwscripts`, `scripts/`, `LUAL`, `l10n/`) | brak środowiska Lua i API `openmw.*` | brak – § 5 |
| MWSE (`MWSE/mods/**.lua`, `MWSE-*.dll`) | — (OpenMW też nie obsługuje) | brak – § 5 |
| MGE XE (shadery, daleki ląd MGE, `MGE XE/`) | — (OpenMW też nie obsługuje) | brak – § 5 |
| Post-processing `.omwfx`, czcionki `.omwfont` | poza zakresem etapu (grafika/interfejs) | brak |

### 1.6 Profil, konwersja, zapisy

| Funkcja | Port | Stan |
|---|---|---|
| Profil z modami = nakładka na konwersję bazową (tylko zasoby różne od bazy) | tak (`--base-out`) | działa |
| Konwersja przy instalacji jednego moda | zasoby: tylko nowe/zmienione; świat (wszystkie ESM/ESP) – parsowany i eksportowany od nowa | częściowo – § 3 |
| Włączanie, wyłączanie, kolejność modów w launcherze | tak (cały mod) | częściowo (bez wtyczek) |
| Zapis gry: lista zawartości, ostrzeżenia przy brakującej/dodanej wtyczce, stan obiektów | ostrzeżenia tylko w wyniku funkcji (gracz ich nie widzi), wczytanie bez pytania; OpenMW pyta (Yes / Copy / No) | częściowo – § 10 |
| Zasoby bazy w profilu z modami (animacje postaci, tekstury interfejsu, nieba, cząsteczek, kursora, książek, opadów) | część odczytów tylko z katalogu profilu – w profilu z modami (nakładka bez zasobów bazy) brak animacji NPC i tekstur | brak (błąd) – § 11 |
| Gra bez modów | profil bez modów → sama baza | działa |

## 2. Pliki zawartości i rekordy – poprawki (część 1)

Wszystkie poprawki wg kodu OpenMW 0.51 (odwołania w komentarzach kodu), testy w
`converter/tests/test_mods_content.py`:

| Poprawka | OpenMW 0.51 | Test |
|---|---|---|
| Rekord usuwany tylko podrekordem `DELE`; flaga nagłówka 0x20 nie usuwa | `load*.cpp` (`SREC_DELE`), `FLAG_Deleted` używane tylko przez esmtool | `test_delete_only_by_dele_and_ignored_flag` |
| Rekordy z flagą Ignored (0x1000) pomijane w całości | `ESMStore::load` | jw. |
| Bieżący dialog wspólny dla wszystkich plików (INFO na początku pluginu dopisywane do ostatniego dialogu poprzedniego pliku); rekordy usunięte, MGEF, SKIL, LUAL, FILT, DBGP nie zerują bieżącego dialogu | `EsmLoader::mDialogue`, `ESMStore::load` | `test_dialogue_continues_across_files` |
| Master brakujący lub wczytywany później – konwersja przerwana (kod 4, zdarzenie `error`), bez zapisu świata | `EsmLoader::load` („asks for parent file …”) | `test_content_problems_missing_and_order`, `test_unknown_record_and_cli_refuses` |
| Nieznany typ rekordu – konwersja przerwana | `ESMStore::load` („Unknown record”) | `test_unknown_record_and_cli_refuses` |
| Walidacja po wczytaniu: NPC bez frakcji (frakcja i ranga wyzerowane), klasy, rasy (pierwsza wczytana), skryptu; stworzenia bez skryptu; efekty czarów i zaklęć bez MGEF usuwane, argument atrybutu/umiejętności tylko dla efektów, które go przyjmują; przedmioty MISC wskazane jako klucz w referencjach dostają flagę klucza (wykrywanie kluczy) | `ESMStore::validate`, `countAllCellRefsAndMarkKeys` | `test_validate_like_esmstore` |
| BSA w formacie TES4 (103/104/105; zlib, LZ4 dla 105 z modułem `lz4`, nazwy plików w danych) | `makeBsaArchive`, `CompressedBSAFile` | `test_compressed_tes4_bsa` |

Poprawki zapisywane w `world/manifest.json` (`validation`). Wersja eksportu świata 25. Test `test_records` miał
NPC z rasą i klasą spoza danych testu – dodane rekordy (oczekiwania testu bez zmian).

## 3. Mody w launcherze i profilu (część 1)

* Instalator rejestruje `.esm`, `.esp`, `.omwaddon`, `.omwgame` (wcześniej tylko `.esm`/`.esp`); `.omwgame` jak
  plik gry (master).
* Profil: `plugin_order` (jawna kolejność ładowania) i `disabled_plugins` (wyłączone warianty). Kolejność domyślna
  jak dotąd (mastery, potem pozostałe; mody w kolejności profilu), następnie każdy plugin za swoimi masterami
  (stabilne sortowanie zależności jak w launcherze OpenMW). Wyłączony master → brakujące zależności (konwersja
  zablokowana, jak OpenMW, który takiego zestawu nie wczyta). Podpis zestawu obejmuje końcową listę i kolejność.
* Strona „Mody”: lista pluginów w kolejności ładowania z polami wyboru (pliki gry zawsze włączone – gra bez modów
  działa), ▲/▼, „Sortuj wg zależności”, ostrzeżenia o pluginach przesuniętych za mastery i o częściach modów,
  których port nie wykonuje (Lua OpenMW, MWSE, MGE XE, `.omwfx`, `.omwfont`).
* Mody wielofolderowe (układ „00 Core”, „01 Opcja (N)” – np. Potential Character Progression; w OpenMW każdy
  folder to osobny wpis `data=`): instalator rozpoznaje sąsiednie foldery danych, folder główny jest włączony, pozostałe
  zapisane w `mod.json` (`alt_roots`) z własnymi pluginami, archiwami i cechami; wybrane foldery (`extra_roots`,
  zapis atomowy) dokładają katalog danych i pluginy za folderem głównym. W launcherze – lista „Foldery dodatkowe moda”
  w szczegółach moda (widoczna tylko dla modów wielofolderowych). Wcześniej instalator brał tylko pierwszy folder.
* Testy: `test_mod_variants_order_and_features`, `test_profile_keeps_plugin_settings`, `test_multi_folder_mod`
  (mwcore), `test_mod_plugin_variants_and_order`, `test_mod_multi_folder_roots` (launcher, prawdziwe okno Qt).

## 4. Konwersja przyrostowa moda – świat profilu jako nakładka

Przed etapem: instalacja moda konwertowała tylko nowe/zmienione zasoby (modele, tekstury), ale świat profilu
(wszystkie komórki, teren, rekordy – 367 MB przy pełnej grze, ~17 s) był zapisywany w całości w katalogu profilu.

Teraz (`WorldOverlay` w konwerterze, `MWWorldDB.world_path` w grze):
* plik świata identyczny z plikiem konwersji bazowej (ta sama ścieżka, te same bajty) nie jest zapisywany w profilu
  – gra czyta go z bazy; `index.json`, `manifest.json`, `objects.json` zawsze w profilu;
* katalogi z plikami zależnymi od siebie (`flora/`, `distant/`, `map/`) – w profilu w całości albo wcale;
* pliki z poprzedniego zestawu modów, których nowy zestaw nie zmienia, są usuwane z profilu (bez pozostałości);
* nowy eksport bazy wymusza nowy eksport profilu (klucz eksportu zawiera stan bazy).

Test: `test_plan_status_and_overlay` (mod bez komórek → w profilu żadnej komórki; mod zmieniający jedną komórkę →
dokładnie ta komórka; powrót do poprzedniego zestawu → komórka usunięta), launcher z prawdziwym Godotem
(`test_real_godot_game_and_editor`: gra wczytuje komórki z bazy przy nakładce bez komórek).

Dźwięki, głosy i muzyka były kopiowane do każdego profilu w całości (przy grze z dodatkami ~0,2 GB i większość czasu
konwersji profilu). Teraz plik identyczny z kopią w bazie (rozmiar i czas modyfikacji źródła) nie jest kopiowany –
gra czyta go z bazy; kopia z poprzedniego zestawu modów jest usuwana z profilu (`_copy_vfs`, licznik „z bazy”).

**Pomiar na prawdziwych danych (maszyna użytkownika, VM 2 rdzenie, 3 GB RAM; dane gry tylko do odczytu):**
konwersja bazowa Morrowind + Tribunal + Bloodmoon z jedną komórką („Vivec, Arena Hidden Area”, 823 modele,
2736 tekstur) – 150 s; profil z modem Dynamic Morag Tong Armor (§ 6) na tej bazie:

| | przed poprawką dźwięków | po |
|---|---|---|
| modele / tekstury do konwersji | 11 / 10 (822 / 2736 z bazy) | 11 / 10 |
| dźwięki skopiowane | 599 + 6447 głosów + 18 utworów | 0 (wszystkie z bazy) |
| czas | 161 s | 17 s (wczytanie ESM/ESP ~6 s) |
| rozmiar profilu | 261 MB | 30 MB (świat 29 MB: 10 plików różnych od bazy) |
| ponowne uruchomienie bez zmian | – | 2,7 s („świat bez zmian”) |

Pełna konwersja bazowa użytkownika (`MorrowindGoDot/base`) ma eksport świata w wersji 24. Profil z modami na niej
działa (nakładka zapisuje każdy plik różny od bazy), ale będzie większy, dopóki baza nie zostanie ponownie
wyeksportowana w wersji 26 (sam świat, zasoby bez zmian, ~20 s na maszynie użytkownika) – nie uruchamiałem tego bez
zgody.

## 5. Mody Lua OpenMW, MWSE i MGE XE – zakres zgodności

Ocena na podstawie kodu portu, kodu OpenMW 0.51 i testów z prawdziwymi modami (§ 6). Nie zakładam zgodności bez
testu – każdy wiersz mówi, co sprawdzono.

**Lua OpenMW (`.omwscripts`, `scripts/**.lua`, rekord `LUAL`, `l10n/`)** – **niezgodne (brak środowiska)**. Port
nie ma interpretera Lua ani API `openmw.*` (core, types, world, self, nearby, ui, input, storage, async, interfaces,
zdarzenia, zapis stanu skryptów w zapisie gry). Konwerter wczytuje pliki zawartości takich modów (rekord `LUAL` nie
zatrzymuje wczytywania, `.omwaddon` jak ESP), launcher wykrywa część Lua i ostrzega („Nieobsługiwane: skrypty Lua
OpenMW…”). Skutki sprawdzone na prawdziwych modach:
* Dynamic Morag Tong Armor – część ESP działa w porcie (nowe zbroje, części ciała, modele i tekstury, zmieniony NPC
  Rogdul gro-Bularz nosi nowy zestaw – § 6); rozdawanie zbroi pozostałym członkom Morag Tong (skrypt Lua) nie działa.
* Potential Character Progression – plik `.omwaddon` zeruje mnożniki atrybutów przy awansie (`iLevelUp01Mult` …
  `iLevelUp10Mult` = 0) i zmienia `iLevelupTotal`, a nowy system awansu jest w Lua. Port wczytuje GMST wiernie, więc
  **bez Lua mod psuje rozwój postaci** – przykład, dlaczego ostrzeżenie launchera jest konieczne. Takie mody nie
  powinny być włączane w porcie.
Pełna obsługa Lua to osobny duży etap (osadzenie Lua/LuaJIT przez GDExtension, API OpenMW, izolacja skryptów
lokalnych/globalnych/gracza/menu, serializacja, interfejs) – nie w zakresie etapu 11.

**MWSE (`MWSE/`, `MWSE-*.dll`)** – **niezgodne i nie do uzyskania tą drogą**. MWSE rozszerza `Morrowind.exe`
(haki w pamięci procesu, API `tes3.*`); OpenMW też go nie obsługuje. Sprawdzone: NPCs Go Home (wyłącznie MWSE) –
instaluje się, nie wnosi niczego do gry, launcher zgłasza „MWSE … nieobsługiwane także przez OpenMW”.

**MGE XE (`MGE XE/`, shadery `.fx`, daleki ląd MGE)** – **niezgodne**; grafika dla `Morrowind.exe` (Direct3D 8),
OpenMW też nie obsługuje; port ma własny daleki teren i oświetlenie. Wykrywanie sprawdzone tylko na danych
syntetycznych (nie znalazłem legalnie dostępnego moda MGE XE w źródłach dostępnych w tej sesji).

**Inne formaty OpenMW:** `.omwgame`/`.omwaddon` – działa; wtyczki roślinności (`groundcover=`) – działa; dodatkowe
źródła animacji (`animations/`) – działa od tego etapu (§ 8); `animations/animation-config.yaml` z moda – port używa
reguł domyślnych OpenMW (plik moda pomijany, częściowo); post-processing `.omwfx` i czcionki `.omwfont` – poza
zakresem (grafika/interfejs), wykrywane i zgłaszane.

## 6. Mody testowe i konflikty

Źródła: tylko legalnie dostępne repozytoria GitHub z licencją MIT (pobrane do katalogów roboczych poza repozytorium;
w repozytorium ani raporcie nie ma ich plików). gitlab.com i modding-openmw.gitlab.io (Patch for Purists, Tamriel
Data / Tamriel Rebuilt) były w tej sesji nadal zablokowane (HTTP 403 pośrednika) – **mody średnie i duże nie zostały
sprawdzone**; po odblokowaniu hostów lub dostarczeniu archiwów testy `test_real_mods.py` przyjmą je w ten sam sposób.

| Mod (źródło, licencja) | Zawartość | Wynik |
|---|---|---|
| Dynamic Morag Tong Armor (wgrodzicki/dynamic-morag-tong-armor, MIT) – mały | ESP (mastery w kolejności Bloodmoon, Tribunal, Morrowind), 29 rekordów: nowe ARMO/CLOT/BODY, nadpisane `morag_tong_helm`, `common_robe_03_b`, NPC, INFO; meshes/textures/icons; Lua | instalacja, kolejność (mastery w nagłówku w innej kolejności – poprawne jak w OpenMW), konwersja przyrostowa na prawdziwych danych (§ 4), gra na RTX 5090: w „Vivec, Arena Hidden Area” Rogdul gro-Bularz z 9 przedmiotami moda w ekwipunku, wszyscy NPC z animacją bezczynności, bez siatek bez tekstur |
| Potential Character Progression (Qlonever/PCP-OpenMW, MIT) – mały, wielofolderowy | `.omwaddon` (11 GMST) + 6 wariantów w osobnych folderach + Lua | wykrycie folderów, wybór dwóch opcji naraz – późniejsza wygrywa GMST (konflikt), ostrzeżenie Lua; wada moda bez Lua – § 5 |
| NPCs Go Home (celediel/Morrowind-NPCs-Go-Home, MIT) | tylko MWSE | zgłoszone jako nieobsługiwane, profil działa |
| Trzy naraz | | brak konfliktów plików między nimi; odwrócona kolejność zmienia kolejność ładowania i podpis; odinstalowany mod – profil zgłasza brak |

Konflikty sprawdzone dodatkowo na danych syntetycznych: nadpisanie rekordu i list poziomowanych przez dwa mody
(późniejszy zastępuje cały rekord, bez scalania – `test_leveled_lists_replaced_not_merged`), usunięcie (`DELE`),
konflikty plików (wygrywa mod niżej), zła kolejność / brak mastera, warianty pluginów.

Testy: `converter/tests/test_real_mods.py` (4 testy, wymaga `MWGODOT_REAL_MODS` z archiwami `git archive` tych
repozytoriów; bez zmiennej – pominięte), narzędzie `godot/tools/mod_profile_check.tscn` (MCP Godota: profil
z `soak_config.json`, wiersz `MWGODOT_MODCHECK` – NPC, animacje, ekwipunek, materiały bez tekstur, zrzut).

Porównanie rekordów z OpenMW przez MCP: przygotowany profil `official-ref-mta` (OpenMW 0.51 z tym samym ESP, bez
Lua – jak port; konfiguracja `OpenMW RLF/OpenMW/config/openmw-ref-mta`, konfiguracja gracza bez zmian) – serwer MCP
wczytuje profile przy starcie, więc porównanie (`openmw_record_compare_start(profile="official-ref-mta",
records_dir=…/.mwgodot-e11/records_merged)`) czeka na restart serwera MCP.

## 7. Kroki fizyki a czas symulacji (pkt 7)

Weryfikacja ograniczenia z etapu 10 wykazała błąd: Godot przy limicie kroków przycina deltę całej klatki do
(kroki × krok) – przy limicie 2 kroków każda klatka dłuższa niż 33 ms spowalniała całą grę (zegar gry, ruch,
animacje), np. przy 10 FPS do ~1/3 prędkości. OpenMW przy limicie wydłuża krok fizyki
(`calculateStepConfig`: `actualDelta`) i ogranicza czas klatki dla symulacji do 200 ms (`Engine::run`,
`maxSimulationInterval`).

Poprawka (`main.gd`): czas klatki mierzony zegarem; gdy do zasymulowania jest więcej niż kroki × krok bazowy,
krok wydłużany (`physics_ticks_per_second`), najwyżej do 200 ms na klatkę; po znanej długiej pracy (wczytanie
komórek, podróż, wczytanie zapisu) następna klatka posuwa grę o ~200 ms jak w OpenMW (wcześniej Godot: 133 ms przy
8 krokach, 33 ms przy 2). Test `test_physics_time.gd`: klatki po 100 ms przy limicie 2 kroków – czas fizyki
równy rzeczywistemu (przed poprawką 1,31 s z 3,57 s); po 1 s pracy delta następnej klatki 0,19–0,23 s; zwykłe
klatki – krok bazowy 60 Hz.

Na RTX 5090 (gra przez MCP Godota, okno bez fokusu) – w trakcie sprawdzania profilu z modem (§ 6) gra działała
płynnie; osobny pomiar czasu symulacji na RTX – § 12.

## 8. Dodatkowe źródła animacji (`animations/`)

OpenMW (`Animation::loadAdditionalAnimations`, ustawienie `[Game] use additional anim sources`, domyślnie wyłączone,
w profilu odniesienia włączone): po każdym źródle `meshes/X.kf` ładowane są wszystkie `.kf` z `animations/X/`
(rekurencyjnie, kolejność VFS), późniejsze wygrywają grupy. Port:
* VFS konwertera indeksuje katalog `animations/` (wcześniej pomijany);
* konwerter konwertuje dodatkowe `.kf` dla każdego potrzebnego `.kf` i zapisuje mapę w `world/records/index.json`
  (`additional_anims`); wersja eksportu świata 26;
* gra (`MWActorVisual.with_additional`): biblioteki NPC (3. i 1. osoba), wilkołaka, stworzeń dwunożnych i zwykłych;
  ustawienie gry `use_additional_anim_sources` (launcher: „Dodatkowe źródła animacji”, MCP: mapowanie
  `[Game] use additional anim sources`).
Test `test_additional_anims.gd`: wyłączone – bezczynność bazowa (8°), włączone – grupa z dodatkowego źródła (20°);
`test_additional_anim_sources` (konwerter).

## 9. Skrypty MWScript z modów

* Skrypt z błędem kompilacji nie jest wykonywany wcale (OpenMW `ScriptManager::run`: „script compiling failed”,
  potem ignorowany), wynik odpowiedzi dialogu z błędem – też nie (`DialogueManager`: „compiling failed (dialogue
  script)”). Wcześniej port pomijał tylko błędny wiersz – mody z błędnymi skryptami działały inaczej niż w OpenMW.
* Operatory porównania jak `Compiler::Scanner`: ciąg znaków `=<>!` (także ze spacjami w środku), znaczenie wg
  pierwszego znaku i drugiego „=” (`<==` → `<=`, `= ` → `==`, `<>` → `<`). Na danych gry: 1231 skryptów i
  17 144 wyników odpowiedzi – 0 błędów kompilacji (wcześniej 1: `plantScript` z `<==`, w OpenMW kompiluje się z
  ostrzeżeniem i działa).
* Testy: `test_scripts.gd` (skrypt z niezamkniętym `if` – niewykonany, zgłoszony), tokenizer w testach konwertera.

## 10. Zmiana zestawu modów a zapisy gry

OpenMW 0.51 (`StateManager::loadGame`, `confirmLoading`): przy pliku zawartości z zapisu, którego brak w bieżącej
konfiguracji, gra jest czyszczona i pada pytanie `MissingContentFilesConfirmation` z listą (do 12 nazw) i przyciskami
Yes / Copy (nazwy do schowka, pytanie ponownie) / No (menu główne). Port wczytywał bez pytania, a ostrzeżenia nie
docierały do gracza. Teraz `load_slot_confirmed` (okno zapisów, szybkie wczytanie, „wczytać ostatni zapis?”) robi to
samo z tekstami OpenMW (`l10n/OMWEngine`, `Interface`). Nowe pliki i zmiana kolejności – bez pytania (jak OpenMW).

Świadoma różnica: OpenMW po „Yes” pomija referencje z brakującego pliku i przedmioty bez rekordów (przy ponownym
zapisie znikają). Port – zgodnie z zasadą 2.4 planu wdrożenia („brakujący mod lub rekord nie może powodować cichego
usuwania obiektów z zapisu”) – zachowuje je w stanie i w ponownym zapisie; po ponownym włączeniu moda wracają;
oryginalny plik zapisu jest nietknięty. Test `test_save_mods_confirm.gd` (No, Copy – schowek, Yes, zachowane
obiekty, ponowny zapis, zapis bez braków bez pytania) i dotychczasowy `test_save_mods.gd`.

## 11. Zasoby bazy w profilu z modami (błąd znaleziony w etapie)

W profilu z modami katalog profilu zawiera tylko zasoby różne od bazy, a część odczytów w grze szukała wyłącznie w
nim: animacje postaci (`xbase_anim` – NPC bez animacji), tekstury interfejsu, nieba i słońca, cząsteczek i efektów,
kursora, ilustracji książek i dziennika, opadów, dźwięki rekordów i muzyka (po zmianie z § 4). Wszystkie przez
`MWModelCache.resolve_root` (profil, potem katalogi bazy); playlisty muzyki – suma katalogów. Daleki teren bez
`world/terrain` (konwersja samych wnętrz) – bez błędu. Test: `test_additional_anims.gd --profile` (katalog profilu
z samym światem – animacje i tekstura z bazy), na RTX – § 6.

## 12. Testy i weryfikacja

* Pełny zestaw `tools/run_tests.sh` (Godot 4.8-stable, Xvfb/lavapipe w chmurze): 140 skryptów, 0 błędów (przebieg
  t17 na kodzie końcowym tej części), w tym nowe `test_additional_anims.gd`, `test_save_mods_confirm.gd`,
  `test_physics_time.gd` i rozszerzony `test_scripts.gd`; pytest konwertera (z `test_mods_content.py`,
  `test_multi_folder_mod`; `test_real_mods.py` – 4/4 z archiwami modów), launcher 25 (z prawdziwym Godotem),
  MCP 157.
* RTX 5090 użytkownika (MCP Godota, okno bez fokusu, bez przejmowania wejścia, zapisy i ustawienia w `user://soak`):
  `tools/physics_time_check.tscn` na pełnych danych gry – 7/7 (czas fizyki ≈ rzeczywisty przy limicie 2 kroków,
  delta po 1 s pracy ~200 ms, powrót kroku bazowego); `tools/mod_profile_check.tscn` na profilu z modem – § 6.
  Wynik Xvfb/lavapipe nie zastępuje RTX; na RTX sprawdzone tylko powyższe scenariusze.
* Dane gry, konfiguracja gracza, konwersja bazowa `MorrowindGoDot/base` i zapisy – bez zmian. Testowe konwersje
  i mody: `OpenMWGoDot/.mwgodot-e11/` (poza repozytorium, nie do publikacji – zawierają przekonwertowane zasoby gry).
  `godot/tools/soak_config.json` przywrócony do stanu sprzed testów.

## 13. Część 11A – domknięcie (2026-12-18 wieczór)

### 13.1. Eksport świata konwersji bazowej v24 → v26

Świat bazy (`MorrowindGoDot/base`) był już w wersji 26 – przeeksportował go launcher przy uruchomieniu gry
(18.12, 19:44, przed tą częścią; launcher wykrywa zmianę wersji eksportu i robi to sam). Kopii sprzed tego eksportu
nie ma; świat jest wynikiem konwersji z oryginalnych plików, więc nic nie zostało utracone. Teraz:
* kopia zapasowa bieżącego świata i stanu eksportu: `MorrowindGoDot/kopie-etap11/base-world-v26-2026-12-18/`
  (5179 plików, 367 MB, `world.md5` sprawdzony po skopiowaniu);
* weryfikacja niezależna od pipeline'u – nowe narzędzie `tools/verify_world_export.py` (wczytuje pliki zawartości,
  odtwarza w pamięci komórki, rekordy, indeks referencji i dialogi i porównuje z plikami): sumy SHA-256 plików
  zawartości zgodne z manifestem, wersja 26 i „complete”, walidacja rekordów równa manifestowi, **2887/2887 komórek,
  3059 plików zgodnych**, z czego 134 różnią się tylko ostatnim bitem liczb (kwaterniony drzwi liczone inną biblioteką
  matematyczną w VM niż na komputerze użytkownika – porównanie z tolerancją 1e-9), 0 różnic, 0 brakujących.

### 13.2. Porównanie rekordów z OpenMW (profil z modem)

OpenMW 0.51 (Flatpak) z Dynamic Morag Tong Armor (ESP, bez Lua – jak port) przez MCP `openmw_record_compare_start`
na rekordach portu z pełnej bazy + profilu z modem (`.mwgodot-e11/full_mta/records_merged`): **2078 rekordów,
20 080 pól, 0 różnic, 0 brakujących po którejś stronie** (17 typów + GMST + GLOB; OpenMW wczytał
`Dynamic_Morag_Tong_Armor.esp`, w próbce rekordy moda `nx9_*`). Serwer MCP wczytuje listę profili przy starcie,
więc zamiast `official-ref-mta` użyłem `official-ref-ini` z czasowo podmienionym `openmw.cfg` (kopia → podmiana →
porównanie → przywrócenie, suma MD5 zgodna z oryginałem). Profil `official-ref-mta` zostaje na po restarcie serwera.
W katalogu `OpenMW RLF/OpenMW/config/openmw-ref-ini/` został plik kopii `openmw.cfg.bak-etap11` (usuwanie w tym
folderze nie jest dozwolone w tej sesji) – można go usunąć.

### 13.3. Blokada modów z nieobsługiwanymi mechanizmami

Mod wymagający Lua OpenMW (`.omwscripts`, rekordy `LUAL` w pluginie), MWSE albo MGE XE jest **zablokowany**:
`resolve` nie dodaje jego katalogów, archiwów ani pluginów do konfiguracji gry i konwersji (`Resolution.blocked`),
także gdy profil ma go włączonego. Na liście modów: „[zablokowany]”, w opisie przyczyna, w podsumowaniu czerwona
pozycja „Zablokowane mody”. Włączenie tylko po świadomej zgodzie: przycisk „Zezwól mimo nieobsługiwanych
mechanizmów…” z potwierdzeniem opisującym ryzyko (także dla zapisów gry), zapis w `mod.json`
(`allow_unsupported`), cofany tym samym przyciskiem. Post-processing `.omwfx` i czcionki nie blokują (grafika,
interfejs – nie mechanika). Testy: `test_mod_variants_order_and_features`, `test_real_mods.py` (PCP, MTA, NPCs Go Home
– zablokowane, potem zgoda), launcher `test_mod_plugin_variants_and_order` (odmowa w potwierdzeniu – bez zmian).

### 13.4. Konwersja przyrostowa na pełnej bazie

Na komputerze użytkownika (ścieżki jak w launcherze; uruchomienie przez MCP Godota: `godot/tools/host_job.tscn`
z poleceniem w lokalnym `host_job.json`), pełna baza (2887 komórek, 7532 modele, 6305 tekstur), profil testowy w
`.mwgodot-e11/full`, narzędzie `tools/mod_incremental_full.py`:

| Krok | Czas | Do konwersji | Usunięte z nakładki | Świat profilu (weryfikacja) |
|---|---|---|---|---|
| A instalacja MTA | 20,8 s (wcześniej 172 s) | 12 modeli, 7 tekstur | – | 2887 komórek, 0 różnic |
| B bez zmian | 1,0 s | – | – | – |
| C aktualizacja MTA (tekstura, wartość zbroi 700 → 4321) | 20,1 s | 1 tekstura | – | 0 różnic, wartość 4321 w profilu |
| D zamiennik tekstury bazowej + plugin PCP | 20,6 s | 1 tekstura | – | – |
| D2 zmiana kolejności PCP ↔ MTA | 19,7 s | – | – | 0 różnic |
| E usunięcie zamiennika | 19,7 s | – | 1 tekstura (zasłaniała bazę) | – |
| F usunięcie MTA | 19,6 s | – | 12 modeli, 7 tekstur, puste katalogi | 0 różnic |

Baza po wszystkich krokach bez zmian (MD5 świata, czas modyfikacji pamięci podręcznej). Naprawione przy tym:
* **wynik zasobu z poprzedniego zestawu modów zasłaniał bazę** – po wyłączeniu moda zastępującego teksturę jej PNG
  zostawał w profilu, a gra szuka najpierw w profilu. Teraz zasób „z bazy” usuwa wcześniejszy wynik z profilu i wpis
  pamięci podręcznej, a zasoby, których nie ma już w VFS (usunięty mod), są usuwane razem z pustymi katalogami
  (`_drop_overlay_output`, `_purge_stale_overlay`; test `test_overlay_removes_outputs_shadowing_base`);
* roślinność liczona od nowa w każdym profilu (150 s), choć wynik był identyczny z bazą – teraz odcisk wejścia
  (teren, ustawienia, groundcover, modele Remirosa) równy odciskowi bazy → wynik z bazy bez liczenia
  (`test_overlay_flora_from_base_without_recompute`).

### 13.5. Zapisy przy wyłączeniu i ponownym włączeniu moda

`test_save_mod_cycle.gd` – trzy procesy gry na danych z modem / bez / z modem (`mwg_actors.esp`: NPC, przedmioty,
skrypty, zadanie `synth_q`), wspólny katalog zapisów:
1. z modem: wpisy zadania (10, 20), przedmiot moda w ekwipunku, wyłączony obiekt moda, zmienna lokalna obiektu moda,
   działający skrypt globalny moda → zapis S1;
2. bez moda: S1 przez pytanie o brakujący plik („Yes”) – gra działa, dziennik i ekwipunek otwierają się bez błędów,
   skrypt globalny bez rekordu nie wykonuje się i nie zgłasza błędów co klatkę, cały stan moda zostaje w stanie gry →
   zapis S2; **S1 bajt w bajt nietknięty**;
3. z modem: S2 bez pytania – zadanie i wpisy, przedmiot, wyłączony obiekt, zmienna lokalna i skrypt globalny wracają.

### 13.6. Duże syntetyczne zestawy modów

`converter/mwconv/synthetic_modset.py` (generator o znanym wyniku) i `tests/test_large_modsets.py`:
* 300 pluginów: łańcuchy masterów, nadpisania (ostatni wygrywa), usunięcia DELE, listy poziomowane (zastępowanie),
  wspólna komórka (302 obiekty), odpowiedzi dialogu wstawiane za poprzednie (kolejność = kolejność ładowania); zła
  kolejność w łańcuchu wykrywana; wczytanie < 0,1 s;
* 150 modów w magazynie launchera: kolejność domyślna, odwrotna kolejność jawna poprawiona do łańcuchów, konflikt
  pliku wspólnego dla 150 modów (wygrywa ostatni), wyłączony mod w łańcuchu → brak mastera u następnego;
* nakładka profilu na 60 modach i po usunięciu połowy – świat profilu poprawny (weryfikacja niezależna), komórki
  usuniętych modów usunięte.
Te testy nie zastępują Patch for Purists, Tamriel Data i Tamriel Rebuilt – czekają na archiwa.

## 14. Część 11B – Lua zgodne z API OpenMW 0.51: analiza i pierwszy krok

### 14.1. Co da się wziąć z OpenMW zamiast pisać od zera

| Warstwa OpenMW 0.51 | Rozmiar | Zależności | Decyzja |
|---|---|---|---|
| `components/lua` – LuaState (piaskownica, `require`, limity), ScriptsContainer (handlery silnika i zdarzeń, interfejsy, timery, zapis), serializacja, `openmw.util`, `openmw.async`, storage, konfiguracja `.omwscripts`, inputactions, utf8 | ~5,3 tys. wierszy C++ | sol3 (w `extern/`), LuaJIT, nagłówki osg (wektory, macierze), VFS, `esm/luascripts`, debuglog | **bez zmian** – kompiluje się poza OpenMW z małymi podkładkami |
| `files/data/scripts/omw/*` – wbudowane interfejsy w Lua (aktywacja, AI, kamera, sterowanie, walka, mechanika, UI ustawień, konsola, muzyka) | 40 plików, ~5,2 tys. wierszy Lua | API `openmw.*` | **bez zmian** – po dostarczeniu powiązań silnika |
| `apps/openmw/mwlua` – powiązania silnika: `openmw.core`, `world`, `types`, `self`, `nearby`, `ui`, `input`, `camera`, `animation`, `sound` … | ~14,6 tys. wierszy C++ | MWWorld, MWMechanics, MWRender, MWGui (silnik OpenMW) | **przenoszone plik po pliku** na most do stanu gry portu (sygnatury, walidacja i semantyka z kodu OpenMW; wywołania silnika → most) |
| `components/lua_ui` (UI z Lua na MyGUI) | ~1,7 tys. | MyGUI | później – na kontrolkach Godota (zgodnie z zakazem modernizacji UI: odwzorowanie, nie nowy interfejs) |
| `components/l10n` (ICU MessageFormat) | – | ICU | zamiast ICU – istniejący mechanizm `l10n` portu (liczby mnogie już działają), w razie potrzeby ICU |

Licencje: OpenMW GPL-3.0 (port też GPL-3.0), sol3 MIT, LuaJIT MIT, OSG OSGPL – zgodne. Kodu OpenMW nie kopiuję do
repozytorium: `tools/build_mw_lua.sh` pobiera przypięte wersje (OpenMW 0.51.0, LuaJIT `b82d612f`, OSG, godot-cpp) do
`gdextension_lua/third_party/` (poza Gitem) – § 15.1.

### 14.2. Zrobione

* **GDExtension `mw_lua`** (`gdextension_lua/`, godot-cpp 4.5 jak `mw_native`): `components/lua` z OpenMW 0.51 bez
  zmian + podkładki tylko tam, gdzie OpenMW sięga po resztę silnika (jedna funkcja MyGUI, konfiguracja osg,
  `osg::notify`, kolor bez sceneutil, ESMReader/ESMWriter nieużywane – stan zapisu idzie do JSON). Klasa
  `MWLuaRuntime`: VFS z katalogów danych (późniejszy zastępuje plik), konfiguracja z `.omwscripts`, skrypty GLOBAL,
  `update` (timery czasu symulacji i gry, `onUpdate`), zdarzenia z danymi z GDScriptu (serializacja OpenMW), zapis i
  odczyt stanu skryptów (`onSave`/`onLoad`, timery) do struktury nadającej się do zapisu gry, dziennik `print`.
* Test `godot/tests/test_lua_runtime.gd` (11 sprawdzeń: wektory `openmw.util`, piaskownica jak w OpenMW – bez `io`,
  `os` bez `execute`/`exit`; timer `async` po 1 s; zdarzenie; zapis → nowe środowisko → `onLoad`; timer przez zapis):
  w chmurze i **na komputerze użytkownika (RTX 5090, ta sama binarka Godota przez MCP) – 11/11**.

### 14.3. Następne kroki 11B

1. Most do stanu gry (C++ → GDScript): obiekty (`GObject`/`LObject` jako identyfikatory referencji portu),
   komórki, rekordy; `openmw.core` (rekordy, czas, zdarzenia globalne, l10n), `openmw.world` (obiekty, komórki,
   tworzenie/usuwanie, teleport), `openmw.types` (Actor, NPC, Creature, Item, Container, Door …) – plik po pliku
   z `apps/openmw/mwlua`.
2. Skrypty lokalne i gracza (`CUSTOM`, `NPC`, `CREATURE`, `PLAYER`, `LUAL` z pluginów – konwerter wyeksportuje
   konfigurację), `openmw.self`, `openmw.nearby`.
3. Zapis gry: stan skryptów globalnych/lokalnych w zapisie portu; storage.
4. Wbudowane skrypty `files/data/scripts/omw` i ich interfejsy (`I.Activation`, `I.Controls`, `I.Combat` …),
   potem `openmw.ui`/`input`/`camera`.
5. Odblokowanie modów Lua w launcherze tylko dla zakresu API, który jest zaimplementowany i porównany z OpenMW
   (np. Dynamic Morag Tong Armor: `world`, `types`, zdarzenia) – do tego czasu blokada z § 13.3 zostaje.

### 14.4. Regresja po częściach 11A i 11B (krok 1)

Pełny `tools/run_tests.sh` (Godot 4.8-stable, chmura, Xvfb/lavapipe): **144 skrypty, 0 błędów** (przebieg t19), w tym
nowe `test_save_mod_cycle.gd` (3 fazy), `test_lua_runtime.gd`; pytest konwertera (z `test_large_modsets.py`,
`test_pipeline.py`), launcher 25. Poprawiony przy tym błąd z przebiegu t18: podpowiedź obiektu pod celownikiem
przypisywała zwolniony węzeł do zmiennej typu `Node` po przebudowie komórek przy wczytaniu gry
(`mw_tooltips.gd`, „Trying to assign invalid previously freed instance” – `test_loading_render.gd`). Na RTX 5090:
`test_lua_runtime.gd` 11/11, pełna baza – § 13.4, porównanie rekordów – § 13.2.

## 15. Część 11B – most Lua do stanu gry, pierwsze moduły API, Dynamic Morag Tong Armor (2026-12-20)

### 15.1. Budowa i zależności

`tools/build_mw_lua.sh` (zastępuje `gdextension_lua/fetch_deps.sh`): pobiera i sprawdza przypięte wersje – OpenMW
`openmw-0.51.0` (`f4bec414…`, tylko potrzebne katalogi), LuaJIT `b82d612f`, OSG `8cead3e3`, godot-cpp `27d9dd23`,
scons 4.8.1 (lokalny venv w `gdextension_lua/third_party/`) – buduje LuaJIT (statycznie, `-fPIC`,
`LUAJIT_ENABLE_CHECKHOOK` – § 15.5) i `mw_lua`, instaluje zasoby OpenMW do `godot/lua/` (`util.lua`,
`files/data/scripts`, `l10n`, `builtin.omwscripts`, domyślne `animations/animation-config.yaml`), rejestruje
rozszerzenie przez `godot --headless --import` (bez ręcznej edycji `.godot/extension_list.cfg`) i uruchamia
`test_lua_runtime.gd`. Sprawdzone z czystego klonu: w chmurze (`/tmp/cc`, Godot 4.8) i na komputerze użytkownika
(Debian 13, klon w `/tmp/mwgodot_cleanclone`, 45 s, 11/11); w repozytorium roboczym użytkownika budowa tym samym
skryptem (biblioteka zbudowana na hoście, rejestracja przez `--import`). Brak scons w systemie hosta – skrypt
instaluje przypiętą wersję w venv.

### 15.2. Tabela zgodności API

`docs/LUA-API-ZGODNOSC.md` – generowana (`tools/lua_api_table.py`) z dokumentacji API OpenMW 0.51
(`files/lua_api/openmw/*.lua`, 2196 symboli w 20 modułach); stan w `tools/lua_api_status.json` (status, test
regresji, uwagi; `--check` sprawdza istnienie plików testów). Stan na koniec tej części: oryginał 106 (util, async –
kod OpenMW), **zgodne 21** (implementacja z testem i porównaniem z OpenMW), zaimplementowane 44 (test regresji),
częściowe 118, brak 1907. Statusów „zgodne” nie nadaję bez porównania z oryginalnym silnikiem.

### 15.3. Architektura mostu

* **C++ (`mw_lua_runtime.cpp`)** – odpowiednik `MWLua::LuaManager`: kontener globalny (`GlobalScripts` – onNewGame,
  onPlayerAdded, onObjectActive, onActorActive, onItemActive, onActivate), kontenery lokalne per obiekt
  (`LocalScripts` – onActive/onInactive, onActivated, onTeleported, onConsume; gracz dodatkowo onFrame,
  onQuestUpdate), konfiguracja autostartu z `.omwscripts` (`getLocalConf` z typu i rekordu, `getPlayerConf`),
  zdarzenia dostarczane w następnej klatce (`finalizeEventBatch`), kolejka zdarzeń silnika, opóźnione akcje
  (`DelayedAction` – błąd akcji zgłaszany jak w OpenMW), zapis i odczyt (kontenery, timery, oczekujące zdarzenia;
  konfiguracja autostartu odtwarzana z typu obiektu – inaczej `ScriptsContainer::load` odrzucał skrypty „not allowed
  here”), `addScript/hasScript/removeScript` (CUSTOM), kolejność klatki jak `OMW::Engine::frame`
  (`synchronizedUpdate` na początku, `update` po świecie i MWScript; `onUpdate` z dt = 0 w pauzie).
* **Obiekty** – userdata `PortObj` (sid portu, rodzaj Global/Local/Self) z serializacją (`PortSerializer` –
  globalny → GObject, lokalny → LObject, jak `MWLua::Serializer`), `PortList` (ObjectList z `#`, indeksem i
  `ipairsForArray`).
* **Warstwa API (`godot/mwlua/mwport/api.lua`)** – pola i metody przeniesione z `objectbindings.cpp`,
  `corebindings.cpp`, `worldbindings.cpp`, `cellbindings.cpp`, `nearbybindings.cpp`, `types/actor.cpp`, `npc.cpp`:
  walidacja i komunikaty błędów jak w OpenMW, `removeFn` (liczba zmniejszana od razu, skutki w akcji), `moveInto`,
  `teleport`, `enabled`, `setEquipment` (tylko SelfObject; algorytm slotów z `actor.cpp`), `getFactionRank`
  (indeks Lua, 0 – brak), identyfikatory komórek jak `RefId::serializeText` (`Esm3ExteriorCell:x:y`, nazwy wnętrz
  małymi literami). Stan obiektu w czasie aktualizacji Lua jest migawką z klatki (w OpenMW skrypty działają przy
  świecie tylko do odczytu).
* **Gospodarz (`mw_lua_host.gd`)** – stan gry portu: obiekty komórek, gracz, stosy przedmiotów w inwentarzach
  (`inv|właściciel|id`), obiekty z `world.createObject` (`lua#N`, zapisywane), ekwipunek NPC: zmiana inwentarza z
  Lua nie przelicza ekwipunku (`ContainerStore::add(…, false)`), więc bieżący dobór jest „zamrażany”
  (`equip_set`), a dodanie zbroi/ubrania innym sposobem (MWScript, handel) przelicza go od nowa jak `autoEquip`.
  Stan Lua w zapisie gry (`GameState.lua`).
* Konfiguracja gry: `world/lua.json` z konwertera (katalogi VFS i `.omwscripts` zweryfikowanych modów) albo
  `--lua-data/--lua-scripts` (testy). Bez skryptów Lua środowisko nie powstaje.

### 15.4. Porównanie z OpenMW i Dynamic Morag Tong Armor

Serwer MCP uruchamia OpenMW na pulpicie użytkownika; na komputerze użytkownika nie ma Xvfb (instalacja pakietów
systemowych wykracza poza zgodę), więc porównania Lua działają w chmurze: oficjalne wydanie OpenMW 0.51.0 dla
Linuksa (rewizja `f4bec41444`) na Xvfb, na samodzielnej wtyczce syntetycznej `mwg_luacmp.esm`
(`synthetic_lua.write_luacmp`: rasa, klasa, gracz, frakcja „Morag Tong”, przedmioty o identyfikatorach moda,
NPC w rangach 1/3/7/9 i bez frakcji; GMST z wartościami domyślnymi OpenMW-CS – bez zasobów gry). Narzędzie
`tools/lua_compare.py` (`prepare | omw | godot | diff | all`) uruchamia tę samą sondę Lua w obu silnikach.

Wynik `mta_equipment`: **pełna zgodność** ekwipunku i inwentarza wszystkich NPC, ten sam błąd skryptu moda dla
najniższej rangi (`armorSetsByRank[1] = nil` → „bad argument #1 to 'pairs'”) i brak błędu akcji „Objects in
containers can't be disabled”. Ten ostatni punkt porównanie poprawiło: początkowo przyjąłem, że OpenMW zgłosi błąd
(`enabled = false` na przedmiocie w inwentarzu), a OpenMW go nie zgłasza, bo wcześniejsze `remove(1)` zeruje liczbę
od razu i akcja widzi obiekt usunięty – poprawiony `obj.isDeleted` w gospodarzu i oczekiwanie w teście.

`test_lua_mta.gd` (20 sprawdzeń: zestawy rang, usunięcie starego kirysu, zapis → wczytanie bez ponownego
przetwarzania, ranga 1 przetwarzana ponownie jak w OpenMW) i `test_lua_api.gd` (53 sprawdzenia: cykl życia,
core, obiekty, typy, inwentarz, ekwipunek, createObject/moveInto/remove, komórki, zmienne MWScript, zdarzenia,
addScript z initData, enabled → onInactive, piaskownica, zawieszony skrypt, błąd w handlerze, zapis i odczyt) –
w chmurze i na komputerze użytkownika (Godot headless) bez błędów.

**Odblokowanie:** `converter/mwcore/lua_verified.json` – mody zweryfikowane (sumy SHA-256 wszystkich plików
skryptów; inna wersja moda pozostaje zablokowana). `tools/lua_mod_api_usage.py` – analiza wykorzystanego API
moda względem tabeli zgodności (MTA: 3/3 symbole „zgodne”, handlery zaimplementowane → gotowy). Z dostępnym
`mw_lua` MTA nie jest już blokowany, a jego `.omwscripts` trafia do `world/lua.json`; zmiana skryptu przywraca
blokadę (`test_real_mods.py`).

### 15.5. Piaskownica, błędy i zawieszenie

Piaskownica OpenMW bez zmian (`io` brak, `os` tylko date/difftime/time, brak `load*`, `dofile`, `require` tylko
pakiety i VFS). Profiler i limity `[Lua]` jak w OpenMW (instruction limit per call 1e8, memory limit 2 GB, small
alloc max size 1024). **Zawieszenie:** sprawdzone w OpenMW 0.51 (wydanie Linux) – `while true do end` w skrypcie
zatrzymuje grę na stałe (hak licznika instrukcji nie działa w kodzie skompilowanym przez JIT, a wydanie Linux
uruchamia Lua bez profilera). W porcie LuaJIT jest budowany z `LUAJIT_ENABLE_CHECKHOOK`, więc limit instrukcji
przerywa także pętle skompilowane: skrypt dostaje błąd „Lua instruction count exceeded…”, gra i pozostałe skrypty
działają dalej (test). To świadome odstępstwo na korzyść stabilności; zachowanie skryptów, które się nie zawieszają,
nie zmienia się. Błąd w handlerze – zgłoszony, kolejne zdarzenia obsługiwane (jak `ScriptsContainer`).

### 15.6. Wydajność i pamięć (`godot/tests/bench_lua.gd`)

Typowy skrypt lokalny (stan, odczyt pola obiektu w każdej klatce, zdarzenie co sekundę, zapis); średni czas klatki
Lua (update + synchronizedUpdate), pamięć Lua:

| Aktywne skrypty | komputer użytkownika | chmura (2 rdzenie) | pamięć Lua | zapis |
|---|---|---|---|---|
| 100 | 0,33 ms | 1,5 ms | 2,5 MB | 0,4 ms |
| 500 | 1,65 ms | 6,1 ms | 4,2 MB | 2,0 ms |
| 1000 | 2,9 ms | 8,7 ms | 7,7 MB | 4,5 ms |
| 2000 | 6,2 ms | 12,6 ms | 13,5 MB | 8,7 ms |

Koszt dominujący – most Lua → GDScript (zapytanie o stan obiektu); migawka obiektu w obrębie klatki i stałe pola
(recordId, typ) w pamięci podręcznej zmniejszyły czas klatki dla 1000 skryptów z 16 do 8,7 ms (chmura). Pojedyncze
klatki dłuższe (pierwszy dostęp do wszystkich obiektów, GC). Wydanie dla graczy: biblioteka `template_release`.

### 15.7. animation-config.yaml z modów

`mw_anim_blend_rules.gd` – przeniesione `AnimBlendRules`/`AnimBlendRulesManager` (reguły globalne
`animations/animation-config.yaml` + plik obok animacji modelu dopisany na końcu, „*” na początku/końcu, „$”,
.json zamiast .yaml, reguły bez wymaganych pól pomijane z ostrzeżeniem) i funkcje wygładzania z
`animblendcontroller.cpp`. Konwerter zbiera pliki z modów do `world/anim_blend.json` (kolejność VFS). Działa przy
`smooth_animation_transitions` (domyślnie wyłączone, jak `[Game] smooth animation transitions` w OpenMW): czas
przejścia z reguły; przenikanie Godota jest liniowe – krzywa wygładzania na razie przybliżona (częściowe).
Test `test_anim_blend.gd` (16 sprawdzeń, w tym plik z konwersji).

### 15.8. Potential Character Progression i dalsze kroki

PCP pozostaje zablokowany: wymaga `openmw.ui` (układy, `ui.create`, szablony `I.MWUI`), `I.Settings`, `I.UI`,
`I.SkillProgression`, `storage.playerSection`, `input` (wyzwalacze, klawisze), `ambient`, `core.stats`, `core.l10n`,
skryptu MENU i `onKeyPress` (`tools/lua_mod_api_usage.py`: 26 symboli „brak”, 12 interfejsów wbudowanych
skryptów). Kolejność dalszych prac 11B: (1) wbudowane skrypty `omw` z ich zależnościami (`openmw.interfaces` w
pakietach, `storage`, `core.stats`, `core.l10n`, `input`), (2) `openmw.ui` na kontrolkach Godota w układzie
MyGUI (bez modernizacji interfejsu), `I.Settings`, `I.UI`, (3) `camera`, `animation`, `ambient`/`core.sound`,
(4) MWScript ↔ Lua (`world.mwscript.getLocalScript/getGlobalScript`), śmierć aktorów, `world.pause` z
rzeczywistym wstrzymaniem gry, teleport między komórkami z porównaniem, (5) PCP z testami i porównaniem.
Etap 11C nie jest rozpoczęty.

### 15.9. Regresja

Pełny `tools/run_tests.sh` w chmurze (przebieg t20, Godot 4.8-stable, Xvfb/lavapipe, z `MWGODOT_LUA_MODS` i `OMW`):
wszystkie testy do kroku 6 i nowe testy Lua (`test_lua_runtime`, `test_lua_api`, `test_lua_mta`, `lua_compare
mta_equipment` – OpenMW 0.51 = OpenMWGodot) bez błędów; krok 7 (zrzuty) przerwał się, bo w środowisku chmury
padł serwer Xvfb (błąd środowiska, nie gry) – po ponownym uruchomieniu Xvfb krok 7 osobno: 20/20. pytest
konwertera (z `test_real_mods.py` i odblokowaniem MTA) i launcher (24 + 1 pominięty) – bez błędów. Na komputerze
użytkownika (Godot headless): `test_lua_runtime` 11/11, `test_lua_api` 53/53, `test_lua_mta` 20/20,
`test_anim_blend` 15/15, pomiar wydajności – § 15.6. Wyniki z Xvfb/lavapipe nie są równoważne testowi na RTX 5090.

## 16. Część 11B – kontynuacja (2026-12-21): pauza, wbudowane skrypty, MENU, UI, PCP, kamera, animacje

Polecenie: 2026-12-21 05:46. Odniesienie: OpenMW 0.51.0 (wydanie Linux w chmurze na Xvfb, kod źródłowy tagu
`openmw-0.51.0`). Etap 11C nie jest rozpoczęty. Commity lokalne: `40aab788c8`, `9e8f805f93`, `db66945c1f`,
`ca3ef7c896` i kolejne z tej części (push – użytkownik).

### 16.1. world.pause i synchronizacja czasu (punkt 1)

Pauza jak `DateTimeManager` + `OMW::Engine::frame`: tagi pauzy Lua, konsola, interaktywne okno komunikatu i stan
„bez gry” wstrzymują czas gry i symulacji, fizykę, AI i animacje (pauza drzewa Godota); timery Lua (symulacji
i gry) nie odpalają, `onUpdate` dostaje dt = 0, `onFrame` działa; MWScript wykonuje się dalej (jak w OpenMW –
`GetSecondsPassed` rośnie o czas klatki); okna gry nie zdejmują pauzy nałożonej z Lua, tryby GUI pauzują przez
`scripts/omw/ui.lua` (gdy włączone wbudowane skrypty). `setSimulationTimeScale` – `Engine.time_scale`. Test
`test_lua_pause.gd` (22 sprawdzenia).

### 16.2. Wbudowane skrypty OpenMW 0.51 (punkt 2)

`files/data` i `files/data-mw` z tagu OpenMW (bez zmian) instalowane do `godot/lua/omw` przez
`tools/build_mw_lua.sh`; `builtin.omwscripts` scalony z szablonu `@BUILTIN_SCRIPTS@`. Lista dozwolonych
`godot/mwlua/builtin_scripts.json`: włączone 8 (`mwui/init`, `settings/menu|player|global`,
`worldeventhandlers`, `ui.lua`, `skillhandlers`, `playerskillhandlers`) – każdy dopiero, gdy wszystkie jego
pakiety, interfejsy i zdarzenia silnika działają naprawdę; 28 zablokowanych z powodem (kamera, ruch, walka, AI,
muzyka, mechanika aktywacji… – zależności, których port jeszcze nie ma w Lua). Domyślny rozwój umiejętności idzie
przez `playerskillhandlers.lua` (I.SkillProgression), gdy skrypty są włączone.

### 16.3. Moduły i skrypty MENU (punkt 3)

- `openmw.storage` – `components/lua/storage.cpp` bez zmian (sekcje globalne, gracza, menu; trwałe pliki
  `global_storage.bin`/`player_storage.bin`, zapis przy wyjściu).
- `core.l10n` – `components/l10n` z ICU 70.1 (statycznie, filtr danych `extern/icufilters.json` jak OpenMW);
  GMST z rekordów, fallbacków i `esmfallbacks.lua`.
- `openmw.markup` (yaml-cpp jak OpenMW), `openmw.vfs` (oryginalne `vfsbindings.cpp` z jawnym VFS).
- `openmw.input` – przeniesione `inputbindings.cpp`: rejestry akcji/wyzwalaczy (`components/lua/inputactions`),
  stałe SDL2 2.30, nazwy klawiszy z `SDL_scancode_names`, zdarzenia klawiatury/myszy/kontrolera z Godota
  (InputProcessor: `onKeyPress`, `onKeyRelease`, `onMouseButton*`, `onMouseWheel`, `onControllerButton*`).
- `openmw.ui` – `element.cpp` przeniesiony do Lua (szablony, gniazda, zagnieżdżone elementy, zdarzenia
  z propagacją), widżety w Godocie (`mw_lua_ui.gd`: WidgetExtension, Flex, Container, Text, TextEdit, Image,
  Window), warstwy `openmw_layers.xml`; `ui.showMessage`, konsola, tryby UI (`_setUiModeStack`), okna wyłączane
  przez Lua (`setWindowDisabled`).
- `openmw.ambient`, `core.sound`, `core.stats` (rekordy atrybutów/umiejętności), `types.Actor/NPC.stats`
  (pamięć podręczna `self` i `StatUpdateAction` jak `SelfObject::cacheStat`), `NPC.classes/races`,
  `Player.isCharGenFinished`, `CONTROL_SWITCH`, `sendMenuEvent`.
- Skrypty MENU: `onStateChanged` (NoGame przy czyszczeniu, Running po wczytaniu, Ended po śmierci),
  `onFrame`, `consoleCommand`, `openmw.menu`; kolejność `synchronizedUpdate` jak LuaManager.
- Interfejsy: I.Settings (strony w oknie Opcje → Skrypty), I.MWUI, I.UI, I.SkillProgression.

### 16.4. Potential Character Progression (punkt 4)

PCP 1.1.1 (MIT, `Qlonever/pcp-openmw`, katalog `00 Core`, poza repozytorium; GMST z `.omwaddon` przepisane na
świat syntetyczny – `synthetic_lua.write_plugin_gmsts`). Nowy przypadek porównania `tools/lua_compare` **pcp**
(OpenMW 0.51 i port na tych samych danych): ustawienia (I.Settings, storage gracza), awanse umiejętności przez
I.SkillProgression (potencjał atrybutów, postęp poziomu, dane umiejętności moda), okno awansu (I.UI `LevelUp` →
okno `LevelUpDialog` moda), zakończenie menu (zdarzenie moda – atrybuty, doświadczenie), zdrowie z ustawień
moda – **zgodne** (wszystkie rekordy równe). Porównanie znalazło i pozwoliło naprawić:

| Błąd portu | Zachowanie OpenMW | Poprawka |
|---|---|---|
| zdrowie < 1 ustawione z Lua (PCP liczy maksimum z rasy/klasy – na świecie syntetycznym ujemne) nie zabijało gracza; warunek śmierci wymagał maksimum > 0 | `CreatureStats::setDynamic`: zdrowie < 1 → śmierć, bieżące = 0 | śmierć przy zdrowiu < 1 (dane bez rasy/klasy – nadal bez śmierci); zapis bieżącego zdrowia < 1 z Lua → 0 |
| brak animacji śmierci → pytanie o wczytanie po stałych 3 s | `isAnimPlaying` = false → `askLoadRecent` w następnej klatce | następna klatka; `test_camera` dostaje grupę `death1` jako dane testu (sprawdza kolejkę widoku w trakcie animacji) |
| menu główne nie było trybem UI dla Lua, zostawało widoczne nad oknem moda | `GM_MainMenu` na stosie trybów, okna niższego trybu ukryte | `MainMenu` w `I.UI.modes`, menu główne ukryte pod wyższym trybem, `_setUiModeStack` z MainMenu |
| okno moda przesunięte (lewy górny róg w środku ekranu), za małe | `setChildren → updateChildren` i `updateCoord` każdego węzła przy budowie | to samo w `mw_lua_ui.gd`; kotwica liczy się z prawdziwego rozmiaru |
| tekst `wordWrap` bez `multiline` nie zawijał się, nie był przycinany | MyGUI EditBox zawija wg szerokości | zawijanie przy `wordWrap`, przycinanie przy `autoSize = false` |
| komunikaty pod oknem moda | warstwa Notification nad Windows | warstwy Lua jako osobne CanvasLayer przeplecione z oknami portu |
| `ui.ALIGNMENT` – nazwy | `LuaUi::Alignment`: 0/1/2 | liczby (renderer przyjmuje oba) |

Zrzuty okna awansu z obu silników (Xvfb, 800×600, `RLF_SHOT` w sondzie – `tools/lua_compare.py` robi zrzut
ekranu, dane bez zasobów gry) po poprawkach: położenie i rozmiar okna, wiersze atrybutów, potencjał, poziom,
tekst i przyciski w tych samych miejscach (± 3 px – metryka czcionki), komunikaty nad oknem; różnią się tylko
brakujące tekstury gry (OpenMW rysuje zastępczy kolor, port nic). Test portu `test_lua_pcp.gd` (24 sprawdzenia:
awans, okno, rozdział punktów, zapis/odczyt, ustawienia, ponowne wczytanie bez podwójnej rejestracji grup).

PCP **nie jest odblokowany automatycznie** (`converter/mwcore/lua_verified.json`): `tools/lua_mod_api_usage.py`
wymaga, by każdy użyty symbol był „zgodny” albo „oryginał”; zostają `ambient.playSound`/`streamMusic` (OpenMW
w porównaniu działa bez dźwięku – nie da się potwierdzić), `ui.create`/`ui.showMessage`/`ui.texture`
(potwierdzone obrazem, nie porównaniem danych) i `types.Player` (częściowe). Włączenie PCP pozostaje decyzją
użytkownika (jawna zgoda w launcherze). Narzędzie zna teraz handlery InputProcessor/MENU i interfejsy
wbudowanych skryptów (interfejs używany tylko warunkowo – `if I.CSC` – jest opcjonalny).

### 16.5. Kamera, animacje, dźwięk (punkt 5)

`openmw.camera` na kamerze gracza portu (tryby, kąty, dodatkowe kąty z rollem, odległość, FOV, zasięg widzenia,
przesunięcia, `viewportToWorldVector`/`worldToViewportVector`); bez trybu statycznego, macierzy widoku
i przesunięcia rzutowania (błąd z komunikatem, nie atrapa). `openmw.animation` na warstwach `MWAnimLayers`
(hasAnimation/Group/Bone, isPlaying, completion, loop count, speed, cancel, playBlended, getActiveGroup);
kolejka CharacterController (`playQueued`, `clearAnimationQueue`), `skipAnimationThisFrame` i VFX – błąd
z komunikatem. `ambient`/`core.sound` – § 16.3.

### 16.6. animation-config.yaml – krzywe AnimBlendController (punkt 6)

Liniowe przenikanie Godota zastąpione mieszaniem jak `AnimBlendController`: przy zmianie grupy ruchu/bezczynności
poza startowa kości jest zapamiętana, a pozy pośrednie = slerp/lerp(poza startowa, poza docelowa,
easing(t/czas)) z funkcjami OpenMW (`mw_anim_layers.gd`, `mw_actor_visual.gd`); nieznana krzywa – ostrzeżenie
i brak przejścia (OpenMW). `test_anim_easing.gd` (5 sprawdzeń, w tym poza w połowie przejścia dla `cubicIn`).
Test `test_anim_blend.gd` sprawdzał plik reguł z konwersji, którego generator świata nie tworzył (zaliczał się
tylko na maszynie z ręcznie dodanym plikiem) – `write_lua_test` zapisuje teraz `meshes/mwgtest/xanim.yaml`.

### 16.7. Lua a MWScript, zapis, śmierć, teleport, komórki, obiekty (punkt 7) i limit instrukcji (punkt 8)

`test_lua_lifecycle.gd` (24): zdarzenie `Died` po śmierci NPC (`LuaManager::actorDied`), teleport w komórce
(`onTeleported`), gracz do wnętrza (obiekty z poprzedniej komórki nieaktywne – `onInactive`),
`world.createObject` + umieszczenie i `remove`, zapis/odczyt po tych zmianach, zmienne globalne MWScript ↔
Lua. Limit instrukcji: poprawny, kosztowny skrypt (sito, ~60 mln instrukcji na wywołanie, 5 wywołań) – bez
przerwania; powyżej limitu (> 100 mln w jednym wywołaniu, jak domyślne OpenMW) – przerwanie z błędem tylko tego
wywołania. Mechanizm nie zmienia wyniku normalnie działających modów (MTA, PCP, wbudowane skrypty – bez
przerwań). Nowe operacje gospodarza znalezione skanem wywołań: `setScale`, `split`, `teleport` (także
z pojemnika), `cell.find/all`, `stance`, `isDeathFinished`, `canMove`, `isTeleport`, `isLocked`/`lockLevel`,
`isCarriable`, `enchantmentCharge`.

### 16.8. Porównania z OpenMW (punkt 10) i tabela zgodności (punkt 12)

`tools/lua_compare.py`: sonda gracza (`probe_player`), wbudowane skrypty w porcie (`builtin`), osobna wtyczka GMST
przypadku (`gmst_plugin`), zrzuty ekranu (`RLF_SHOT`), rozdzielczość 800×600 w obu silnikach. Przypadki:
`mta_equipment`, **api11b** (22 rekordy: core.stats, l10n, markup, vfs, storage, klasy i rasy, statystyki self –
pamięć podręczna i zastosowanie, wszystkie stałe input z nazwami klawiszy, stałe I.SkillProgression/I.UI,
camera.MODE, stałe animation, ui.TYPE/ALIGNMENT, screenSize, API_REVISION 129, getGMST) i **pcp** – wszystkie
zgodne; dwa pierwsze i pcp w `run_tests.sh`, gdy ustawione `OMW` (i mody). Tabela `docs/LUA-API-ZGODNOSC.md`:
2196 symboli – oryginał 164, zgodne 284, zaimplementowane 200, częściowe 206, brak 1342; „zgodne” tylko
z porównaniem.

### 16.9. Budowa (punkt 11)

`build_mw_lua.sh`: ICU/yaml-cpp/SDL2 przypięte; nowa opcja `--fetch-only` (pobranie w środowisku z siecią,
kompilacja tam, gdzie sieci nie ma); scons z venv innego interpretera przez `python3 -m SCons`; wzorce sparse
checkout bez trybu cone przez `core.sparseCheckoutCone` (git 2.34 na komputerze użytkownika odrzucał plik
`extern/icufilters.json` w trybie cone i nie zna `--no-cone`) – trzy błędy budowy z czystego klonu znalezione
na komputerze użytkownika i poprawione.

### 16.10. Regresja, RTX 5090, czysty klon (punkt 11)

- **Chmura** (Godot 4.8-stable, Xvfb/lavapipe, `MWGODOT_LUA_MODS`, `OMW`): pełny `tools/run_tests.sh
  --keep-going` na końcowym kodzie bez przerw – **wszystkie zaliczone**: pytest konwertera, launcher (25),
  131 testów Godota (3838 sprawdzeń, w tym nowe `test_anim_easing`, `test_lua_lifecycle`, `test_lua_pcp`),
  `lua_compare` api11b, pcp i mta_equipment (OpenMW 0.51 = OpenMWGodot), zrzuty. Wcześniejszy przebieg
  (w trakcie zmian) wykazał `test_anim_blend` – brak pliku reguł w danych testu (§ 16.6).
- **Komputer użytkownika, bez okna** (`.mwgodot-e11/job_lua_11b.sh`, commit `ca3ef7c896`): budowa mw_lua
  (z ICU) 61 s; `test_lua_runtime` 11/11, `test_lua_api` 53/53, `test_lua_mta` 20/20, `test_lua_pause` 22/22,
  `test_lua_builtin` 62/62, `test_lua_pcp` 24/24, `test_anim_blend` 16/16, `test_anim_easing` 5/5,
  `test_lua_lifecycle` 24/24; pomiar 100/500/1000/2000 skryptów: 0,24/1,02/2,22/4,80 ms na klatkę, bez błędów.
- **RTX 5090 z oknem** (Vulkan Forward+, „NVIDIA GeForce RTX 5090”, okno `--no-focus=1` – bez przejmowania
  klawiatury, myszy i fokusu; profil i zapisy użytkownika nietknięte): `test_lua_builtin` 62/62, `test_lua_pcp`
  24/24, `test_lua_lifecycle` 24/24, `test_lua_pause` 22/22, `test_lua_mta` 20/20, `test_anim_easing` 5/5.
  W pierwszym z trzech przebiegów `test_lua_pcp` i `test_anim_easing` wypisały wynik (wszystkie sprawdzenia
  zaliczone), ale proces nie zakończył się przed limitem 900 s; dwa kolejne przebiegi – bez zawieszenia.
  Pod Xvfb nie występuje; przyczyna nieustalona (podejrzenie: wstrzymana prezentacja niewidocznego okna bez
  fokusu) – do obserwacji. Okna testów pojawiały się na ekranie na czas przebiegu (kilkanaście sekund każde).
- **Czysty klon**: `git clone` + `bash tools/build_mw_lua.sh --godot …` od zera w chmurze (pobranie OpenMW,
  LuaJIT, OSG, godot-cpp, ICU, yaml-cpp, SDL2, budowa ICU i godot-cpp, instalacja, `test_lua_runtime` 11/11) –
  kod wyjścia 0. Na komputerze użytkownika pobieranie z procesu gry nie ma sieci, więc źródła pobrane
  `--fetch-only` w środowisku z siecią na tym samym katalogu, a budowa i testy – na komputerze (wyżej); tam
  znalezione i poprawione 3 błędy budowy (§ 16.9). Dysk maszyny wirtualnej sesji był pełny (9,2/9,8 GB),
  dlatego pełnego klonu nie budowano w niej.

## 17. Część 11B – zamykanie silnika, dźwięk, PCP, AI/muzyka/debug, wiele modów (2026-12-21, druga tura)

Polecenie: 2026-12-21 16:18 (9 punktów). Odniesienie: OpenMW 0.51.0. Etap 11C nie jest rozpoczęty. Commity
lokalne: `89772db7dc`, `23546583ee`, `a35f5c1f6f`, `782bfa5a3f` i commit dokumentacji (push – użytkownik).

### 17.1. Zawieszanie procesów Godota przy zamykaniu na RTX 5090 (punkt 1)

Objaw: po wypisaniu wyniku (`RESULT`, wszystkie sprawdzenia zaliczone) proces testu z oknem nie kończył się
i zostawał przerwany limitem czasu (najczęściej `test_lua_pcp` i `test_anim_easing`). Pod Xvfb – nigdy.

Diagnoza (`.mwgodot-e11/job_exit_diag.sh`, lokalnie: N przebiegów, przy zawieszeniu stan wątków z `/proc`
i `gdb -p … thread apply all bt`):

- 9 z 40 uruchomień z oknem Wayland zawiesiło się; we **wszystkich** wątek główny czekał w `pthread_join`
  (`WaylandThread::destroy` → `events_thread.wait_to_finish`), a futex w `$rdi` należał do wątku
  „Wayland Events”, który był w `poll(fd, -1)`. Wątki rozszerzenia Lua już nie istniały, `test_anim_easing`
  w ogóle nie tworzy środowiska Lua – przyczyną nie są destruktory rozszerzenia, zwalnianie zasobów Lua ani
  kolejność wyrejestrowania klas.
- Kod Godota 4.8 (`platform/linuxbsd/wayland/wayland_thread.cpp`): `destroy()` ustawia `thread_done`,
  robi `wl_display_roundtrip` i czeka na wątek. Jeśli wątek zdarzeń wchodzi do `poll` dopiero po roundtripie,
  nic już nie przychodzi z gniazda – wyścig w silniku (nie w porcie).
- Sterownik X11 (XWayland): 0 zawieszeń na 24 uruchomienia. Domyślna kolejność sterowników gry to x11 →
  wayland; testy na komputerze użytkownika trafiały na Wayland, bo proces zadania miał nieaktualny
  `XAUTHORITY` (X11 odmawiał połączenia, Godot przechodził na Wayland).

Poprawka (`gdextension_lua/src/register_types.cpp`, tylko Linux i tylko przy sterowniku Wayland): przy
deinicjalizacji poziomu SCENE (gra już zapisana, okno jeszcze istnieje) startuje wątek pomocniczy, który co
100 ms sprawdza w `/proc/self/task`, czy wątek „Wayland Events” czeka w `poll`, i wysyła mu sygnał
czasu rzeczywistego z pustą obsługą (instalowaną tylko, gdy nikt inny jej nie używa). `poll` wraca z EINTR,
pętla wątku sprawdza `thread_done` i kończy się, więc `pthread_join` wraca normalnie – proces kończy się sam,
z własnym kodem wyjścia. Przerwanie `poll` przed ustawieniem `thread_done` jest nieszkodliwe (odczyt zdarzeń
zwraca EAGAIN → 0, pętla wraca do `poll`). Gdyby zamykanie mimo to trwało > 8 s, strażnik kończy proces kodem
3 ze znacznikiem `MWGODOT_EXIT_WATCHDOG` – w testach to **błąd**, nie zaliczenie.

Wynik na RTX 5090 (Wayland, okno bez fokusu): 50/50 uruchomień (`test_anim_easing` ×25, `test_lua_pcp` ×25)
zakończonych samodzielnie kodem 0; w 5 uruchomieniach PCP wątek zdarzeń czekał w `poll` 100 ms po
deinicjalizacji (znacznik `MWGODOT_WAYLAND_WAKE`) – po sygnale proces się zakończył; strażnik nie zadziałał
ani razu. Wcześniejsza wersja z samym strażnikiem: 1 na 12 uruchomień kończona kodem 3.

Harness: limit czasu = błąd (kod ≠ 0), `job_lua_rtx.sh` wypisuje liczbę wybudzeń i znaczników strażnika,
`XAUTHORITY` z bieżącego Xwayland (ścieżka nie trafia do logu). Okna testów na komputerze użytkownika
uruchamiane z `--display-driver wayland`: okno X11 (XWayland) bez fokusu i zasłonięte dostaje od kompozytora
klatki co kilkaset ms (`test_lua_builtin` 162 s zamiast 4 s, `test_lua_pause` – czas symulacji 0,2 s na
1 s; to samo z `--disable-vsync`), a Godot na Wayland obsługuje stan „suspended” bez blokowania.
`test_anim_easing` przyjmuje `--no-focus=1` (okno bez przejmowania fokusu jak pozostałe testy).

### 17.2. Potential Character Progression: dźwięk, tekstury, okna, komunikaty – odblokowanie (punkt 2)

Kontrolowane środowisko audio (bez głośników i bez wpływu na sesję użytkownika – wszystko w chmurze na Xvfb):
OpenMW 0.51 z OpenAL Soft na sterowniku „wave” (`ALSOFT_DRIVERS=wave`, plik WAV), port ze sterownikiem
`Dummy` i `--audio-record` (AudioEffectRecord na szynie Master, zapis przy zamykaniu). `tools/lua_compare.py`
parsuje oba WAV (także float/extensible), dzieli na segmenty (okna 20 ms, FFT) i porównuje częstotliwość
(±4 %), czas (±0,1 s / 15 %) i poziom względny (±3 dB). Zasoby testu generowane (`synthetic_lua.
_luacmp_assets`): tony WAV dla rekordów SOUN, MP3 muzyki (ffmpeg), tekstury DDS ramek mwui, przycisków, pasków,
ikon atrybutów i obrazów klas okna awansu – bez zasobów gry.

Przypadek **ambient** (ton, klik z głośnością, plik z wysokością 2, pętla i stop, `streamMusic`/`stopMusic`
z music.lua, stany `is*Playing`): po poprawkach zgodny (segmenty 440 Hz 1 s, 1200 Hz 0,12 s −6 dB, 880 Hz
0,5 s −12 dB, pętla 440 Hz −6 dB). Znalezione i poprawione błędy portu:

| Błąd portu | OpenMW | Poprawka |
|---|---|---|
| pętla dźwięku z przerwą między powtórzeniami | OpenAL zapętla bufor bez przerwy | strumienie zapętlone (`MWAudio.looped`: WAV `LOOP_FORWARD` na całą długość, MP3/Ogg `loop`) |
| `ambient.streamMusic` traktowane jak muzyka MWScript (chroniona), playlisty GDScript obok music.lua | Lua → `MusicType::Normal`, MWScript → `MWScript`; muzykę wybiera `scripts/omw/music/music.lua` | `mw_music.gd` przepisany jak `SoundManager` (typy muzyki, `updateMusic`, fade); gdy music.lua włączony, playlisty GDScript nie działają (bez podwójnej mechaniki) |

Jedno świadome okno tolerancji (`audio_latency_windows` w `ambient.json`): muzyka uruchomiona `streamMusic`
i zatrzymana przez music.lua w następnej klatce – w porcie słychać ~0,1 s początku, w OpenMW nic (OpenAL Soft
buforuje strumień dłużej niż klatka). To opóźnienie wyjścia, nie semantyka API; stan `isMusicPlaying` jest
porównywany, a dłuższy segment tej częstotliwości nadal jest błędem.

Przypadek **pcp** rozszerzony o tekstury i zrzut okna awansu (`shot_check`: ten sam prostokąt w obu silnikach,
średnia różnica pikseli 12,1, udział pikseli różnych o > 40 – 7,3 %, progi 16 / 12 %) i rekord gracza
(`p_pcp_record`). Poprawione: dzieci widżetów nie były przycinane do rodzica (MyGUI przycina – `clip_contents`),
pusta nazwa rekordu gracza (zapas: rekord NPC `player`). Komunikaty (`ui.showMessage`) i okna (`ui.create`,
warstwy) potwierdzone porównaniem i zrzutem.

`tools/lua_mod_api_usage.py`: aliasy typów (`local Player = types.Player`), dziedziczenie Player → NPC → Actor,
interfejsy opcjonalne. PCP: wszystkie używane symbole „oryginał” (8) albo „zgodne” (26) → **odblokowany**
(`converter/mwcore/lua_verified.json`: GitHub `Qlonever/pcp-openmw`, commit `fca67512…`, MIT, skróty 10 plików
`00 Core`, dowody: porównania ambient/pcp, testy portu). Mod pozostaje wyłączony, dopóki użytkownik go nie
włączy w profilu.

### 17.3. Wbudowane skrypty OpenMW (punkt 3)

Włączone teraz 12 (było 8): doszły `scripts/omw/ai.lua` (I.AI), `music/music.lua`, `music/settings.lua`,
`music/actor.lua`. Zablokowane 24 z powodem w `godot/mwlua/builtin_scripts.json`: aktywacja/użycie
przedmiotów przez Lua (`activationhandlers`, `usehandlers` – mechanika portu w GDScript, przejęcie wymaga
przeniesienia kolejności handlerów), `crimes`, kontrolery mechaniki (`self.controls`), kamera Lua i jej
ustawienia, sterowanie i przypisania akcji, walka (I.Combat, `onHit`), konsola Lua, `cellhandlers`,
`esmfallbacks` (kontekst LOAD). Strony ustawień tych skryptów nie są włączane, dopóki port ich nie czyta
(byłyby atrapą).

### 17.4. Kamera, animacje, efekty, ruch, walka, AI, muzyka (punkt 4)

- **AI** (`localscripts.cpp`): `_isFleeing`, `_getActiveAiPackage`, `_iterateAndFilterAiSequence`,
  `_startAiCombat/Pursue/Follow/Escort/Wander/Travel` na `MWAi` (pakiety tylko do odczytu: type, target,
  sideWithTarget, destPosition, distance, duration, isRepeat, idle) – I.AI z `scripts/omw/ai.lua` bez zmian.
  `actor.stance` z AI: stan dobycia jak `ActionWeapon/ActionSpell::prepare` (wander/travel/escort/follow/
  pursue/activate chowają broń).
- **Muzyka**: § 17.2 (music.lua, actor.lua – zdarzenia celów walki `OMWMusicCombatTargetsChanged`, śmierć).
- **Kamera / kolejka animacji / VFX / ruch gracza z Lua / walka z Lua** – nie przeniesione w tej turze (tabela
  zgodności: brak albo częściowe; zablokowane skrypty z § 17.3).

### 17.5. API: debug, nearby (punkt 5)

- `openmw.debug` (pakiet gracza): `RENDER_MODE` (liczby jak OpenMW), `toggleRenderMode` (tryby, które port ma:
  Wireframe, Scene, Pathgrid, CollisionDebug, Water – przez konsolę; pozostałe – błąd), `toggleGodMode/
  isGodMode`, `toggleAI/isAIEnabled`, `toggleCollision/isCollisionEnabled`, `toggleMWScript/
  isMWScriptEnabled`; brak: `reloadLua`, NAV_MESH_RENDER_MODE, `setNavMeshRenderMode`, przeładowanie shaderów.
- `types.Actor.isInActorsProcessingRange`.
- `nearby.castRay` + `COLLISION_TYPE` + `RayCastingResult`: promień i kula (radius) przez fizykę Godota,
  `ignore` (obiekt, lista, tablica), klasy kolizji z węzłów portu (World/Door/Actor/HeightMap/Camera/
  VisualOnly), Water – płaszczyzna poziomu wody komórki gracza; `radius` z `ignore` – błąd jak OpenMW.
  Porównanie z OpenMW (`api11b`, rekord `p_castray`): chybienie z `ignore`, kula trafiająca kapsułę gracza na
  tej samej wysokości (+130), stałe – zgodne; test portu: podłoże, NPC, `ignore` z tablicą.
- **Nie zrobione**: `castRenderingRay`, nawigacja (`findPath`, `castNavigationRay`…), `openmw.postprocessing`
  (port nie ma łańcucha post-processingu OpenMW), `openmw.content` (kontekst LOAD). Tabela:
  `docs/LUA-API-ZGODNOSC.md` – 2196 symboli: oryginał 164, zgodne 339, zaimplementowane 174, częściowe 207,
  brak 1312.

### 17.6. Wbudowane skrypty a GDScript – bez podwójnej mechaniki (punkt 6)

Zasada: skrypt wbudowany jest włączany dopiero wtedy, gdy odpowiadająca mechanika GDScript ustępuje mu
miejsca albo jej nie dubluje. Sprawdzone: music.lua włączony → `mw_music.lua_playlists`, playlisty i muzyka
śmierci GDScript wyłączone (`test_lua_ai`: walka nie przełącza muzyki obok music.lua); `ai.lua` steruje tym
samym `MWAi` (pakiety jedne, test usunięcia walki); skrypty walki, aktywacji, kontrolerów pozostają
zablokowane, bo mechanika portu działa bez nich (włączenie dałoby podwójne wykonanie).

### 17.7. Wiele modów Lua naraz (punkt 7)

`test_lua_multi.gd` (16 sprawdzeń) i przypadek porównania **multi** (OpenMW 0.51 = port): trzy mody
testowe (A – interfejs i zdarzenia, B – globalny stan w zapisie, C – celowe błędy: wyjątek w handlerze
zdarzenia, w `onUpdate` i błąd składni) razem z MTA i PCP: komunikacja przez interfejsy i zdarzenia globalne/
lokalne, kolejność ładowania, trwałość danych każdego moda po zapisie i wczytaniu, izolacja błędów (błąd
moda C wyłącza tylko jego skrypt/handler, pozostałe mody i MTA/PCP działają dalej).

### 17.8. Regresja i RTX 5090 (punkt 8)

- **Komputer użytkownika, RTX 5090** (commit `782bfa5a3f`, `.mwgodot-e11/job_final.sh`): budowa mw_lua 7 s;
  bez okna: `test_lua_runtime` 11, `test_lua_api` 53, `test_lua_mta` 20, `test_lua_pause` 22, `test_lua_builtin` 62,
  `test_lua_pcp` 24, `test_anim_blend` 16, `test_anim_easing` 5, `test_lua_ai` 30, `test_lua_multi` 16,
  `test_lua_lifecycle` 24 – wszystkie zaliczone, kod 0, bez wycieków; pomiar 100/500/1000/2000 skryptów:
  0,29/1,29/2,23/4,14 ms na klatkę. **Z oknem** (Vulkan Forward+ „NVIDIA GeForce RTX 5090”, Wayland, okno bez
  fokusu – bez przejmowania klawiatury i myszy; profil i zapisy użytkownika nietknięte), 3 kolejne przebiegi:
  8 testów (`builtin`, `pcp`, `lifecycle`, `pause`, `mta`, `anim_easing`, `ai`, `multi`) + 3 uruchomienia gry na
  prawdziwych danych (konwersja lokalna `.mwgodot-e11/prof_mta` + `base`, Vivec Arena, wbudowane skrypty, MTA i
  PCP, 900 klatek, wyjście) w każdym – **33/33 uruchomień zakończonych samodzielnie kodem 0**, 0 zadziałań
  strażnika, 0 wycieków przy zamykaniu, 0 błędów Lua i GDScript w grze; wybudzenia wątku Wayland: 2 (oba
  zakończone normalnie). Wcześniej ten sam przebieg wykazał: spowolnienie okien X11 (§ 17.1), 6 błędów MTA przy
  uruchomieniu gry bez wtyczki moda w danych (błąd konfiguracji zadania – poprawiony na profil `prof_mta`)
  i wycieki przy zamykaniu (niżej).
- **Wycieki przy zamykaniu** (punkt 1 – zwalnianie zasobów): gra z PCP zostawiała 16 456 obiektów i 7 774
  zasobów CanvasItem – elementy UI Lua bez warstwy (np. strony ustawień) nie były w drzewie sceny, a `Ext`
  (RefCounted) tworzył cykle rodzic ↔ dzieci. `mw_lua_ui.gd` zwalnia teraz wszystkie elementy w `_exit_tree`
  i zrywa cykle → 0. `test_lua_lifecycle` bez okna zostawiał 2 obiekty (5 na 6 uruchomień na komputerze
  użytkownika): grający utwór muzyki – AudioServer zwalnia odtwarzanie dopiero w następnym przebiegu pętli,
  a `MWMusic.update` od razu startował kolejny utwór. Wyjście z gry (`request_quit`, także `core.quit` z Lua)
  wyłącza dźwięk i muzykę, zatrzymuje odtwarzanie i czeka 0,1 s + klatkę → 0 w 6/6. `run_tests.sh` sprawdza
  wycieki w `test_lua_pcp`, `test_lua_multi`, `test_lua_lifecycle` (wyciek = błąd).
- **Chmura** (Godot 4.8-stable, Xvfb/lavapipe, OpenMW 0.51, mody MTA i PCP z GitHuba): pełny
  `tools/run_tests.sh --keep-going` na końcowym kodzie (`782bfa5a3f`) – **wszystkie zaliczone**: pytest konwertera, launcher
  (25), konwersja i wypiekanie przyrostowe, 149 uruchomień testów Godota (≥ 3884 sprawdzeń, w tym `test_lua_ai`
  30, `test_lua_multi` 16, `test_lua_pcp` 24, `test_lua_lifecycle` 24 z kontrolą wycieków), porównania z OpenMW
  0.51: **multi, ambient (nagranie dźwięku), api11b (z castRay), pcp (ze zrzutem), mta_equipment** – zgodne,
  zrzuty. Dodatkowo przypadek ambient 3 razy z rzędu – zgodny za każdym razem.
- Budowa z czystego klonu – nie powtarzana w tej turze (zmiana tylko w `register_types.cpp`; budowa
  przyrostowa na komputerze użytkownika i w chmurze bez ostrzeżeń); ostatnia pełna – § 16.10.
- Wyniki Xvfb/lavapipe nie zastępują testu na RTX 5090; na RTX sprawdzone są testy Lua, animacji i uruchomienia
  gry z modami wymienione wyżej, nie cały zestaw 144 testów.

### 17.9. Otwarte

Kamera Lua (tryb statyczny, macierze), kolejka animacji i VFX, `self.controls` (ruch gracza i aktorów z Lua),
walka przez I.Combat, aktywacja/użycie przez Lua, przestępstwa, konsola Lua, `castRenderingRay`, nawigacja
(`findPath`…), `openmw.postprocessing`, `openmw.content` (LOAD), 575 brakujących symboli `openmw.types`
(głównie rekordy i pola typów rzadko używanych przez mody). Kolejność: według użycia w modach z GitHuba
(`tools/lua_mod_api_usage.py`).

## 18. Część 11B – obejście Waylanda, podział mechanik, aktywacja/użycie/przestępstwa/konsola przez Lua, nawigacja, typy (2026-12-21, trzecia tura)

Polecenie: 2026-12-21 18:57 (11 punktów). Odniesienie: OpenMW 0.51.0. Etap 11C nie jest rozpoczęty. Commity lokalne:
`f72dfb0ba3`, `aac0a193b0`, `44eaa405fc`, `19499a8e98`, `b7e5302ae7`, `d944e861ec` i commit dokumentacji (push – użytkownik).

### 18.1. Obejście błędu zamykania Waylanda – bezpieczeństwo, izolacja, zgłoszenie (punkt 1)

- **Izolacja**: obejście przeniesione z rozszerzenia Lua do osobnego GDExtension `mw_platform`
  (`gdextension_platform/`, `godot/mw_platform.gdextension`), budowanego w `tools/build_mw_lua.sh` obok `mw_lua`.
  `mw_lua` nie ma już kodu zamykania; `mw_platform` nie zależy od Lua ani mechaniki gry.
- **Zakres** (wszystkie warunki naraz, inaczej nic nie jest instalowane): Linux, Godot 4.8.x
  (`Engine::get_version_info`), DisplayServer „Wayland”, poza edytorem, `MWGODOT_WAYLAND_EXIT_FIX` różne od `0`.
  `MWPlatform.wayland_exit_fix_status()` podaje stan albo powód pominięcia (`test_platform.gd`: headless, X11,
  wyłącznik; na RTX 5090 z Waylandem – „aktywne przy zamykaniu”).
- **Bezpieczeństwo** (przegląd poprzedniej wersji):
  - biblioteka przypinana w pamięci (`dlopen(RTLD_NOLOAD | RTLD_NODELETE)`) – wątek pomocniczy i obsługa sygnału
    nie mogą trafić w odmapowany kod, gdy silnik wyładowuje rozszerzenia (wcześniej zależało to od przypadkowego
    braku `dlclose`);
  - sygnał RT wybierany spośród wolnych (obsługa domyślna, bez `SA_SIGINFO`), z `SA_RESTART` – inne wywołania
    systemowe wątku są wznawiane; obsługa pusta (bezpieczna asynchronicznie); `poll()` zwraca EINTR zawsze;
  - sygnał tylko do wątku „Wayland Events”, gdy jego bieżące wywołanie systemowe to `poll`/`ppoll`
    (`/proc/self/task/*/syscall`); przerwanie przed ustawieniem `thread_done` jest nieszkodliwe (odczyt bez danych
    → EAGAIN → 0, pętla wraca do `poll`);
  - pomocnik kończy się, gdy wątek „Wayland Events” przestaje istnieć (`pthread_join` w `destroy` wrócił) –
    dalsze zamykanie silnika (np. oczekiwanie na zadania puli wątków) nie jest objęte obejściem; strażnik (kod 3,
    `MWGODOT_EXIT_WATCHDOG` + stan wszystkich wątków na stderr) działa tylko, gdy ten wątek nadal istnieje po 8 s.
    Poprzednia wersja kończyła proces po 8 s niezależnie od przyczyny – w jednym z 54 uruchomień na RTX
    (`test_lua_pcp`, 1 wybudzenie) zadziałała, przyczyny nie dało się już ustalić (brak zrzutu); test policzony
    jako błąd.
- **Dowód na RTX 5090** (pusty projekt bez żadnych rozszerzeń, `--display-driver wayland`, 60 uruchomień
  w każdym wariancie, `.mwgodot-e11/job_wl_repro.sh`): **bez obejścia 5/60 zawieszeń** (wątek główny w futex,
  „Wayland Events” w `poll`), **z samym `mw_platform` 0/60** (6 wybudzeń, wszystkie zakończone normalnie).
  Testy gry: 40/40 czystych zamknięć z obejściem.
- **Zgłoszenie dla projektu Godot**: `docs/GODOT-ZGLOSZENIE-WAYLAND-EXIT.md` (po angielsku: wersja, kroki,
  minimalny projekt, analiza `WaylandThread::destroy`/`_poll_events_thread` – `wl_display_roundtrip` w wątku
  głównym zjada odpowiedź, wątek zdarzeń zostaje w `poll(-1)`; trzy propozycje poprawki, m.in. `wl_display_sync`
  + `flush` bez dyspozycji w wątku głównym; drobny błąd `revents | POLLIN`). Nie wysłane – decyzja użytkownika.

### 18.2. Podział odpowiedzialności GDScript ↔ wbudowane skrypty Lua (punkt 2)

`godot/mwlua/mechanics.json` – rejestr 20 mechanik z trybem:
**replace** (w OpenMW mechanikę wykonuje skrypt Lua – gdy jego skrypty są włączone, port wykonuje ją w Lua,
a kod GDScript jest wyłączony: UI modes, rozwój umiejętności, muzyka, strony ustawień, szablony mwui, kamera,
sterowanie gracza i aktorów, trafienie w walce), **hook** (w OpenMW C++ z handlerami Lua – GDScript wykonuje,
Lua dostaje zdarzenia w tych samych miejscach i może zablokować: AI, pauza, aktywacja, użycie przedmiotów,
przestępstwa, konsola, komórki, LOAD), **gdscript** (tylko C++: fizyka ruchu, efekty magii, MWScript).
`main.lua_owns(mechanika)` / `MWLuaHost.lua_owns` zastąpiły doraźne warunki; `main.mechanic_ran` liczy wykonania
po obu stronach. Środowisko Lua z modami zawsze ładuje wbudowane skrypty (jak OpenMW), więc właściciel nie zależy
od zestawu modów; bez modów Lua nie ma środowiska – wszystko GDScript (odpowiedniki sprawdzane porównaniami).
`test_mechanics_owner.gd` (bez Lua i z modem Lua; 161/163 sprawdzeń): spójność rejestru z `builtin_scripts.json`
i `builtin.omwscripts`, właściciel każdej mechaniki, rozwój umiejętności (użycie, książka, odsiadka) dokładnie
jedną stroną, playlisty GDScript nieaktywne obok music.lua.

### 18.3–18.5. Aktywacja, użycie przedmiotów, przestępstwa przez Lua (punkt 4) i odblokowane skrypty (punkt 8)

- **Aktywacja** (`activationhandlers.lua`, I.Activation): `Player::activate` i `obj:activateBy` → tylko
  `objectActivated` (onActivate globalny, onActivated lokalny); domyślna akcja wyłącznie z
  `world._runStandardActivationAction` (akcja po aktualizacji Lua – `main.activate_standard`, dla aktora innego
  niż gracz: skrypt OnActivate albo drzwi `door_activated_by`). AI (AiActivate, otwieranie drzwi przez NPC)
  także przez Lua. MWScript `Activate` – bez Lua (jak `InterpreterContext::executeActivation`). Typy ESM4
  (puste – port wczytuje tylko ESM3), `types.Actor.activeEffects` (getEffect/set/modify/remove/pairs, nazwy jak
  `EffectKey::toString` z GMST), `core.magic` (stałe, `EFFECT_TYPE` – 143 efekty), `types.Door` (STATE,
  getDoorState, isOpen, isClosed, activateDoor).
- **Użycie przedmiotów** (`usehandlers.lua`, I.ItemUsage): przeciągnięcie na postać (`onAvatarClicked`) →
  `_onUseItem`; domyślne użycie z `world._runStandardUseAction` z `force` (`bypassBeastRestrictions`); szybkie
  klawisze i cykl przedmiotów – bez Lua (jak OpenMW).
- **Przestępstwa** (`crimes.lua`, I.Crimes): `types.Player.OFFENSE_TYPE`, `_runStandardCommitCrime` → MWCrime.
- **Konsola Lua** (`console/menu|player|global|local.lua`): `Console::execute` → `handleConsoleCommand` (luap,
  luag, luas na zaznaczonym obiekcie, tryb w tytule, „No Lua handlers for console”), `self.object`,
  `ui.setConsoleSelectedObject`; `openmw.postprocessing` – port nie ma potoku post-processingu: łańcuch pusty,
  `load` kończy się błędem jak dla nieznalezionego shadera (bez udawanych shaderów).
- **Porównania z OpenMW 0.51** (nowe przypadki `activation`, `actortypes`): kolejność handlerów obiektu → typu →
  onActivate, blokada, ruch drzwi w następnej klatce, stany drzwi, `activateDoor`, activeEffects, EFFECT_TYPE,
  `commitCrime` – zgodne. **Wbudowane skrypty: włączone 19 (było 12), zablokowane 17** z powodem: kontrolery mechaniki ×4
  (w tym `animationcontroller`), kamera i jej ustawienia, sterowanie ×5 (ustawienia, playercontrols,
  actionbindings, smoothmovement, gamepad), walka ×4, `cellhandlers`, `esmfallbacks`.
- **Błędy znalezione po drodze i poprawione**: drzwi bez dźwięku otwarcia (null w danych) przerywały aktywację
  błędem skryptu; gracz rasy zwierzęcej zakładał pełne hełmy i buty (brak `canBeEquipped` – sNotifyMessage13/14/15);
  MWScript `Activate` powiadamiał Lua; **`tools/lua_compare.py` pomijał po cichu wiersze sond niebędące poprawnym
  JSON-em** (sondy z tekstem bez cudzysłowów – część rekordów nie była porównywana; teraz to błąd porównania,
  sondy poprawione, wszystkie przypadki porównane ponownie – zgodne); zrzut okna PCP pod obciążeniem robiony po
  zamknięciu okna (okno trzymane dłużej); testy z uproszczonym `main` bez nowych metod.

### 18.6. Nawigacja i typy (punkty 5 i 7)

- `nearby.findPath` (punkty kontrolne, tolerancja, statusy DetourNavigator), `findNearestNavMeshPosition`,
  `findRandomPointAroundCircle`, `castNavigationRay`, `NAVIGATOR_FLAGS`, `COLLISION_SHAPE_TYPE`,
  `FIND_PATH_STATUS` na siatce portu (NavigationServer3D) – **częściowe**: jeden rozmiar agenta, `areaCosts`
  i `UsePathgrid` bez odpowiednika; test portu w `test_lua_ai.gd` (39 sprawdzeń). `castRenderingRay` – brak.
- `types.Actor`: getEncumbrance, getCapacity, getWalkSpeed/getRunSpeed (+ aliasy), getBarterGold/setBarterGold,
  isOnGround, isSwimming (porównane – zgodne), getCurrentSpeed (częściowe). `types.NPC`: dyspozycja,
  set/modifyFactionRank (gracz i frakcja główna NPC), join/leaveFaction, reputacja, expel/clearExpelled/isExpelled
  (porównane – zgodne, także komunikaty błędów), setWerewolf.
- Tabela: 2196 symboli – oryginał 164, **zgodne 383** (było 339), zaimplementowane 240, częściowe 228,
  **brak 1181** (było 1312).

### 18.7. Czego nie zrobiono w tej turze (punkty 3–7)

Kamera Lua (`camera.lua` – zastąpienie `mw_camera.gd`, tryb statyczny, macierz widoku, przesunięcie projekcji),
kolejka animacji (`playQueued`, `clearAnimationQueue`) i VFX (`addVfx`…), `self.controls` (ruch gracza
i aktorów z Lua – `playercontrols`, kontrolery mechaniki), I.Combat (`combat/local.lua` zastępujące trafienie
w `mw_combat.gd`), `castRenderingRay`, `openmw.content` i skrypty LOAD (`esmfallbacks.lua`), pozostałe
~1180 symboli (głównie pola rekordów `openmw.types` i `core`). Są to mechaniki „replace”: ich włączenie wymaga
wyłączenia odpowiadającego kodu GDScript i porównania zachowania – zostają w kolejności z roadmapy.

### 18.8. Regresja, czysty klon, RTX 5090 (punkty 9–10)

- **Czysty klon** (chmura): `git clone` + `bash tools/build_mw_lua.sh --godot … --jobs 2` od zera – pobranie
  OpenMW 0.51, LuaJIT, OSG, godot-cpp, ICU, yaml-cpp, SDL2, budowa ICU, `mw_lua` i nowego `mw_platform`,
  rejestracja obu rozszerzeń, `test_lua_runtime` 11/11 i `test_platform` 3/3 – kod 0.
- **Pełna regresja w chmurze** (Godot 4.8-stable, Xvfb/lavapipe, OpenMW 0.51, mody MTA i PCP) na końcowym kodzie
  (`d944e861ec`) – **wszystkie zaliczone**: pytest, launcher, konwersja, 155 uruchomień testów Godota (≥ 4282
  sprawdzeń, w tym nowe `test_platform`, `test_mechanics_owner` ×2, `test_lua_activation`, `test_lua_console` ×2)
  i **7 porównań z OpenMW 0.51**: multi, activation, actortypes, ambient, api11b, pcp, mta_equipment. Mechanika
  bez modów (cała reszta zestawu – gra bez środowiska Lua) i z wieloma modami Lua (multi, PCP+MTA+mody testowe).
  Wcześniejsze przebiegi tej tury znalazły: test AI z uproszczonym `main`, test wbudowanych skryptów oczekujący
  zablokowanego `activationhandlers`, test konsoli oczekujący starego komunikatu, zrzut PCP pod obciążeniem –
  poprawione.
- **RTX 5090** (`d944e861ec`, `.mwgodot-e11/job_final2.sh`): budowa `mw_lua` + `mw_platform` 9 s; bez okna 17/17
  testów; z oknem (Wayland, bez fokusu) **4 przebiegi × 18 uruchomień = 72/72 zakończonych samodzielnie kodem 0**
  (13 testów, 3 uruchomienia gry na prawdziwych danych z wbudowanymi skryptami, MTA i PCP – bez błędów Lua
  i GDScript, 2 uruchomienia gry bez modów – bez środowiska Lua), 0 zadziałań strażnika, 0 wycieków; pusty projekt
  z `mw_platform` 20/20. Wcześniejszy przebieg tej tury: jedno zadziałanie strażnika w starej wersji (§ 18.1)
  i jeden błąd testu aktywacji zależny od FPS (drzwi nie dojechały w 120 klatek przy wysokim FPS – test czeka
  teraz na stan Idle według czasu).

## 19. Część 11B – podsystemy: kamera i sterowanie, animacje i walka, świat i nawigacja, pozostałe API (2026-12-21/22)

Praca w czterech blokach funkcjonalnych zamiast pojedynczych symboli. Po każdym bloku: regresja w chmurze
(`tools/run_tests.sh --keep-going`, Xvfb + lavapipe), porównania z OpenMW 0.51 przez `tools/lua_compare.py`,
testy na RTX 5090 użytkownika (`.mwgodot-e11/job_block.sh`: testy headless + 2 przebiegi z oknem Wayland bez
fokusu, gra na danych bazowych z MTA i PCP oraz bez modów) i lokalny commit. Push – użytkownik.

### 19.1 Blok A – kamera i sterowanie (commit 5f2ee4f17c)

- `self.controls` (ActorControls w C++, `Actors::updateLuaControls`) dla gracza i NPC, `self:enableAI`,
  `self.ATTACK_TYPE`; kontroler gracza czyta sterowanie z Lua (`playercontrols.lua`, `actionbindings.lua`,
  `smoothmovement.lua`, `gamepadcontrols.lua`, `playercontroller.lua`).
- Kamera z `camera/*.lua`: tryb Static, `setStaticPosition`, `getViewTransform`, przesunięcie projekcji, poprawka
  `setPreferredThirdPersonDistance`; logika kamery GDScript wyłączona przy Lua (zostaje odpowiednik MWRender::Camera).
- Zdarzenia akcji MWInput do Lua (`onInputAction`), `Actor.setStance`, `controls.use` gracza i NPC, strony
  ustawień Lua w oknie opcji.
- Jednokrotne wykonanie mechanik: `test_mechanics_owner` (rejestr `godot/mwlua/mechanics.json`), sterowanie myszą,
  klawiaturą i gamepadem w `test_lua_controls` (zdarzenia wejścia Godota → MWInput → Lua).
- Porównanie `lua_compare controls` – zgodne.

### 19.2 Blok B – animacje i walka (commit 17f586640a)

- Kolejka animacji (CharacterController `mAnimQueue`): `playQueued`, `clearAnimationQueue`,
  `skipAnimationThisFrame`, VFX aktora i świata, `_onPlayAnimation`, klucze tekstowe i koniec animacji do Lua;
  MWScript PlayGroup/LoopGroup na tej samej kolejce.
- I.Combat (`combat/local.lua`, `interface.lua`) ze zdarzeniem Hit i `Actor._onHit`; `actorcontroller.lua` /
  `globalcontroller.lua` (ModifyStat, Unequip, Lock/Unlock, ModifyItemCondition).
- Błąd znaleziony porównaniem: gracz w OpenMW nie rusza się, gdy animacja 1. osoby ma tylko idle (ruch sterowany
  animacją) – port poruszał gracza; poprawione (`isMovementAnimationControlled`) i konwerter eksportuje modele
  1. osoby (`xbase_anim.1st.nif/.kf` i warianty).
- Drugi wariant zawieszenia przy zamykaniu na RTX 5090 (wątek główny w `poll` po zakończeniu wątku zdarzeń
  Waylanda): strażnik fazy 2 (zrzut wątków i `_exit(3)` po 30 s) oraz `wl_display.sync` przy braku postępu.
  Powtórzenia: 1/15 zawieszeń przed poprawką, 0/140 po niej; ścieżka `wl_display.sync` w tych 140 przebiegach
  ani razu nie była potrzebna, więc skuteczność samego „kopnięcia” nie jest dowiedziona – chroni strażnik.
- Porównania `combat` i `controls` – zgodne; RTX: headless 19/19, okno 2×20 bez błędów, gra z MTA+PCP i bez modów
  bez błędów skryptów.

### 19.3 Blok C – świat i nawigacja (commit d9513a7e4e, razem z częścią 1 bloku D)

- `nearby.castRenderingRay` (tylko w trakcie obsługi zdarzeń wejścia, jak w OpenMW) i `asyncCastRenderingRay`
  na geometrii renderowanej (skinning CPU, maski wody, roślinności i VFX).
- Nawigacja: `Actor.getPathfindingAgentBounds`, `agentBounds` i `areaCosts` w `findPath`/`findRandomPointAroundCircle`/
  `castNavigationRay`; mapy nawigacji wypiekane osobno dla rozmiarów aktora i kosztów terenu, krawędzie PGRD jako
  linki (warstwa pathgrid), koszt drzwi; wnętrza z samą wodą rozpoznawane.
- `openmw.content` i skrypty LOAD (`esmfallbacks.lua` zamiast warstwy GMST w GDScript – mechanika
  `esm_fallbacks` przeniesiona na Lua), rekordy modyfikowalne przez `content.*.records`, GMST i zmienne globalne.
- `cellhandlers`: `onNewExterior`, komórki zewnętrzne spoza danych z terenem domyślnym, `types.LevelledCreature`
  (rekordy, `getRandomId` jak `getLevelledItem`), `Cell.displayName`, `Cell.pathGrid`, `core.land`,
  `core.getFormId`, `GameObject:getBoundingBox`, rekordy Activator/Book/Door/Ingredient/Light/Misc/Potion/Probe/
  Static oraz zaklęcia, zaklęcia przedmiotów i efekty magiczne w układzie pól OpenMW.
- Błąd znaleziony porównaniem (api11b): identyfikatory obiektów widoczne w Lua miały postać portu
  („plik#N”) zamiast RefNum OpenMW. Teraz `GameObject.id` i `tostring` używają formatu OpenMW (`0x` +
  indeks pliku treści << 24 | numer referencji; lista treści zaczyna się od `builtin.omwscripts`).
- Porównanie `world` – zgodne.

### 19.4 Blok D – pozostałe API

Część 1 (commit d9513a7e4e, razem z blokiem C):
- Post-processing Lua: pliki `.omwfx` z VFS (`shaders/`) tłumaczone na shadery obliczeniowe GLSL i wykonywane
  jako CompositorEffect (techniki, uniformy, cele renderowania, przebiegi ping-pong); `openmw.postprocessing`
  (`load`, `enable`, `disable`, `setUniform*` ze sprawdzaniem typu i rozmiaru); ustawienie `post_processing`
  domyślnie wyłączone jak w OpenMW. Ograniczenia (w tabeli): bez shaderów wierzchołków i compute z .omwfx, bez
  mieszania (`blend`), UI rysowane po efekcie. Zasoby RenderingDevice zwalniane przy wyjściu (wcześniej
  „RIDs … leaked” – błąd znaleziony na RTX 5090). `test_lua_postfx`: chmura (lavapipe) 3/3 i RTX 5090 23/23 –
  na RTX przez XWayland: okno Wayland bez fokusu jest zawieszane przez kompozytor (`window_can_draw = false`,
  test kończy się teraz wtedy błędem zamiast czekać do przekroczenia czasu).
- `world.createRecord` / `createRecordDraft`: identyfikatory `Generated:0x…` (licznik wspólny z alchemią,
  zaklinaniem i ActiveSpells, zapisywany z grą), tylko pola obsługiwane przez `tableToX` OpenMW, `tostring` jak
  `RefId::toDebugString` (`Empty{}`, `Generated:0x0`), obiekty z nowych rekordów przez `world.createObject`.
- `core.dialogue` (magazyny DIAL, odpowiedzi, warunki), brakujące tabele stałych (`types.Apparatus.TYPE`,
  `types.Creature.TYPE`, `types.Book.SKILL`, `debug.NAV_MESH_RENDER_MODE`) – przypadek `constants`.
- Pad w `test_lua_controls` (lewa gałka → oś MoveForwardBackward z `actionbindings.lua`, prawa – obrót).

Część 2 (ten commit):
- Rekordy: wszystkie pola `types.*Record` (Weapon, Armor, Clothing, Apparatus, Lockpick, Probe, Repair, Container,
  Book, Potion, Ingredient, Light, Miscellaneous, Activator, Door, Static, Creature, NPC z `travelDestinations`,
  `baseCreature`, `isAutocalc`), `types.Player.birthSigns`, `core.factions`, `core.regions` (wszystkie regiony),
  `core.mwscripts` (tekst źródłowy skryptów), `core.sound.records`, `tostring` rekordów umiejętności/atrybutów –
  przypadek `records` (79 → 124 rekordów porównanych, zgodne). Błędy znalezione porównaniem: pusta ścieżka modelu/ikony
  (`meshes/`, `icons/`), pisownia identyfikatora w `tostring`, alfa koloru światła, podwójny rekord gracza w
  magazynie NPC, `baseDisposition` gracza, nieznany identyfikator w polu rekordu (`RefId::deserializeText` daje pusty).
- `types.Actor.spells` (add/remove/clear/canUsePower, błąd dla skryptu lokalnego innego aktora), `activeSpells`
  (add z indeksami efektów źródła, pairs, pola ActiveSpellEffect z nazwą jak `getMagicEffectString`,
  `activeSpellId`, isSpellActive, remove), zaznaczony czar i przedmiot – przypadek `spells`, `test_lua_spells`.
- `types.Player.quests` (stage, started, finished, addJournalEntry) i `journal` (wpisy z datą, tematy) – przypadek
  `journal`; `Journal::setJournalIndex` rozpoczyna zadanie także dla MWScript.
- `Door.destCell/destPosition/destRotation`, `Lockable` klucz/pułapka (stan zapisu, klucz otwiera zamek),
  `Container.getCapacity/getEncumbrance`, `Miscellaneous.getSoul/setSoul` (także obiektu w świecie – dusza
  przechodzi do inwentarza przy podniesieniu), `Item.setEnchantmentCharge`, `Player.setCrimeLevel`,
  `set/isTeleportingEnabled` (błąd: odczyt nie widział stanu MWScript), `get/setBirthSign`, `addTopic`,
  `world.mwscript.getGlobalScript/getLocalScript` (zmienne lokalne), `world/nearby.getObjectByFormId`,
  `world.advanceTime` – przypadek `types_d`, `test_lua_types_d`.
- Szkice Weapon/Armor/Clothing/Container (zakres typu jak `tableToWeapon/Armor/Clothing`) – przypadek `world`.
- Tabela zgodności: generator rozpoznaje typy dostępne przez pole (`types.EQUIPMENT_SLOT.Helmet` =
  `types.Actor.EQUIPMENT_SLOT.Helmet`) i moduł opisany typem o tej samej nazwie (`debug.Debug.*` = `debug.*`) – część
  spadku liczby „brak” wynika z tego powiązania, nie z nowego kodu; zaktualizowane nieaktualne wpisy bloku B.
  Stan: brak 844 → 118 z 2194 symboli (zgodne 1156, zaimplementowane 549, częściowe 207, oryginał 164).

Część 2, druga tura (ten sam commit):
- `core.weather` (przypadek `weather`, `test_lua_weather`): pogody jako obiekty `MWWorld::Weather` portu
  (`MWWeather.wx`, kopia wartości Fallback jak konstruktor `Weather`) – obliczenia pogody, opady, efekty
  cząsteczkowe (ścieżka `[Models]`), pętle dźwięków (`Ambient/Rain_Loop_Sound_ID` z głośnością przejścia zamiast
  stałej tabeli), grzmoty, wiatr i postprocessing czytają je w każdej klatce, więc zmiana z Lua działa od razu.
  Magazyn (#, [i], [id], ipairs/pairs), interpolatory pory dnia, walidacja (`Value must be greater than 0`,
  `Value must be a finite number`), `changeWeather`, funkcje stanu aktywnej komórki. Błędy znalezione przy okazji:
  wiatr był surowym `Wind_Speed` zamiast `calculateWindSpeed` (8×, losowe wahania – GetWindSpeed, kąt deszczu),
  brakujący klucz Fallback dawał wartości domyślne portu zamiast 0 / szarości 0,5 (`Fallback::Map`), animacja
  `idlestorm` (zasłanianie się przed burzą, `updateIdleStormState`) w ogóle nie istniała, efekt burzy obracał się
  także bez burzy, `isQuasiExterior`/`hasSky` komórek „behave like exterior” zawsze false.
- Postprocessing: blok `omw` uzupełniony do układu `fx::StateUpdater` OpenMW 0.51 (`ambientColor`, `skyColor`,
  `sunVec`, `isWaterEnabled`, `frameNumber` jako int) i wypełniany wartościami gry (`weatherID`, `nextWeatherID`,
  `weatherTransition`, `windSpeed`, `sunVis` = Glare_View × glareFade, `sunPos` tarczy z odwróceniem w nocy,
  `isInterior` dla komórek z niebem) – wcześniej część pól była zerami (shadery z `omw.skyColor` nie kompilowały
  się). `debug.triggerShaderReload` / `setShaderHotReloadEnabled` – kompilacja zmienionych plików technik
  (`PostProcessor::updateLiveReload`).
- `types.NPC/Creature.createRecordDraft` (przypadek `drafts`, `test_lua_drafts`): szablon, pola jak `tableToNPC` /
  `tableToCreature`, walidacja frakcji i rangi (`getValidRanksCount`), usługi; `world.createRecord` dopisuje rekord
  do części dynamicznej magazynu (po kopii gracza), `world.createObject` tworzy aktora z wyglądem z rekordu.
  Przy okazji: `servicesOffered` rekordów NPC/stworzeń (wcześniej brak pola), `tostring` tabel typów (`NPC`) i
  `baseType` jako tabela tylko do odczytu, obiekt z `world.createObject` po teleporcie zachowuje tożsamość.
- `types.Item.isRestocking` i mechanika towarów uzupełnianych kupca (NPCO z liczbą ujemną – handel nie zmniejsza
  zapasu, `ContainerItemModel::removeItem`); wcześniej liczba ujemna była zamieniana na dodatnią.
- `GameObject:teleport` obiektu świata do innej komórki i MWScript `PositionCell` / `Position` przez granicę
  komórki (World::moveObject – ten sam obiekt, węzeł w komórce docelowej, stan w zapisie gry; `test_lua_teleport`);
  wcześniej błąd „not supported” w dzienniku, a PositionCell NPC ignorował komórkę.
- `debug.reloadLua` (`test_lua_reload`): przeładowanie po klatce, dane skryptów i pamięć zachowane, interfejs Lua
  wyczyszczony, skrypty MENU startują w stanie gry (magazyn globalny aktywny – zmiana w GDExtension).
- Touchpad kontrolera (`onTouchPress/Move/Release`, `TouchpadEvent`) – wcześniej obsługa zdarzeń była pusta
  (atrapa); zdarzenia z `Input.get_joy_touchpad_*` Godota (`test_lua_touch`).
- Przegląd symboli „częściowych” porównaniem z OpenMW (przypadek `partials`): naprawione `Cell.__tostring`
  (`interior(…)` / `exterior(x, y, "sys::default")`), `waterLevel` (nil bez wody, −1 dla zewnętrznych),
  `world.cells` jako magazyn, `Inventory.isResolved/resolve` pojemników (było zawsze true – atrapa),
  `self == self.object` (false jak w OpenMW), drzwi bez modelu w danych porównawczych (OpenMW nie wstawia obiektu
  bez modelu do sceny). Pozostałe z listy (czas, pola GameObject, objectIsInstance/baseType, Cell, nearby) zgodne.
- Dane porównawcze: drzwi z teleportem prowadzą do osobnej pustej komórki „Lua Test Annex” (drzwi do tej samej
  komórki stawały się dla OpenMW punktem powrotu i `Scene::playerMoved` przenosiło gracza – zmieniało wyniki innych
  przypadków), `activateDoor` na drzwiach z teleportem – błąd jak `MWClass::Door::setDoorState`.
- Upływ czasu (`world.advanceTime`, odpoczynek, czekanie, podróż, trening, więzienie): `Actors::fastForwardAi`
  (wędrowiec do losowego dozwolonego punktu siatki ścieżek, podróżny do celu, liczniki czasu eskorty/podążania –
  `test_fast_forward`) i `Actors::rest`: czas efektów i ładowania przedmiotów = godziny × 3600 / skala czasu
  (wcześniej 3600 s na godzinę – przedmioty ładowały się 30× szybciej), kondycja NPC przy czekaniu, efekty magii
  aktorów w zasięgu; podróż i trening wcześniej w ogóle nie odliczały efektów.
- MWScript: `StartScript` z obiektem docelowym (jawne odwołanie albo obiekt skryptu lokalnego – ImplicitRef);
  skrypt globalny działa z tym obiektem jako odwołaniem domyślnym, `MWScript.object` zwraca go (przypadek
  `types_d`); wcześniej cel był pomijany.
- Testy dopasowane do zachowania OpenMW potwierdzonego porównaniem: `self == obiekt z nearby` → false
  (`test_lua_api`), obiekt z `createObject` po teleporcie zachowuje id (`test_lua_lifecycle`).
- `test_lua_combat`: tolerancja ModifyStat uwzględnia odnawianie kondycji w czasie wolnych klatek (niestabilny test).
- Tabela zgodności: brak 118 → 0; zgodne 1156 → 1343, zaimplementowane 556, częściowe 207 → 123, oryginał 172
  (2194 symboli).

Część 2, trzecia tura (ten sam commit):
- Statystyki NPC i stworzeń z Lua działają w mechanice portu (przypadek `npcstats` – sonda CUSTOM dołączana do NPC
  przez `addScript`, `test_lua_api`): `AttributeStat`/`SkillStat` base, modifier (ujemny staje się ubytkiem jak
  `AttributeValue::setModifier`), damage, progress; `DynamicStat` base/modifier (maksimum zdrowia, magii i
  kondycji NPC z modyfikatorem, bieżąca bez zmian) i current; `LevelStat` (poziom = GetLevel MWScript, postęp,
  skillIncreases); `AIStat` (podstawa jak SetFight, modyfikator efektów) i `ReputationStat`. Wcześniej zapisy NPC
  trafiały do osobnego słownika czytanego tylko przez Lua (mechanika ich nie widziała – atrapa). Kolejność
  zastosowania zapisów jak `std::map<CachedStat>` OpenMW (setter, indeks, pole) – zmiana siły po zapisie podstawy
  kondycji przelicza kondycję tak samo jak w OpenMW. Przy okazji: kondycja stworzenia ignorowała SetFatigue
  (podstawa z MWScript), konwerter dawał aktorom bez AIDT AI 0 zamiast `NPC::blank`/`Creature::load`
  (30/30/30, stworzenie walka 90, ucieczka 20), reputacja NPC we frakcji nie liczyła `iAutoRepFacMod/LevMod`.
- `types.Actor.getCurrentSpeed`: `Actor::getCurrentSpeed` (getMaxSpeed × współczynnik ruchu, ×0,75 w bok, 0 przy
  paraliżu/powaleniu) zamiast prędkości fizyki – przypadek `controls` (chód naprzód = getWalkSpeed, bok 0,75).
- Ścieżki obrazów jak `Misc::ResourceHelpers::correctResourcePath` z VFS: konwerter zapisuje spis nazw obrazów
  (`world/vfs_images.json`, bez treści), `BirthSignRecord.texture`, ikony przedmiotów/atrybutów/umiejętności
  (`correctIconPath`) i tekstury pogody wybierają .dds, oryginalne rozszerzenie albo plik w katalogu głównym.
  Wcześniej ikony zawsze z oryginalnym rozszerzeniem (w Morrowindzie `.tga` z rekordu zamiast `.dds` z BSA), a
  tekstury zawsze `.dds`. Przypadek `records` z trzema nowymi ikonami (tylko .tga, .dds, brak) i obrazem znaku.
- `ActorActiveSpells.add`: `ignoreSpellAbsorption` (flaga efektu w applyProtections), składnik –
  `rollIngredientEffect` celu dla każdego indeksu (miejsce IRDT – konwerter zapisuje `slot` przy lukach),
  `Index out of range`, `quiet` (komunikat sNotifyMessage50 tylko dla gracza) – `test_lua_spells`.
- `animation.getTextKeyTime` / `getCurrentTime` w czasie pliku KF (początek wycinka klipu + czas stanu, klucze
  grupy z czasami bezwzględnymi) – przypadek `combat` z grupą 2,5–3,5 s w danych porównawczych.
- `camera.setCollisionType`: bity świata, drzwi, aktorów i terenu jako klasy ciał portu (jak `nearby.castRay`)
  wykluczane z promienia i sfery kamery (`test_lua_controls`).
- Narzędzie porównań: znacznik końca „RLF_LUA DONE” pasował do „RLF_LUA DONE_G” sondy globalnej, więc wyniki sondy
  gracza mogły być ucięte przy obciążeniu (przypadek `constants` niezaliczony w regresji D9) – teraz całe słowo.
- Tabela zgodności: częściowe 123 → 16 (zgodne 1433, zaimplementowane 573); w tym aktualizacja nieaktualnych opisów
  nawigacji (granice agenta, koszty obszarów i flagi działały od bloku C – status „zaimplementowane”, porównanie
  1:1 niemożliwe przy innym rastrze siatki).

Część 3 (ten sam commit):
- `nearby.castNavigationRay` jak `DetourNavigator::raycast`: wielokąt startowy w półwymiarach agenta, przejście
  przez wielokąty siatki portu wzdłuż odcinka (najwyżej 16, `std::array<dtPolyRef, 16>`), wynik – najbliższy punkt
  ostatniego wielokąta do końca odcinka; wcześniej przybliżenie krokami rzutu na siatkę. Przypadek `world`
  (krótki i daleki promień, inne granice agenta) – zgodny z OpenMW.
- `debug.toggleRenderMode` NavMesh (wielokąty siatki z kolorami `areaToCol` / `heatToColor` wg
  `setNavMeshRenderMode`, brzegi, połączenia drzwi i siatki ścieżek), ActorsPaths (drogi AI i walce agenta jak
  `createAgentPathGroup`), RecastMesh (geometria wejściowa wypieku, kolor wg nachylenia jak
  `duDebugDrawTriMeshSlope`, bez tekstury kratki) – wcześniej tylko ostrzeżenie.
- Statusy: `interfaces.*` (36 wbudowanych skryptów, żaden zablokowany) i `types.Player` – zgodne.
- Dane testowe: stworzenie syntetyczne dostało jawne AIDT (bez niego OpenMW daje stworzeniu walkę 90 – po
  poprawce konwertera wcześniejsze testy z tym stworzeniem kończyły się walką, `test_progress` czekał bez końca).
- Testy niestabilne pod obciążeniem (regresja D11): `test_lua_combat` – tolerancja odnowy kondycji zależna od
  czasu, `test_lua_weather` – `calculateWindSpeed` jest błądzeniem losowym (czekanie do wejścia w przedział
  zamiast stałych 20 klatek), `test_lua_nav` – sztuczna droga AI przy wstrzymanym AI (wcześniej przesuwała aktora
  pod promień).

Część 4 – post-processing (ten sam commit):
- `mw_postfx.gd` przepisany na potok rastrowy RenderingDevice zamiast shaderów obliczeniowych: shader
  wierzchołków przebiegu (własny albo `s_DefaultVertex`) i fragmentów rysują trójkąt pełnoekranowy jak
  PingPongCanvas, mieszanie `blend=(równanie, źródło, cel)`, prawdziwe pochodne (dFdx, mipmapy przy
  `texture`). Nagłówek jak `Fx::Pass::getPassHeader`: OMW_API_VERSION 5, OMW_REVERSE_Z, OMW_HDR/NORMALS/
  USE_BINDINGS, wszystkie `omw_Get*` (głębia, `omw_GetWorldPosFromUV` w jednostkach świata MW, normalne,
  zniekształcenia, adaptacja oka), światła przebiegu (`pass_lights` – PPLightBuffer: 39 świateł, sortowanie,
  odrzucenie poza bryłą widzenia), stałe dla uniformów statycznych i blok std140 dla pozostałych.
- Bufory wymiany i `mResolve` jak `PingPongCanvas::drawImplementation` (3 bufory RGBA8 czyszczone na 0,5,
  lastShader/lastPass), render targety z formatem (`internal_format`, GL_RGB z alfą 1), filtrami, zawijaniem,
  mipmapami i `clear_color` (czyszczenie przy zmianie łańcucha i rozmiaru), `SizeProxy` (współczynnik przed
  rozmiarem – wcześniej odwrotnie), samplery 1D/2D/3D z VFS (wolumeny DDS), `LuminanceCalculator` dla `hdr`.
- Macierze: rzutowanie sceny Godota (odwrócone Z jak bufor głębi) z osią Y GL i widok w jednostkach MW –
  wcześniej widok w metrach Godota przy pozycji oka w jednostkach MW, a głębia nie pasowała do macierzy.
- Bloki compute odrzucane z komunikatem: OpenMW 0.51 je parsuje, ale PingPongCanvas rysuje je geometrią bez
  `glDispatchCompute` (brak określonego wyniku do odtworzenia).
- `test_lua_postfx` 27 → 35: własny shader wierzchołków z mieszaniem, sampler 1D i 3D, głębia liniowa
  i położenie w świecie, światła przebiegu, `debug.omwfx` (normalne pass_normals), `bloomlinear` + `adjustments`.
- Tabela zgodności: częściowe 16 → 0 (zgodne 1447, zaimplementowane 575, oryginał 172 z 2194).

Weryfikacja części 2–4: regresja w chmurze D12 (Xvfb/lavapipe, OpenMW 0.51) – 193/193. RTX 5090 (zadanie
blokD2, testy bez okna + 2 przebiegi z oknem, bez przejmowania wejścia): nowe testy post-processingu (shader
wierzchołków, mieszanie, samplery 1D/3D, głębia, położenie w świecie, normalne, światła, bloomlinear) zaliczone
na sprzęcie. Wykryte na szybkim sprzęcie zależności testów od liczby klatek zamiast czasu – poprawione:
`test_lua_weather` (koniec idlestorm – czas animacji), `test_lua_combat` (krew przez zdarzenie lokalne →
globalne), `test_lua_postfx` (zrzut po zmianie łańcucha; punkty z animowaną sceną wyłączone z porównania
odwrócenia, wymagane ≥ 4 punkty stałe). Ponowne zadanie RTX (blokD2b): testy bez okna 31/31, przebiegi
z oknem 2 × 23/23 (w tym `test_lua_postfx` 35/35, gra z modami i bez), bez wycieków i błędów skryptów.

### 19.5 Porównania symboli „zaimplementowane” z OpenMW 0.51 (2026-12-22)

575 symboli miało dotąd tylko testy w Godocie. Siedem nowych przypadków `tools/lua_compare` uruchamia te same
sondy w OpenMW 0.51 i w porcie; porównywane są wartości, kolejkowanie zmian i treść komunikatów błędów.

| Przypadek | Zakres |
|---|---|
| `camera` | wszystkie funkcje `openmw.camera`, tryby, granice kątów |
| `coreapi` | `core.magic`, `contentFiles`, `GameObject`, `Cell`, `Inventory`, `world`, `types` |
| `localapi` | `ambient`, `core.sound`, `animation`, `debug`, `input`, `nearby`, `postprocessing`, `self`, `ui` |
| `content` | skrypty LOAD: 13 magazynów rekordów, GMST, zmienne globalne, fallbacki i skutki w grze |
| `menu` | skrypty MENU: zapis, lista, wczytanie, usunięcie, przejścia stanu |
| `reload` | `debug.reloadLua`: onSave/onLoad, magazyn, timery |
| `inputev` | klawiatura i mysz przez xdotool na ekranie Xvfb, `ui.MouseEvent` |

`lua_compare.py` ma teraz sondy MENU i LOAD, dźwięk bez nagrania (`sound`) i wiersze `RLF_INPUT` (xdotool,
wyłącznie na ekranie Xvfb porównania).

Błędy portu znalezione tymi porównaniami i poprawione:

- **Kolejność rekordów.** Konwerter zapisywał rekordy alfabetycznie, a ESMStore trzyma je w kolejności wczytania.
  Zmieniało to `records[i]` w Lua oraz przeglądy magazynu w grze: części ciała, czary startowe, skrypty startowe.
  `WORLD_EXPORT_VERSION` 31 – istniejące dane wymagają ponownego eksportu świata.
- **`input.setControlSwitch` nie działało wcale** (błędny układ argumentów gospodarza).
- **Animacje NPC były niewidoczne dla `openmw.animation`** („Object has no animation”), a bezczynność i ruch nie
  były zgłaszane jako grane grupy. `hasAnimation` działa też dla obiektów bez kontrolerów.
- **`menu.saveGame`** zapisywało poza katalogiem postaci i pomijało nazwę slotu, `menu.STATE` miało zamienione
  Running i Ended. Nagłówek zapisu zawiera teraz pełną listę plików zawartości, także `.omwscripts`; brak takiego
  pliku przy wczytaniu jest zgłaszany jak w OpenMW.
- **Własne efekty magiczne** (`content.magicEffects.records.MojEfekt`) były odrzucane. Dostają stały numer
  wyznaczony z identyfikatora, więc zapisy pozostają zgodne.
- **`world.setSimulationTimeScale(NaN)`** psuło czas gry; brakowało sprawdzania liczb skończonych, a zmiana nie była
  odkładana do końca aktualizacji.
- **`Cell:getAll` dla komórek poza sceną** zwracało pustą listę. Działa odczyt, `teleport`, `split`, `moveInto`,
  zamki i pułapki takich obiektów. `world.getCellByName` znajduje też nazwane komórki zewnętrzne.
- **Stan przedmiotu** (zużycie, dusza) ginął przy `split`, `moveInto` i `teleport` z ekwipunku.
- **`nearby.findPath` i pokrewne**: statusy, wybór wielokąta, punkty pośrednie i losowanie jak w Detour; droga
  zawiera przecięcia krawędzi wielokątów.
- **Post-processing**: łańcuch działa także przy wyłączonym renderowaniu, opisy shaderów są tłumaczone.
- **Kamera**: brak ograniczenia pochylenia, brak zawijania obrotu, złe pole widzenia i zasięg podstawowy.
- **Wejście**: `isIdle` reagowało na nieprzypisane klawisze, `getAxisValue` na klawisze ruchu, a zdarzenie klawisza
  Shift, Ctrl i Alt miało odwrócony własny modyfikator.
- Identyfikatory obiektów utworzonych w grze (`@0x…`), zaokrąglanie argumentów całkowitych i kilkadziesiąt
  komunikatów błędów.

Świadoma różnica: wysokość punktów siatki nawigacji różni się w obrębie jednego woksela recast (6,8 j.), bo port
wypieka siatkę przez Godota. Sonda sprawdza ją z tą tolerancją.

Weryfikacja: regresja w chmurze E2 (Xvfb/lavapipe, OpenMW 0.51) – 200/200. Oczekiwania ośmiu starszych testów
zmieniono tam, gdzie porównanie z OpenMW wykazało inne zachowanie oryginału (`getPausedTags`, wartości
`menu.STATE`, odłożona skala czasu, łańcuch post-processingu, losowy punkt siatki, treść błędu nieznanego pola).

RTX 5090 (testy bez okna + przebiegi z oknem, bez przejmowania wejścia): pierwsze zadania wykazały trzy sporadyczne
błędy. Każdy miał przyczynę w teście, nie w porcie; wymagania zostały zachowane albo zaostrzone:

- `test_lua_cells` – ryby poza zasięgiem przetwarzania aktorów nie mają aktywnej fizyki
  (`Actors::update` → `setActorActive(false)`, `PhysicsSystem` pomija takich aktorów), więc ławica rozstawiona nad
  wodą tam zostaje. Test wymusza ławicę przy powierzchni i sprawdza oba przypadki: w zasięgu opada pod wodę, poza
  zasięgiem stoi w miejscu rozstawienia.
- `test_lua_combat` – NPC z tarczą losowo blokuje cios (`blockMeleeAttack`: obrażenia 0, bez krwi). Test sprawdza
  teraz osobno cios zablokowany i niezablokowany.
- `test_lua_pause` – wyciek 4 obiektów przy wyjściu: dźwięk grający w chwili gołego `quit()` w teście. Minimalny
  projekt: 37/150 przebiegów z wyciekiem `AudioStreamPlaybackWAV`/`AudioStreamWAV`, z wyjściem jak
  `main.request_quit` 0/150. Gra kończyła się poprawnie; 21 testów Lua wychodzi teraz tak samo jak gra.
- `lua_compare ambient` (chmura) – muzyka zatrzymywana przez `music.lua` gra w porcie dokładnie jedną klatkę, jak
  nakazuje skrypt; przy renderowaniu programowym klatka trwa ok. 0,15 s, czasem dłużej, i przekraczała sztywny próg
  0,25 s. Sonda porównuje teraz stan muzyki już w pierwszej klatce, a dopuszczalna długość wynika ze zmierzonego
  czasu tej klatki. Pod obciążeniem ten sam krótki dźwięk słychać też w OpenMW.

Regresja w chmurze E3 po tych zmianach: 199/200; jedyny niezaliczony, `lua_compare ambient`, po poprawce 4/4 (w tym
2 pod obciążeniem). Całej regresji po tej ostatniej poprawce nie powtarzano – zmienia ona tylko sondę i narzędzie
porównania tego przypadku.

RTX 5090 (Godot 4.8-stable, Vulkan Forward+), zadanie blokE4 z poprawionymi testami: bez okna 29/29, z oknem
3 × 23/23; 0 błędów skryptów i Lua, 0 wycieków, 0 przerwań przez limit czasu.

### 19.6 Co zostaje w 11B

Symboli „brak” i „częściowe”: 0. „Zaimplementowane”: 18, których nie da się porównać w tym środowisku –
`input.TouchEvent` (wymaga fizycznego touchpada kontrolera) i pola rekordów ESM4 (port i OpenMW bez plików ESM4
nie mają takich rekordów).

## 20. Etap 11C – mody Lua na danych gry i wydajność (2026-12-22)

Zakres ustalony z użytkownikiem: mody z GitHuba na danych gry, duże mody z archiwów użytkownika, wydajność.
Modernizacja grafiki i interfejsu poza zakresem.

### 20.1 Mody

Świat na komputerze użytkownika wyeksportowano ponownie do wersji 31 (2887 komórek; niezależna weryfikacja 2925/2925
plików), po pełnej kopii poprzedniego.

| Mod (MIT) | Porównanie z OpenMW 0.51 (świat syntetyczny) | Dane gry |
|---|---|---|
| Wayfinder 2.1.1 | `wayfinder`, `questui` – zgodne | scenariusze autora: journey 46/46, s 27/27, g 13/13 |
| OTC Infinite Arrows and Bolts, Skill Gain Multiplier, No Weapon and Armor Wear | `otc` – 39/39 sprawdzeń autora w obu silnikach | w zestawie |
| Custom Skill Caps 1.1.0 | `csc` – zgodne | w zestawie |
| Skill Multiplier (oraz wersja Uncapped) | `skillmult`, `skillmult_uncapped` – zgodne | w zestawie (bez Uncapped) |

`modset`: osiem modów naraz (powyższe bez Uncapped, a także PCP i Dynamic Morag Tong Armor) – zgodne z OpenMW 0.51.
`test_lua_modset.gd`: zapis, odczyt i ten sam zapis w grze bez modów – ekwipunek bez strat. Na danych gry test
objął sześć modów (bez PCP i Morag Tong Armor).

Te wersje odblokowuje `converter/mwcore/lua_verified.json` (SHA-256 skryptów); zmiana skryptu przywraca blokadę
(`converter/tests/test_lua_mods_11c.py`).

### 20.2 Błędy portu znalezione modami i naprawione

- API wywołane z korutyny zwracało `nil` (metafunkcje działały na głównym stanie Lua) – przypadek `coroutine`.
- Stosy ekwipunku jak `ContainerStore`/`InventoryStore`: założona lub zużyta sztuka to osobny stos z trwałą
  tożsamością; identyfikator obiektu Lua nie zmienia się przy zużyciu ani przełożeniu.
- `onQuestUpdate` nigdy nie był wywoływany.
- Stos trybów GUI z menu głównym (`I.UI.addMode`/`removeMode`/`setMode`) i zdarzenia `UiModeChanged`.
- Tekstury DDS w interfejsie Lua i post-processingu nie były wyświetlane.
- Postęp i podstawa umiejętności zapisywane z dokładnością float32, jak w OpenMW.
- `--cell=<nazwa>` komórki zewnętrznej stawiało gracza w pustce; `--headless-size` nie działało bez profilu ustawień.
- Wyciek przy wyjściu: 85 obiektów w Seyda Neen (nieodebrane żądania wczytania modeli w tle).
- `tools/lua_mod_api_usage.py` zgłaszało moduły moda o nazwie `ui.*` jako brakujące API.

### 20.3 Wydajność (dane gry, komputer użytkownika, bez okna)

| Pomiar | Przed | Po |
|---|---|---|
| Czas skryptów na klatkę, scenariusz g Wayfindera (profiler) | 16,8 ms | 5,5 ms |
| Otwarcie okna zadań Wayfindera, zatrzymanie gry | 3,9–4,2 s | 0,32 s |
| Najdłuższa klatka w 40 s marszu od Seyda Neen, pusta pamięć animacji | 3696 ms | 268–305 ms |
| To samo, kolejne uruchomienie | 454 ms | 280 ms |

Każdy wiersz to pojedyncze przebiegi, więc różnice rzędu kilkudziesięciu ms mieszczą się w rozrzucie.

- Układ interfejsu Lua: `Flex` liczył każde dziecko dwa razy na każdym poziomie, więc koszt rósł jak 2^głębokość
  (strona ustawień z 7,8 tys. węzłów: 7–9 s w chmurze). Zapamiętywanie pomija poddrzewo dopiero wtedy, gdy przebieg
  z tymi samymi danymi nic nie zmienił. Łączny czas `ui.render` z ośmioma modami w chmurze: 41,7 → 6–8 s; układ
  identyczny w 499/499 porównanych drzew.
- Biblioteki animacji NPC przygotowywane w tle po starcie; wcześniej pierwsza postać danej budowy zatrzymywała grę.
- Geometria siatki nawigacji przy przejściu między komórkami czytana po jednej komórce na klatkę (było 75–90 ms naraz).
- `nearby.*`: typ obiektu zapamiętany przy dodaniu do sceny. Odnajdywanie aktora po identyfikatorze przez indeks.
- `--lua-prof=1`: czas i liczba wywołań API Lua wg operacji, raport przy wyjściu.

Zostaje ok. 135–220 ms na wczytanie trzech komórek przy przejściu granicy. Zmierzono bez okna, więc te liczby nie
obejmują pracy karty graficznej ani kompilacji shaderów; przebiegi z oknem – § 20.4.

### 20.4 Weryfikacja

Regresja w chmurze F3 (Xvfb/lavapipe, OpenMW 0.51): 211/211. Po niej zmieniono tylko `test_lua_postfx.gd` (niżej),
sprawdzony osobno.

RTX 5090 (Godot 4.8-stable, Vulkan Forward+), okno bez fokusu:

- blok11C: testy Lua bez okna 29/29, z oknem 22/23 w obu przebiegach. Niezaliczony był `test_lua_postfx`: okno
  X11 rysowało ok. 1 klatkę/s (154 s zamiast 5 s; przyczyny spowolnienia nie ustalono, prawdopodobnie wygaszony ekran
  lub zasłonięte okno), więc scena zmieniała się między zrzutami. Test zatrzymuje teraz czas sceny na czas porównań,
  progi bez zmian: 2/2 na RTX 5090 mimo wolnego okna.
- Wayfinder: journey 46/46, s 27/27, g 13/13; 0 błędów Lua i skryptów, 0 wycieków (tak samo bez okna).

Marsz 40 s od Seyda Neen, ta sama trasa, okno Wayland na RTX 5090:

| Przebieg | Mediana klatki | p99 | Najdłuższa |
|---|---|---|---|
| pierwszy | 11,1 ms | 27,5 ms | 1375 ms |
| drugi | 11,0 ms | 27,5 ms | 392 ms |

Długich klatek pierwszego przebiegu (1375, 907, 517 ms) nie rozłożono na części; w drugim nie wystąpiły, co pasuje
do jednorazowej kompilacji potoków shaderów, ale nie jest to potwierdzone.

### 20.5 Przejścia między komórkami i pierwsze uruchomienie (2026-12-23)

Przyczynę długich klatek pierwszego marszu z oknem (§ 20.4) ustalono przebiegami z pustą i rozgrzaną pamięcią
shaderów w osobnym katalogu tymczasowym. Pamięć sterownika nie miała znaczenia (przebieg z pustą był jak ciepły), a
kompilacje potoków były pojedyncze. Czas zajmowały shadery materiałów: Godot kompiluje odmianę przy pierwszym
rysowaniu, ok. 0,6 s na RTX 5090, więc grę zatrzymywała np. pierwsza kolcza zbroja albo głowa Argonianina.

- W 7369 modelach danych gry jest 17 odmian shadera `MWLit`. Rysowane są raz pod pierwszym ekranem wczytywania,
  razem z poświatą zaklęć (`main._warm_shaders`, wyłącznik `--warm-shaders=0`).
- Wczytywanie z wyprzedzeniem obejmuje teraz szkielety i części ciała NPC, ich broń oraz roślinność. Materiały
  gotowe są przed wejściem do komórki, po jednym modelu na klatkę.
- Teren: siatka, kolizja i obrazy warstw liczone w wątku (`MWTerrain.preload_async`); wynik jak przy budowie na
  miejscu (`test_terrain_preload.gd`, kolizja z tolerancją 0,1 mm).

Czas wczytania trzech komórek przy przejściu granicy, okno Wayland na RTX 5090, ta sama trasa, 5 przejść:

| | Przed | Po |
|---|---|---|
| Pusta pamięć shaderów | 169–1264 ms | 98–164 ms |
| Rozgrzana | 174–339 ms | 83–168 ms |

Pomiary „po” wykonano, gdy na komputerze działały też inne zadania (obciążenie ok. 7 na 16 wątków). Przygotowanie
shaderów nie zmienia mediany klatki: na przemian z nim i bez niego 14,5 / 20,0 / 14,6 / 14,2 ms.

Zostaje: przy pustej pamięci shaderów jedna klatka 544 ms w trakcie marszu, bez ustalonej przyczyny. Dłuższe
(1,4 i 0,6 s) wypadają na samym starcie.

Weryfikacja: regresja w chmurze G2 211/212 (przygotowanie shaderów dołączone w trakcie, przed testami z oknem –
tylko one go używają). Niezaliczony `lua_compare npcstats`: sonda zaokrąglała regenerującą się kondycję do dziesiątek,
a wartość wynosi ok. 106 (OpenMW 106,0, port 106,1), więc o wyniku decydowała jedna klatka. Sonda podaje teraz dokładną wartość z
tolerancją 3 (nowy klucz `tolerance` w `tools/lua_compare.py`); po poprawce 5/5. Całej regresji potem nie
powtarzano – zmieniono tylko sondę i narzędzie porównania. Dane gry: teren 6/6 komórek, zestaw modów 7/7 i 7/7,
Wayfinder w oknie na RTX 5090 46/46, 27/27, 13/13, 0 wycieków.

### 20.6 Co zostało po tej części

- ~~Patch for Purists, Tamriel Data, Tamriel Rebuilt~~ – § 21.
- Klatka 544 ms przy pustej pamięci shaderów.

## 21. Etap 11C – duże mody: Patch for Purists, Tamriel Data, Tamriel Rebuilt (2026-12-25)

Archiwa użytkownika (`mods/`, poza repozytorium): Patch for Purists 5.0.7, Tamriel Data (SD) 26.08, Tamriel Rebuilt
26.11.19 z „01 Faction Integration”. Zainstalowane przez magazyn modów launchera w osobnym katalogu testowym; profil i
zapisy użytkownika bez zmian, baza tylko do odczytu. Pliki modów i wyniki konwersji zostały na komputerze użytkownika.

### 21.1 Konwersja

| Profil | Czas | Rozmiar | Zawartość | Weryfikacja świata |
|---|---|---|---|---|
| Patch for Purists | 25 s | 88 MB | 26 modeli, 35 tekstur, 385 plików świata | 2925/2925 |
| + Tamriel Data i Tamriel Rebuilt | 5,6 min | 6,3 GB | 36 tys. modeli, 16,7 tys. tekstur, 9075 komórek, 1,7 mln referencji | 9113/9113 |

Usunięte błędy:

- roślinność liczyła wysokość terenu punkt po punkcie w numpy (ponad 8 min na tych danych) – teraz 19 s, wynik co do bitu ten sam;
- „Anuluj” nie działało w etapach świata i roślinności; przerwany eksport świata mógł uchodzić za aktualny;
- 3 modele z osią obrotu XYZ bez kluczy, tekstura TGA z 32-bitową paletą, NaN w normalnych, UV i kolorach wierzchołków
  (117 modeli) – teraz 0 błędów i 0 plików z NaN;
- tekst skryptu kończy się na pierwszym NUL, jak w `ESMReader::getStringView` (799 skryptów).

### 21.2 Tekstury, których port nie rysował

OpenMW rysuje dodatkowe tekstury `NiTexturingProperty` i mapę otoczenia `NiTextureEffect`; port je pomijał. Dotyczyło to
też samej gry (64 modele z mapą otoczenia, np. zbroje szklane i hebanowe, 20 z teksturą dark). `MWLit` liczy je teraz
według `objects.frag`: dark × przed testem alfa, detail × 2, naklejka mieszana alfą, mapa sferyczna dodawana po
oświetleniu z odchyleniem bump i maską gloss, zestawy UV 1–4. `render_lit.gd` sprawdza wartości pikseli wobec wzorów w
obu trybach bufora. Porównania obrazu z OpenMW na modelach gry nie wykonano.

Konwerter modeli ma wersję 0.2.0 (efekty 0.2.1). Ponownie konwertowane są tylko modele, których to dotyczy.

### 21.3 Porównanie z OpenMW 0.51 na tych danych

- **Aktorzy** (13 549): statystyki, umiejętności, frakcje, czary, udźwig – zgodne. Wykryty błąd zaokrąglenia w
  autoobliczaniu (podwójna zamiast pojedynczej precyzji) poprawiony. Zostają dwie pozycje, obie z sondy: dwa rekordy o
  nazwach różniących się apostrofem oraz NPC, który w porcie był już aktywny (inne miejsce startu).
- **Komórki** (9075, wszystkie obiekty): 8643 bez różnic, 432 z różnicami. Różne wpisy wypisane pojedynczo to niemal
  wyłącznie znak zera i zaokrąglenie na granicy, a w okolicy startu – aktorzy aktywni w innym miejscu. Prawdziwe były
  dwie przyczyny: zamek z samym kluczem i część ciała jako obiekt (6 komórek). Obie poprawiono. Powtórki po poprawkach
  nie zdążono odebrać (komputer użytkownika przestał odpowiadać).
- **Skrypty Lua obu modów**: 8,7 tys. rekordów po skryptach LOAD (`tr_records`) i skutki czarów (`tr_magic`:
  przywołania, Blink, Banish, Wabbajack, Distract, Resartus, Fortify Casting, Corruption, Reflect Damage) – zgodne,
  dla Tamriel Rebuilt i dla samego Tamriel Data. Osobno nie sprawdzano: Passwall, twierdz (`strongholds.lua`) i
  `firemothcomp.lua`.

Błędy portu znalezione tymi porównaniami, istotne także bez modów:

| Błąd | Skutek |
|---|---|
| celownik pomijał obiekty z flagą NC | nie dało się wskazać m.in. 76 roślin-pojemników (trama, paprocie, grzyby) |
| przedmioty miały kolizję jak ściany | gracz, NPC, pociski i nawigacja zatrzymywały się na leżących rzeczach; OpenMW nie daje im ciała fizycznego |
| klucz przy poziomie zamka 0 | drzwi w Assemanu i skrzynie w grobowcach Dralas i Ravel były otwarte |
| `world.activeActors` i listy `nearby` jako kopie | skrypt, który zapamiętał listę, nie widział nowych aktorów |
| czar dodany z Lua widoczny od razu | OpenMW pokazuje go od następnej klatki (`ActiveSpells::mQueue`) |
| część ciała ustawiona jako obiekt | błąd Lua przy odczycie komórki |
| kości części ciała rozróżniane wielkością liter | części Tamriel Data nie trafiały na kość |
| limit 10 240 ciał Jolt | w miastach brakowało kolizji; teraz 65 536 |

### 21.4 Gra i wydajność

Objazd 140 komórek Tamriel Rebuilt (`godot/tools/mod_tour.gd`: 45 miast, 25 losowych komórek zewnętrznych, 70 wnętrz):
0 brakujących rekordów i modeli, 0 błędów skryptów. Jedna pozycja listy (pusta komórka „Deep Waters”) nie ma punktu wejścia.

- Strony walki liczone z przeglądu raz na klatkę: `ai.engage` w Narsis 9–13 → 0,8 ms, mediana klatki 68–89 → 43–49 ms (bez okna).
- Pamięć modeli zwalnia najdawniej używane powyżej 4000 (wcześniej rosła bez końca: 2,0 → 4,9 GB po 140 komórkach).

RTX 5090, 1920 × 1080, ukryty ekran, mediana klatki na postoju:

| Miejsce | Aktorzy | Klatka |
|---|---|---|
| Llothanis (33,10) | 19 | 12,2 ms |
| Akamora (30,-11) | 27 | 13,6 ms |
| Aimrah (12,-34) | 48 | 22,5 ms |
| Firewatch (17,15) | 66 | 26,7 ms |
| Narsis (6,-51) | 227 | 67 ms |

Ogranicza procesor (AI, magia, skrypty, animacje), nie karta (0,5–3,5 ms). Te pomiary były **bez działających skryptów
Lua** (§ 21.5) – pełny obraz i poprawki w § 21.7.

### 21.5 Launcher

- Tamriel Data 26.08 i Tamriel Rebuilt 26.11.19 są w `lua_verified.json`: działają bez zgody na nieobsługiwane mechanizmy.
  Inna wersja plików skryptów znowu jest blokowana.
- Folder MWSE nie blokuje moda ze sprawdzoną wersją dla OpenMW.
- Ten sam `.omwscripts` z dwóch modów działa raz, w wersji z ostatniego (jak VFS OpenMW).
- Launcher nie przekazywał konwerterowi list `.omwscripts` sprawdzonych modów, więc w profilu nie powstawał
  `world/lua.json` i skrypty nie działały. Poprawione (`--lua-script`), z testem launcher → konwerter → `lua.json`.
- Katalog danych z `openmw.cfg`, którego nie ma na dysku, wyłączał całe Lua. Teraz jest pomijany z ostrzeżeniem
  „No such dir” (jak `ConfigurationManager::filterOutNonExistingPaths`); `test_mechanics_owner.gd` działa z takim katalogiem.

Za zgodą gracza (2026-12-25): baza przekonwertowana do eksportu 34 (kopia poprzedniej: `kopie-etap11/base-pelna-przed-v34-2026-12-25`,
weryfikacja 2925/2925) i osobny profil launchera „Tamriel Rebuilt” z trzema modami (weryfikacja 9113/9113). Profil
domyślny i zapisy bez zmian. Próba profilu na komputerze gracza: 4 miejsca, 52 skrypty Lua, 0 błędów, 0 braków.
Folder testowy usunięty.

### 21.6 Weryfikacja

Pełna regresja w chmurze (Xvfb/lavapipe, OpenMW 0.51): 228/228. Wcześniejsze przebiegi tego dnia zatrzymały się na
`test_gamepad` (klatki o czasie 0 na obciążonej maszynie) i `test_lua_spells` (losowy rzut alchemii dający czas 0 s); oba
testy mają teraz stałe warunki, a oczekiwane wyniki się nie zmieniły. Nowe: `test_item_solidity.gd`, rozszerzone
`render_lit.gd`, przypadki `tr_records` i `tr_magic` (tylko z danymi gracza) i testy konwertera.

### 21.7 Płynność z działającymi skryptami modów (2026-12-25)

Po naprawie § 21.5 skrypty Lua modów ruszyły i Narsis zwolnił do ok. 133 ms na klatkę. Przyczyny i poprawki:

- **Ekwipunek liczony od nowa.** Tamriel Data pyta o aktywne czary każdego aktora; port za każdym razem rozwiązywał jego
  zawartość z rekordu razem z listami poziomowanymi. `MWInventory` pamięta zawartość i przedmioty; ważność wyznacza numer
  wersji rekordów (`MWActorVisual.rev`), ziarno, odrodzenie i poziom gracza.
- **Lua:** stan aktorów (zasięg, śmierć, postawa, ucieczka) jednym pytaniem na klatkę (`actors.flags`); lista czarów bez
  zmian nie jest budowana ponownie (numer listy); obiekty `world.activeActors` zapamiętane; odczyt pola obiektu bez
  przejścia przez C++; lista węzłów hosta poprawiana w miejscu.
- **MWScript:** funkcje wołane co klatkę przez szyldy i flagi (MenuMode, GetInterior, GetDistance…) przed długą listą nazw;
  SetPos, SetAngle, SetAtStart i podobne nie unieważniają mapy efektów wszystkich aktorów.
- **Aktorzy poza zasięgiem przetwarzania** (w Narsis ok. 160 z 225): bez tonięcia, śledzenia wzrokiem, animacji ciosów
  i unikania zderzeń – jak `Actors::update`. Wcześniej port liczył im to wszystko. Pakiety AI i trwałe efekty sprawdza co
  8. klatkę z sumą czasu; aktor z AiTravel albo działającym czarem – co klatkę.
- Unikanie zderzeń i wybór celu wzroku przeglądają tylko sąsiadów (`mw_near_grid.gd`), w tej samej kolejności co dotąd.
- Aktor stojący na podłożu: pełny krok fizyki co 8. krok, od razu po każdej zmianie.

RTX 5090, 1920 × 1080, ukryty ekran, bez V-Sync, 52 skrypty Lua, mediana klatki na postoju:

| Miejsce | Aktorzy | Przed | Po |
|---|---|---|---|
| Seyda Neen (-2,-9) | 45 | ok. 21 ms (z V-Sync) | 14–16 ms |
| Firewatch (17,15) | 66 | 32–36 ms | 24–29 ms |
| Narsis (6,-51) | 225–232 | 133–146 ms | 49–60 ms |

Pomiary „przed” i „po” z różnych chwil; komputer był równolegle używany, więc „po” powtarzano przy niskim obciążeniu.

Rysowanie w osobnym wątku – § 21.8. Dalsze
koszty w Narsis: Lua ok. 9 ms, AI ok. 9, MWScript ok. 7, animacje ok. 8, rysowanie ok. 11.

Narzędzia: `--lua=0`, `--perf-fn=1`, podział czasu Lua w `--perf=1` (`lua.update.*`). Test: `test_perf_caches.gd`.

Weryfikacja: pełna regresja w chmurze 229 kroków (dwa porównania powtórzone osobno – zajęty ekran testowy), porównania
`tr_magic` i `tr_records` z OpenMW 0.51 na modach gracza zgodne, próba profilu i bazy na komputerze gracza bez błędów.

### 21.8 Rysowanie w osobnym wątku (2026-12-25)

Ustawienie launchera „Rysowanie w osobnym wątku” (`render_thread`, domyślnie włączone) uruchamia grę z
`--render-thread separate`. Tylko Linux x86_64 z biblioteką `mw_platform`; na innych systemach opcja nic nie dodaje, bo tryb
nie był tam sprawdzony. Własny `--render-thread` w parametrach uruchomienia ma pierwszeństwo.

**Awaria przy zamykaniu.** Wcześniejszy opis (wina efektów mgły i odblasku) był niepełny: pada też pusty projekt. To błąd
Godota 4.8, naprawiony w gałęzi master (`docs/GODOT-RENDER-THREAD-EXIT.md`); obejście jest w `mw_platform`. RTX 5090, pusty
projekt: bez obejścia awaria 3 na 3, z obejściem 0 na 15 (X11) i 0 na 6 (Wayland, ukryty KWin).

**Zmiany w porcie:** efekty mgły, odblasku i `.omwfx` dostają dane klatki kolejką serwera renderowania, a zasoby
tworzą i zwalniają w wątku rysowania (`mw_render_thread.gd`); tekstura świateł jest przekazywana jako kopia; przy wyjściu
gra czeka na ostatnią klatkę.

Weryfikacja: pełna regresja w chmurze 231 kroków bez błędów. `run_tests.sh` pomijał `test_lua_postfx.gd` bez ekranu; teraz używa
xvfb-run, a test przechodzi w obu trybach.

**Błędy znalezione przy okazji (dotyczyły też zwykłego trybu):**
- Wyjście z gry z zadaniami tła w kolejce mogło zawiesić proces – błąd puli wątków Godota, także w master
  (`docs/GODOT-ZGLOSZENIE-WORKER-POOL-EXIT.md`, niewysłane). `main.drain_worker_queue()`, `test_exit_worker_queue.gd`.
- Komunikat moda zaraz po wejściu do wnętrza (pauza) zostawiał słońce, otoczenie i światła poprzedniej komórki do zamknięcia
  okna. `mw_lit_lights.gd` działa teraz także w pauzie, jak rysowanie w OpenMW; test w `test_light_controller.gd`.
- Zapis z modami Lua zgłaszał błąd silnika dla każdego skryptu bez danych (ok. 900 na zapis). Bez wpływu na zapisy.

**Próby na RTX 5090** (ukryty ekran, profil Tamriel Rebuilt, 52 skrypty Lua): 120 przejść między komórkami, 40 zapisów
z miniaturą, 30 wczytań i zmiany rozmiaru okna w jednym przebiegu; 26 pełnych uruchomień i zamknięć (X11 i Wayland) z kodem 0,
bez wywołań spoza wątku rysowania. Średnie kolory obrazu w 10 miejscach takie same w obu trybach (poza migotaniem świateł).
Ukryty gamescope jako kompozytor Wayland psuje zamykanie także w zwykłym trybie, więc Wayland sprawdzano w KWin.

Mediana klatki, 1920 × 1080, bez V-Sync:

| Miejsce | Aktorzy | Zwykły tryb | Osobny wątek |
|---|---|---|---|
| Seyda Neen (-2,-9) | 42–47 | 13–16 ms | 10–11 ms |
| (7,-19) | 70 | 27–35 ms | 20–24 ms |
| Firewatch (17,15) | 66 | 27–32 ms | 19–21 ms |
| Narsis (6,-51) | 225–229 | 50–54 ms | 38–44 ms |

Godot oznacza ten tryb jako eksperymentalny. Niesprawdzone: gra na pełnym ekranie w prawdziwej sesji użytkownika.
