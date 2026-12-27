# Licencje i dystrybucja

> To analiza techniczna, nie porada prawna. Przed publicznym wydaniem warto ją potwierdzić z prawnikiem.

## Zasoby Bethesdy

* Repozytorium, wydania, raporty i artefakty CI **nie zawierają** żadnych plików gry ani wyników ich
  konwersji. `.gitignore` wyklucza `*.esm/*.esp/*.bsa`, katalogi `Data Files` i wyniki.
* Wszystkie dane testowe są generowane kodem (`mwconv/synthetic*.py`): geometria, tekstury proceduralne,
  ESM/ESP „Synthville”. Można je publikować na licencji projektu.
* Raport konwersji gracza zawiera ścieżki i nazwy rekordów (metadane) — zostaje lokalnie u gracza.
* Model dystrybucji jak w OpenMW: gracz wskazuje własną legalną instalację, konwersja odbywa się lokalnie.

## Kod projektu

**Decyzja (2026-11-15): GPL-3.0-or-later dla całego repozytorium** (konwerter, launcher, projekt Godot,
wtyczka CS 2.0, GDExtension) — ta sama licencja co OpenMW. Powód: projekt będzie korzystał z kodu forka
OpenMW RLF i być może oryginalnego OpenMW (np. interpreter MWScript, mechaniki, loader NIF), a to wymaga
licencji zgodnej z GPLv3. Pełny tekst: `LICENSE`. Copyright © 2026 OpenMWGodot contributors.

Konsekwencje:

* kod OpenMW i forka RLF (GPLv3) można przenosić — z zachowaniem informacji o prawach autorskich
  i oznaczeniem pochodzenia (plik, wersja/commit OpenMW) w nagłówku przeniesionego pliku i w tym dokumencie;
* każdy rozpowszechniany build (paczka, wydanie) musi mieć dostępny kod źródłowy — repozytorium jest
  publiczne (`homoklikus/OpenMW-Runtime-Localization-Fork`, gałąź `OpenMWGoDot`);
* GPL praktycznie wyklucza wydania na konsole (zamknięte SDK);
* MCP-openMW (`tools/MCP-openMW` w forku, GPLv3) może być teraz użyty także jako kod.

Kod napisany w sesjach 1–3 jest implementacją własną, powstałą na podstawie publicznych opisów formatów:

| Źródło wiedzy | Licencja | Sposób użycia |
|---|---|---|
| NifTools `nif.xml` | BSD-3-Clause | opis formatu NIF (fakty o układzie pól) |
| UESP „Mod File Format” (TES3) | CC BY-SA (tekst) | opis formatu ESM/ESP/BSA – fakty, bez kopiowania tekstu |
| kod OpenMW 0.51 (fork RLF) | GPLv3 | odczyt w celu potwierdzenia konwencji (stała `UnitsPerMeter`, kolejność obrotów referencji, triangulacja „diamond”, zerowanie transformacji korzenia NIF, semantyka skinu, lista ukrytych znaczników). Do sesji 3 żaden fragment nie został skopiowany. |

Przeniesiony kod OpenMW: mechaniki w `godot/scripts/mw/` i `gdextension/src/` (AI, ruch, magia, walka, MWScript) są
przepisane na podstawie kodu OpenMW 0.52 (GPLv3, © OpenMW contributors); komentarze podają nazwę klasy i funkcji źródłowej.
`gdextension_lua` kompiluje pliki `components/lua` OpenMW bez zmian poza łatkami z `tools/patch_openmw_lua.py`.

Kod Godota: `gdextension/src/nav_map.cpp` (wyszukiwanie ścieżki i wygładzanie „funnel”) i `actor_body.cpp` (ruch
`CharacterBody3D`) powstały na podstawie Godota 4.8 – MIT, © Godot Engine contributors, © 2007-2014 Juan Linietsky, Ariel
Manzur; tekst licencji: https://godotengine.org/license.

Przeniesione pliki OpenMW (dane, nie kod):

