# Etap 12 – natywna optymalizacja silnika (C++ i GDExtension)

Data: 2026-12-27. Punkt odniesienia: `74f8f68960` (koniec prac nad OpenMW 0.52). Zmiany są w lokalnych commitach, bez `push`.

## Wynik

Mediana czasu klatki w milisekundach, ten sam widok i te same ustawienia (RTX 5090, 1920×1080, bez V-Sync, profil Tamriel
Rebuilt, zasięg i jakość jak w domyślnym OpenMW):

| Miasto (aktorzy) | Przed, z Lua | Teraz, z Lua | Przed, bez Lua | Teraz, bez Lua | OpenMW 0.52 |
|---|---|---|---|---|---|
| Seyda Neen (43) | 8,3 | **4,4** | 4,6 | **2,7** | 2,2 |
| Balmora (23) | 8,2 | **3,7** | 4,4 | **2,0** | 2,2 |
| Firewatch (66) | 15,8 | **8,6** | 10,4 | **6,1** | 5,9 |
| Narsis (ok. 227) | 29,1 | **12,1** | 18,1 | **8,7** | 7,1 |

* Gra jest 1,7–2,4 razy szybsza niż przed etapem. OpenMW jest nadal szybszy: z Lua 1,5–2,0 raza, bez Lua do 1,2 raza;
  w Balmorze bez Lua port jest minimalnie szybszy.
* Wartości „teraz” to średnia trzech przebiegów z Lua i dwóch bez. Największy rozrzut: Narsis z Lua, 10,9–12,8 ms. OpenMW był mierzony z wbudowanymi skryptami Lua.
* Najgorsze klatki (99. percentyl, z Lua): Seyda Neen 7–8 ms, Balmora 7 ms, Firewatch 13 ms, Narsis 17–21 ms.
* Karta graficzna potrzebuje poniżej 1 ms. Cały czas zużywa procesor.

## 1. Profil

Narzędzia: profiler funkcji GDScript, próbkowanie stosów natywnych, `--perf=1` (części klatki), `--lua-prof=1` i
`--lua-sample=N`, liczniki GPU. Największe koszty na początku etapu (Narsis, z Lua, 29 ms):

| Koszt | Przyczyna | Co zrobiono |
|---|---|---|
| Lua ok. 9 ms | LuaJIT w ogóle nie kompilował: hak limitu instrukcji i hak profilera wyłączały JIT | limit działa przez flagę zatrzymania i strażnika czasu; JIT włączony |
| AI ok. 8 ms | słowniki stanu każdego aktora i setki wywołań GDScript | pętla aktorów w C++ (`MWActorAI`), stan w obiekcie z polami (`MWActorRt`) |
| nawigacja | przegląd wszystkich wielokątów mapy przy każdym pytaniu | `MWNavMap`: drzewo BVH, zmiana regionu przelicza tylko sąsiedztwo |
| ruch i kolizje | `CharacterBody3D` wołany z GDScript | `MWActorBody` |
| skrypty MWScript ok. 5 ms | kod przetłumaczony na GDScript | program i pętla skryptów w C++ (`MWScriptProgram`, `MWScriptRunner`) |
| magia ok. 3 ms | mapa efektów liczona dla każdego aktora | `MWEffectCache`, pętla w C++ |
| animacje | pozy aktorów poza kadrem | poza kadrem płynie tylko czas animacji, jak `SemiActive` w OpenMW |

Po zmianach żadna pojedyncza funkcja nie dominuje. Największa w GDScript (poza wejściem do pętli skryptów) to 0,4 ms na klatkę w Narsis. Dalsze
skrócenie klatki wymagałoby przeniesienia kolejnych części gry (warstwy animacji, światła, dźwięki kroków), każda daje
ułamek milisekundy.

**Własna kompilacja silnika Godot** (wariant release) daje dalsze 5–15 %. Nie dołączam jej: gracz musiałby budować lub
pobierać osobny silnik, a zysk jest mniejszy niż z każdej z powyższych zmian.

## 2. Co z OpenMW 0.52 da się użyć bezpośrednio