* `godot/l10n/OMWEngine/*.yaml`, `godot/l10n/Calendar/*.yaml` — pliki lokalizacji silnika z OpenMW 0.51
  (`files/data/l10n/OMWEngine`, `files/data/l10n/Calendar`, GPLv3, © OpenMW contributors), bez zmian. Używane
  przez `mw_l10n.gd` tak jak w OpenMW (ustawienie `preferred_locales` = `[General] preferred locales`).
  To nie są zasoby Bethesdy.
* `godot/l10n/Interface/*.yaml` (z `files/data/l10n/Interface`) oraz `godot/l10n/*/gmst.yaml` (z
  `files/data-mw/l10n`, w wydaniu OpenMW `resources/vfs-mw/l10n`) — GPLv3, © OpenMW contributors, bez zmian.
  Pliki gmst.yaml zawierają tylko identyfikatory GMST (np. „sOptions”), nie teksty gry; teksty są czytane
  w czasie działania z danych gry użytkownika.
* `godot/l10n/OMWCamera/*.yaml`, `godot/l10n/OMWControls/*.yaml` (z `files/data/l10n`) — teksty stron
  ustawień skryptów (zakładka Scripts), GPLv3, © OpenMW contributors, bez zmian.
* `godot/l10n/OMWShaders/*.yaml` (z `files/data/l10n`) — nazwy i opisy shaderów `.omwfx` w panelu F2, GPLv3, bez zmian.
* `godot/ui/omw/omw_*_button_*.png` – ikony przycisków pada z `files/data/textures` OpenMW 0.51 (DDS → PNG bez
  zmian), GPLv3, © OpenMW contributors; pasek podpowiedzi trybu controller menus.

## Zależności i narzędzia

| Komponent | Licencja | Dystrybuowany? |
|---|---|---|
| Godot 4.8 | MIT | tak (silnik/eksport) – wymaga zachowania informacji o licencji (także FreeType, ENet, mbedTLS itd. wg `COPYRIGHT.txt` Godota) |
| godot-cpp 4.8 | MIT | tak (w GDExtension) |
| OpenMW 0.52 `components/lua` i zależności (etap 11B, GDExtension `mw_lua`, pobierane przez `tools/build_mw_lua.sh`, poza repozytorium) | GPL-3.0 | tak (w `libmw_lua`), zgodne – port na GPL-3.0 |
| sol3 (z `extern/sol3` OpenMW) | MIT | tak (w `libmw_lua`) |
| LuaJIT 2.1 | MIT | tak (statycznie w `libmw_lua`) |
| OpenSceneGraph – nagłówki osg i Matrixf/Matrixd/Quat | OSGPL (LGPL 2.1 + wyjątki) | tak (w `libmw_lua`) |
| Python 3, numpy, Pillow | PSF, BSD-3, MIT-CMU | tak, jeśli dołączymy konwerter z interpreterem (np. PyInstaller) – wtedy dołączamy ich licencje |
| PySide6 (Qt 6) | LGPL-3.0 | launcher; zgodne z GPLv3 (w paczce samodzielnej: dołączyć licencje Qt) |
| py7zr | LGPL-2.1-or-later | launcher (archiwa modów); zgodne z GPLv3 |
| SQLite (moduł `sqlite3` Pythona) | domena publiczna | – |
| pytest, scons | MIT | nie (narzędzia deweloperskie) |
| Khronos glTF-Validator (npm) | Apache-2.0 | nie (tylko testy) |


## Grafiki launchera

* `launcher/resources/banner.png` (pejzaż) i `launcher/resources/preview.png` (ilustracja miasta) — wycinki
  z grafiki referencyjnej launchera, którą autor projektu wygenerował w ChatGPT (sesja 3, 2026-11-15).
  Nie pochodzą z gry. Wycięte bez godła, tytułu i podpisu. Warunki OpenAI przypisują prawa do wyników
  użytkownikowi; przed publicznym wydaniem warto to jeszcze potwierdzić w aktualnych warunkach.
* `launcher/resources/openmwgodot.png`, godło, ikony, pejzaż i podgląd proceduralny (zapasowe) — własne,
  rysowane kodem.
* `launcher/resources/godot/icon.svg` — oficjalna ikona Godot Engine z repozytorium Godota
  (`misc/logo/icon.svg`), © 2017 Andrea Calabró, licencja CC BY 4.0 (`launcher/resources/godot/LICENSE.txt`).
  W stopce panelu bocznego wyświetlana w wersji szarej, jak w grafice referencyjnej (zmiana: tylko kolory,
  przeliczane w `art.godot_logo`; plik SVG w repozytorium jest niezmieniony), jako odnośnik do https://godotengine.org; uznanie autorstwa
  w podpowiedzi i w oknie „O projekcie”. Użycie zgodne z polityką znaków towarowych Godot Foundation
  (logo jako odniesienie do silnika, bez sugerowania oficjalnego produktu).
* Logo *Morrowind* / *The Elder Scrolls* (znak towarowy Bethesdy) nie jest częścią repozytorium,
  także w wersji narysowanej przez AI.

## Dane roślinności

* `converter/mwconv/data/remiros_rules.json.gz` — tabela reguł i liczników trawy Remirosa przeniesiona z forka
  OpenMW RLF (`apps/openmw/mwrender/remirosgroundcoverdata.cpp`, gałąź `0.5-world`, 3bfa4c3), wygenerowana przez
  MCP-openMW z wtyczek Remiros' Groundcover 4.1. Zawiera wyłącznie agregaty (gęstości na teksel, udziały statyk,
  liczby roślin w polach 128×128 j., odciski terenu) – bez modeli, tekstur i współrzędnych pojedynczych roślin.
  Modele i tekstury trawy dostarcza gracz (mod Remirosa); nie są częścią repozytorium.

## Trawa: Remiros' Groundcover (zasoby dołączone)

* `converter/mwconv/data/remiros_groundcover/` — 26 modeli NIF i 25 tekstur DDS z **Remiros' Groundcover 4.1**
  (autor: **Remiros**; Nexus Mods, Morrowind, mod 46733), bez zmian, bez wtyczek ESP. Szczegóły:
  `CREDITS.md` w tym katalogu.
* Uprawnienia moda: zasoby wolno używać bez pytania z podaniem autora; konwersja dozwolona z podaniem autora;
  zakaz użycia w plikach sprzedawanych; uwagi autora: „GNU GPL V2”. Zasoby są osobnym dziełem dołączonym do
  programu (agregacja) – kod OpenMWGodot pozostaje na GPL-3.0-or-later.
* Zasoby Bethesdy nadal NIE są częścią repozytorium – te pliki nie zawierają danych z gry.

## Czcionki książek i zwojów (dołączone)

* `godot/fonts/MysticCards.ttf` (czcionka książek – „Journalbook DefaultFont”) i `godot/fonts/DemonicLetters.ttf`
  (pismo daedryjskie) z OpenMW (`files/data/fonts`), bez zmian. Licencja: **SIL Open Font License 1.1**
  (copyright OpenMW Team; oparte na Pelagiad – Isak Larborn, OMWAyembedt – Georg Duffner); pełne teksty licencji
  obok czcionek (`*FontLicense.txt`). OFL pozwala dołączać czcionki do programu (także GPL) bez zmiany nazwy.

## Paleta mapy świata (dołączona)

* `converter/mwconv/data/omw_map_color_palette.dds` – paleta 256 × 1 kolorów mapy świata z OpenMW
  (`files/data/textures`), bez zmian; GPL-3.0 (jak OpenMW i ten projekt). Konwerter koloruje nią wysokości WNAM.

## Domyślne wartości pogody (dołączone)

* `godot/data/openmw_fallback_defaults.json` – wartości `fallback=Weather_*`, `Water_*`, `Moons_*`, `Blood_*` z pliku
  `files/openmw.cfg` OpenMW (liczby, kolory i nazwy tekstur, bez tekstów gry); GPL-3.0 jak OpenMW i ten projekt.
  Używane tylko, gdy w Morrowind.ini / openmw.cfg gracza brakuje klucza. Tekstur nieba nie dołączamy – konwerter
  bierze je z instalacji gracza (`textures/tx_sky_*`, `tx_sun_*`).
* `godot/data/water_nm.png` – mapa normalnych wody z OpenMW (`files/data/textures/omw/water_nm.png`), bez zmian;
  GPL-3.0. Shader wody (`mw_environment.gd`) to port `files/shaders/compatibility/water.frag` z OpenMW (GPL-3.0).