| Część OpenMW | Wynik | Powód |
|---|---|---|
| `components/lua` | użyta w całości | nie zależy od świata gry |
| wbudowane skrypty Lua, l10n | użyte w całości | dane |
| `components/interpreter`, `components/compiler` | nie | instrukcje są związane z obiektami `MWWorld::Ptr`; port ma własny program i ten sam wynik na 5766 skryptach |
| `components/detournavigator` | nie | wymaga Bulleta i OSG do budowy kafli; siatki liczy ten sam Recast w Godocie |
| `apps/openmw/mwmechanics`, `mwworld` | nie | każda funkcja sięga do świata OpenMW; logika jest przeniesiona funkcja po funkcji |
| `components/sceneutil`, `components/resource` | nie | OpenSceneGraph |

## 3. Most Lua–Godot

* Stan sterowania i lista aktywnych aktorów są przekazywane raz, gdy się zmienią, a nie przy każdym odczycie.
* Małe obiekty Lua mają własny alokator, a timery bez zadań nie są przeglądane.
* Zużycie pamięci i czas każdego skryptu są dostępne tak samo jak w OpenMW (okno F10).
* Znaleziony wyciek w bibliotece godot-cpp: każde przypisanie zwróconego słownika gubiło poprzedni. Łatka:
  `tools/patch_godot_cpp.py`, opis: `GODOT-CPP-ZGLOSZENIE-DICTIONARY.md`.

## 4 i 6. Mechaniki w C++

Decyzje (wybór pakietu AI, rozmowy, dźwięki, śmierć) zostały w GDScript, a praca wykonywana dla każdego aktora w każdej
klatce jest w C++. Każda mechanika ma jedną implementację: dawny kod GDScript i tłumacz MWScript na GDScript
(`mw_script_compile.gd`) są usunięte. Interpreter MWScript zostaje do konsoli, wyników dialogów i porównań.

**Skutek dla użytkownika: moduł `godot/bin/libmw_native` jest teraz wymagany.** Buduje go `tools/build_mw_lua.sh`. Gdy go
brakuje, launcher blokuje „Graj” i podaje przyczynę.

Porównanie starego i nowego zachowania: `--mws-compile=0`, `--pose-cull=0`, `--lua=0`.

Moduły nie dotykają materiałów, świateł ani compositora, więc renderer Enhanced może powstać obok.

## 5. „Invalid navigation index”

Przyczyna jest w Godocie: gdy cel jest nieosiągalny, wyszukiwanie startuje drugi raz, ale licznik odwiedzonych wielokątów
nie wraca do zera. Drugi przebieg urywa się od razu, więc droga kończy się przy starcie zamiast najbliżej celu.

* Test odtwarzający: `godot/tools/nav_stress.gd` (losowe pytania w dziewięciu miastach).
* Przed: 1528 błędów na 302 100 pytań. Po: 0 błędów na ponad 579 000 pytań.
* Test w regresji: `test_native_nav.gd`. Szkic zgłoszenia do Godota: `GODOT-ZGLOSZENIE-NAWIGACJA.md` (nie wysłany).

## 7. Rozmowy z włączonym Lua

Rozmowa jest teraz porównywana z OpenMW 0.52 klik po kliku (przypadek `dialogue`): 30 kroków, powitania zależne od stanu
zadania, pytania, odmowa z powodu postawy, odmowa handlu, zadanie z odmową, powrotem i ukończeniem, nagroda, awans we frakcji.
Zero różnic, także w położeniu tekstu w oknie. Porównanie wykryło cztery błędy, wszystkie naprawione:

* **brak zdarzenia `DialogueResponse`** – mody Lua nie dowiadywały się o odpowiedziach rozmówców;
* **Lua nie mogło otworzyć okien z rozmówcą** – `I.UI.setMode('Dialogue', {target = npc})`, a także handel, trening, czary,
  podróż, naprawa, pojemnik, książka i inne;
* rozmowa ze zwłokami dawała się rozpocząć ze skryptu;
* w historii rozmowy były zbyt duże odstępy i podkreślone odnośniki, których OpenMW nie ma.

Dane gry, te same rozmowy z Lua (Wayfinder, Custom Skill Caps, Skill Multiplier, Potential Character Progression) i bez:

| Miejsca | Rozmów | Odpowiedzi | Różnice |
|---|---|---|---|
| Balmora, Vivec, Ald-ruhn, Seyda Neen – pierwsza odpowiedź na pytania | 87 | 386 | 0 |
| te same, ostatnia odpowiedź na pytania | 87 | 384 | 0 |
| Tamriel Rebuilt: Firewatch, Narsis | 105 | 807 | 0 |

Początek gry (statek, urząd celny, Caius Cosades, Gildia Wojowników) przechodzi tak samo z Lua i bez: te same wpisy
dziennika w tej samej kolejności. Przebieg kończy się w obu przypadkach śmiercią postaci startowej w piwnicy ze szczurami,
więc dalszych zadań nie obejmuje. Narzędzie: `godot/tools/dialogue_sweep.gd`.

## 8. F10 i F2

* **F10** – okno diagnostyczne jak w OpenMW: dziennik, profiler Lua (pamięć i czas każdego skryptu) i wydajność (części klatki).
* **F2** – panel shaderów `.omwfx`: lista technik, łańcuch, zmiana kolejności, suwaki parametrów, zapamiętywanie.
  Działa, gdy w launcherze włączone jest „Efekty obrazu .omwfx”.
* Oba sprawdzone na RTX 5090, z rysowaniem w głównym i osobnym wątku.
* 19 ustawień OpenMW, których port wcześniej nie miał, działa (`USTAWIENIA-OPENMW.md`).

## Sprawdzenie

* **Regresja:** 254 kroki, wszystkie zaliczone, w tym 41 porównań z OpenMW 0.52.0 na tych samych danych. Przebieg był z jedną przerwą: test mgły
  w osobnym wątku przeszedł sprawdzenia, ale zamknął się błędem, bo nie odłączał efektu przed wyjściem (gra to robi). Po poprawce testu
  wykonano go sześć razy bez błędu i dokończono resztę kroków.
* **MWScript i magia na danych gry** (53 przypadki, OpenMW 0.52): w 45 rozbieżności dotyczą tych samych wartości co przed etapem
  albo znikły. W 8 zmienił się zestaw różnic; to wartości losowe i zależne od chwili odczytu (walka, wędrówka, choroby,
  przywołane stworzenia). Podejrzany przypadek walki `aud_fight_npc2` powtórzony z ośmioma ziarnami na starym i nowym kodzie:
  ten sam rozrzut.
* **Trasy NPC:** do celu dotarło 80 ze 105, tyle samo co w OpenMW (przed etapem 79); osiągalność zgodna w 804 z 832 tras.
* **Rekordy i magia Tamriel Rebuilt z Lua:** bez różnic wobec OpenMW 0.52.
* **Zapisy gry:** trzy zapisy użytkownika (kopie) i zapisy ze starszego kodu wczytują się bez utraty danych. Zapis z modami
  wczytany bez nich i z powrotem zachowuje obiekty modów.
* **RTX 5090:** cztery miasta, F10/F2 i shadery `.omwfx`, w ukrytym oknie. Jeden przebieg testu shaderów źle zestawił ukryty
  ekran i mógł na około minutę pokazać okno testowe na pulpicie; skrypty pomiarowe tego już nie dopuszczają.

Błędy znalezione i naprawione w trakcie: puste zmienne lokalne skryptów w zapisie (wprowadzony i usunięty w tym etapie),
wyciek słowników godot-cpp, cztery błędy rozmów z punktu 7. Cztery testy zależały od szybkości komputera i zostały poprawione
bez łagodzenia wymagań (`test_pose_cull`, `test_water_game`, `test_lua_postfx`, `render_fog`).

## Zostaje

* Klatka z Lua nadal dłuższa niż w OpenMW, najbardziej w małych miastach.
* Dwa szkice zgłoszeń do Godota i godot-cpp czekają na decyzję.
* Interfejs tych samych modułów na Windows nie był budowany ani sprawdzany.
