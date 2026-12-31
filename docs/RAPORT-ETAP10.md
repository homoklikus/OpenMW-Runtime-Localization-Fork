# Etap 10 – kompletność klasycznego interfejsu i zarządzanie trybami GUI

Stan: **w toku** (raport cząstkowy, aktualizowany przy każdej części). Port wierny OpenMW 0.51, bez nowych
funkcji. Commity lokalne, bez push.

## 1. Wykonane części

| Część | Zakres | Testy |
|---|---|---|
| 1. Stos trybów GUI (§2) | `mw_gui_modes.gd`: pushGuiMode / popGuiMode / removeGuiMode / containsMode, exitCurrentGuiMode, ukrywanie okien przykrytego trybu i przywracanie przy zdjęciu (GuiModeState::update), updateVisible (pauza, kursor). Jeden mechanizm dla wszystkich okien – bez wyjątków dla poszczególnych scenariuszy | test_gui_modes (24), test_trade wg stanu stosu, pełny zestaw |
| 2. Stworzenia wodne i latające (dodatek, priorytet) | punkt 3 niżej | test_water_creatures (22), test_water_game (20) |
| 3. Język angielski (dodatek, priorytet) | punkt 4 niżej | test_language (38) |

### Stos trybów GUI – scenariusze z zadania

* ekwipunek → alchemia → zamknięcie → ekwipunek; ekwipunek → kamień dusz → zaklinanie / ładowanie → ekwipunek;
* rozmowa → handel / trening / podróż (anuluj) → rozmowa; ekwipunek → naprawa → ekwipunek;
* okno z pytaniem nad trybem – po wyborze lub anulowaniu tryb bez zmian;
* Esc = exitCurrentGuiMode na każdym poziomie (okno może odmówić zamknięcia), pauza symulacji i przechwycenie
  myszy wynikają ze stosu (pusty stos i brak innych okien → gra);
* tryb już na stosie przenoszony na wierzch, usunięcie trybu ze środka stosu, „Żegnaj” wraca do świata.

## 2. Wykryte i naprawione błędy (wykrycie → przyczyna → naprawa → test)

| Błąd | Przyczyna | Naprawa | Test |
|---|---|---|---|
| Okna otwierane z ekwipunku zamykały tryb menu (powrót do świata zamiast do ekwipunku) | każde okno samo pauzowało/wznawiało grę i zamykało poprzednie | wspólny stos trybów | test_gui_modes |
| „Latający Slaughterfish” | punkt 3 | punkt 3 | test_water_* |
| Ciało martwego aktora z włączoną grawitacją spadałoby przez teren (wykryte przy teście latających) | po śmierci kształt kolizji jest wyłączany, a ruch szedł przez `move_and_slide` | ciało opada do podłoża wyznaczonego promieniem, pod wodą wypływa (mFloatToSurface, 25 j./s) | test_water_game („martwe latające spada na ziemię”) |
| Walka: pływak pod celem „sięgał” go z dna | odległość walki liczona w poziomie | getDistanceToBounds – odległość 3D | test_water_game |
| Po wczytaniu zapisu z menu głównego gracz obraca kamerą, ale się nie rusza (zgłoszenie) | `_enter_nogame` wyłączało `_physics_process` gracza, wczytanie przywracało tylko `process_mode` (w trakcie gry problem nie występował) | `load_game`/`new_game` włączają fizykę gracza; odtworzone i sprawdzone na kopii zapisu użytkownika (0,00 m → ruch) | test_load_controls |
| Kwestie NPC na początku gry ginęły (zgłoszenie) | MenuMode skryptów nie uwzględniało filmu ani stosu trybów GUI – skrypty na statku (Say Jiuba, okno imienia) działały pod filmem wprowadzającym nowej gry | MenuMode = WindowManager::isGuiMode (tryb GUI na stosie, GM_Video, menu główne) | test_load_controls |
| Podpowiedź broni: obrażenia „0 – 0” | odczyt nieistniejących pól `chop_min`/… zamiast `chop: [min, max]` | podpowiedzi OpenMW (cz. 9) | test_tooltips |
| test_crime: sprawdzenie „przeniesienie czeka, póki gra stoi” raz nie przeszło w pełnym zestawie | wyścig w teście: wynik zależał od tego, czy strażnik zdążył zagadać (pauza) przed sprawdzeniem; zachowanie gry zgodne z World::update | test ustawia pauzę jawnie i sprawdza, że przeniesienie czeka | test_crime (3 powtórzenia) |
| Testy (i uruchomienia bez launchera) zapisywały autozapis/szybki zapis do zapisów użytkownika (user://saves); test_progress raz nie przeszedł – długi zapis do pełnego katalogu wydłużył klatkę, a TimeAdvancer (jak w OpenMW 0.51) przeszedł kilka godzin w jednej klatce, mijając godzinę przerwania | brak --saves w testach; autozapis przed odpoczynkiem (nowy, domyślnie włączony jak w OpenMW) | bez --saves przy --project zapisy w <projekt>/saves (launcher zawsze podaje --saves); test przerwania snu z wyłączonym autozapisem (autozapis sprawdza test_settings) | test_progress, test_settings |
| Polskie komunikaty przy zamkniętych drzwiach/pojemniku, podniesieniu przedmiotu i pułapce | własne komunikaty spoza OpenMW | jak OpenMW: FailedAction bez tekstu (tylko dźwięk), ActionTake bez tekstu, pułapka działa czarem | test_interaction |
| Samoczynny obrót kamery po wczytaniu gry (zgłoszenie) | osie urządzeń spoza kontrolerów gry (spoczynek ≠ 0) czytane jako prawa gałka; „Enable Controller = Off” nie odcinał akcji pada | punkt 7.14 | test_look_stability, test_gamepad |

## 3. Stworzenia wodne

**Objaw:** Slaughterfish wysoko w powietrzu, poza wodą (podpowiedź „Rozmawiaj: Slaughterfish”).

**Przyczyna (ogólna, nie dla jednego ID):** `mw_cell_builder` dawał brak grawitacji każdemu stworzeniu z flagą
Swims bez Walks (`no_gravity = not walks and (flies or swims)`). Poza wodą taki aktor nie spadał: wjeżdżał po stoku
brzegu i stopniach (Stepper), a gdy teren opadał – zostawał w powietrzu. Dodatkowo poziom pływania liczono ze stałego
wzrostu 1,8 m, więc mała ryba w wodzie płytszej niż ok. 1,6 m „nie pływała” i trafiała do gałęzi lądowej. W danych
użytkownika 2 ze 131 umieszczeń stworzeń wyłącznie wodnych (5 rekordów) ma początek do 68,6 j. nad lustrem wody –
w OpenMW spadają do wody, u nas wisiały od wczytania komórki.

**OpenMW (porównanie z kodem 0.51):**
* `World::isFlying`: bez grawitacji tylko canFly (Flies) albo Lewitacja; martwy/sparaliżowany nie leci.
  Swims nie zwalnia z grawitacji. `isPureWaterCreature` = Swims i nie Bipedal/Flies/Walks – używane przez AI, nie
  przez fizykę; stworzenie pływające i chodzące (np. krab) nie jest traktowane jak ryba.
* `MovementSolver`: poniżej poziomu pływania albo w locie – prędkość z pochyleniem i obrotem; „If not able to fly,
  don't allow to swim up into the air” – składowa w górę odrzucana; poza wodą grawitacja i bezwładność.
* `World::isUnderwater`: poziom z połówek wymiarów fizycznych aktora.
* AI: `canActorMoveByZAxis` (pływa albo leci) – pochylenie (smoothTurn osi X) w pathTo i walce, shortcutPath,
  ostatni punkt drogi po odległości 3D, AiWander::wanderNearStart (8% co reakcję, destinationIsAtWater dla
  niewodnych, isDestinationHidden, isAreaOccupiedByOtherActor), Creature::getMaxSpeed – fMin/fMaxFlySpeed dla Flies.
* martwy/sparaliżowany pod wodą wypływa (CharacterController mFloatToSurface).

**Naprawa (warstwa fizyki aktora i AI, bez obejść):** wszystkie punkty wyżej przeniesione do `mw_actor.gd`
(gałąź pływania i lotu, `can_fly`, `inert`, `ai_pitch`, wysokość z kapsuły, `_corpse_step`), `mw_magic.apply_movement`
(isFlying co klatkę), `mw_cell_builder` (tylko Flies), `mw_ai.gd` (pochylenie, skrót, wanderNearStart, odległość 3D,
prędkość lotu). Nie użyto stałej wysokości, teleportacji pod wodę, blokady ID ani wyłączenia fizyki.

**Testy regresji (dodatek, pkt 1–9):**

| Przypadek | Test |
|---|---|
| 1. ryba w wodzie (ruch w górę zatrzymany pod powierzchnią, w dół – głębiej) | test_water_creatures |
| 2. ruch i atak (walka z graczem nad rybą: płynie w górę, nie wyżej niż poziom pływania, trafia) | test_water_game |
| 3. brzeg (stok 30° wychodzący z wody – brak wjazdu ponad wodę) | test_water_creatures |
| 4. głęboka i płytka woda (0,5 m – mała ryba pływa) | test_water_creatures |
| 5. poza wodą z danych/skryptu (3–4 m nad ziemią – spada; komórka bez wody) | test_water_creatures, test_water_game |
| 6. ponowne wczytanie komórki z flagami rekordu | test_water_game |
| 7. zapis/odczyt (pozycja, grawitacja, brak unoszenia) | test_water_game |
| 8. czary i efekty ruchu (Lewitacja na stworzeniu wodnym, koniec Lewitacji, śmierć latającego) | test_water_creatures, test_water_game |
| 9. inne stworzenia (Swims+Walks, Flies, Swims+Flies, Walks – flagi → grawitacja) | test_water_creatures |

Test syntetyczny przechodzi na nowym kodzie i nie przechodzi na starym (7 niezaliczonych, m.in. ryba wisi na
y = 4,0 m) – sprawdzone.

**Weryfikacja na prawdziwych danych (kontynuacja etapu):** OpenMW 0.51 w maszynie wirtualnej (Xvfb, scenariusz
Lua `rlf_ai`: pozycje aktorów co 1 s) i port (`tools/ai_compare.gd`) w Seyda Neen przy 14 punktach odradzania
stworzeń wodnych (listy poziomowane); porównywane wyłącznie liczby. Instancja OpenMW na pulpicie użytkownika nie
miała dostępu do ekranu X – sesji użytkownika nie zmieniałem. Wykryte i naprawione dwie dalsze różnice:
1. **Kształt aktora z węzła „Bounding Box”** (BulletNifLoader::findBoundingBox, Actor: mCollisionBox,
   mMeshTranslation): port liczył prostopadłościan z granic całej siatki (ogon, płetwy), więc poziom pływania był
   za wysoko – ryba przy powierzchni (−136 j.) opadała w porcie o 20 j. 36 z 37 modeli stworzeń ma ten węzeł.
   Konwerter zapisuje go w `extras.mw_bounding_box` (MODEL_CONVERTER 0.1.3 – modele konwertowane ponownie),
   aktor używa półwymiarów (niezależne x/wysokość/z) i przesunięcia środka.
2. **World::adjustPosition przy pierwszej aktualizacji aktora** (Actors::update): z = max(z, teren) + 20 j., a
   aktor, który nie leci i nie pływa, stawiany na podłożu (traceDown). Ryba z punktu odradzania nad wodą (+54 j.)
   w OpenMW trafia na dno (−140 j.); w porcie zatrzymywała się na poziomie pływania (−36 j.), po poprawce trafia
   na dno (−142 j.).

| Przypadek | OpenMW | Port przed | Port po |
|---|---|---|---|
| ryby pod wodą (−129…−1293 j.) | bez wynurzania ponad poziom pływania | jw. | jw. (+20 j. z adjustPosition jak OpenMW) |
| ryba przy powierzchni (−136 j.) | zostaje | opada o 20 j. (za duża wysokość) | wysokość z „Bounding Box” |
| odradzanie nad wodą (+54 j.) | dno (−140 j.) | poziom pływania (−36 j.) | dno (−142 j.) |
| ciało (śmierć), ponowne wczytanie, zapis/odczyt, atak | – | – | test_water_game; ciało wypływa / opada |

**Pozycja startowa AiWander (rozstrzygnięte w 7.21k):** start zapamiętywany w pierwszym reactionTimeActions
(własny AiReactionTimer magazynu: opóźnienie deviate(0; 0,1) s) – w ~50% przypadków w klatce adjustPosition, czyli
sprzed postawienia (ryba z odradzania nad wodą płynie potem w górę do poziomu pływania), inaczej już z dna.
OpenMW w ponownym przebiegu (30 s): ryba z +54 j. na dnie (−140 j.), po kilku sekundach −38 j. – płynie w górę.

## 4. Język angielski

* Źródło tekstu: GMST z danych gry (z warstwą tłumaczeń, jeśli włączona) → l10n OpenMW (`OMWEngine`, `Calendar`;
  domyślny język „en”) → zapas angielski w kodzie tylko przy braku klucza. Zapas to krótkie własne sformułowania –
  bez kopiowania tekstów Bethesdy do repozytorium.
* Usunięte z kodu: ok. 170 polskich napisów i zapasów (kreator, statystyki, ekwipunek, handel, usługi, książki,
  ustawienia, zapis/wczytanie, ekran ładowania, komunikaty magii, zamków, pułapek, menu główne, mapa, HUD
  diagnostyczny). Tablice zapasowe atrybutów, umiejętności i specjalizacji po angielsku.
* Podpowiedź celownika: aktor – sama nazwa (ToolTips::getToolTipViaPtr), bez „Rozmawiaj:”; zamek i pułapka –
  `#{sLockLevel}: N`, `#{sTrapped}`; klucz – „nazwa #{sKeyUsed}”.
* Diagnostyka (print, ostrzeżenia, błędy skryptów i konwertera, raporty) zostaje po polsku – nie jest tekstem gry.
  Infrastruktura wielojęzyczna i pliki `pl.yaml` bez zmian.
* Ustawienie języka: l10n z `preferred_locales` (domyślnie en); tłumaczenia danych gry z „Język gry” w launcherze –
  wartość „auto” przejmuje język launchera. U użytkownika launcher ma `language: pl`, `game_language: auto`, więc
  teksty danych gry są tłumaczone na polski; dla angielskiego trzeba w launcherze ustawić „Język gry” = `en`
  (konfiguracji użytkownika nie zmieniałem). Testy i porównania uruchamiane są z językiem angielskim.
* Test `test_language.gd` (nie tylko diakrytyki): słowa z listy polskich słów interfejsu, aktywny język l10n,
  przekazanie ustawienia (pl → [pl, en], en → EN, auto → język launchera, original → bez tłumaczenia),
  pierwszeństwo GMST z danych nad zapasem, zapasy przy braku klucza, skan ponad 1000 literałów skryptów i ekrany:
  ekwipunek/statystyki/magia, rozmowa, handel, trening, podróż, zakup czarów, książka, odpoczynek, ustawienia,
  menu główne, zapis i wczytanie. Na starym kodzie test zgłasza 257 polskich literałów i błędy na każdym ekranie.
* Pozostaje: syntetyczne dane testowe konwertera (nazwy i dialogi postaci testowych) są po polsku – to dane, nie
  interfejs; ich tłumaczenie wymaga zmiany oczekiwań wielu testów.

## 5. Launcher EN

**Przyczyna (kilka współdziałających błędów, nie brakujące pojedyncze napisy):**
1. Słownik `i18n.py` miał 20 kluczy, a `tr()` było wywoływane w 7 miejscach – pozostałe ok. 400 tekstów launchera
   i komunikatów `mwcore` (strony, kreator, okna dialogowe, podpowiedzi, stany konwersji, błędy instalacji,
   archiwów i modów, dziennik działań) było wpisane po polsku na stałe.
2. `page_settings.py` importował `LANG` przez wartość (`from .i18n import LANG`) – zmienna była kopiowana przy
   imporcie, przed `set_lang()` w oknie głównym, więc etykiety ustawień zawsze były polskie.
3. Stałe modułów (`CHOICE_LABELS`, `STAGE_NAMES`, `STEP_NAMES`, podpis logo) tłumaczone przy imporcie – zamrożone
   w języku sprzed wczytania konfiguracji.
4. Kreator pierwszego uruchomienia powstawał przed `set_lang()` (zawsze po polsku), a wybór „English” na jego
   pierwszej stronie nie zmieniał pozostałych, już zbudowanych stron.
5. Zmiana języka w Ustawieniach działała dopiero po ponownym uruchomieniu i zmieniała tylko te kilka kluczy.
6. Dziennik działań zapisywał gotowy polski tekst – wpisy nie zmieniały języka; domyślny profil zapisany jako
   „Domyślny” był wyświetlany po polsku także w EN.
7. Język gry „auto” przejmował język launchera, więc zmiana języka launchera zmieniała język gry.

**Naprawa:**
* `mwcore/i18n.py` + `mwcore/i18n_en.py` – wspólny katalog launchera i `mwcore` (klucz = tekst polski, jak gettext;
  316 wpisów, parametry nazwane). Wszystkie teksty interfejsu przez `tr()`; stałe modułów przez `N_()` i
  tłumaczenie przy użyciu. Narzędzie przepisujące zachowało kod i komentarze (zamiana po zakresach AST).
* Zmiana języka bez restartu: `MainWindow.set_language()` zapisuje `language` w konfiguracji launchera i buduje
  cały interfejs od nowa; procesy gry, edytora i konwersji należą do okna i działają dalej, dziennik konwersji jest
  przenoszony; sygnały konwertera podłączone do metod (nie lambd), więc usunięta strona jest odłączana.
* Kreator: język ustawiany przed zbudowaniem stron, zmiana na stronie języka przebudowuje pozostałe strony.
* Dziennik działań zapisuje szablon źródłowy i argumenty (`Activity.add(kind, text, **args)`), tłumaczenie przy
  wyświetlaniu (`tr_stored`) – także stare wpisy o stałej treści. Domyślny profil: `Profile.display_name`.
* Nazwy języków w selektorze w ich własnym języku („Polski”, „English”); format liczb i dat zależny od języka.
* Niezależność od języka gry: przed zmianą języka launchera profile z „Język gry = auto” dostają jawnie
  dotychczasowy język (gra wygląda tak samo jak przed zmianą); wpis w dzienniku działań. Mechanizm
  `game_language` poza tym bez zmian.
* Nie tłumaczone: surowy log konwertera (diagnostyka `mwconv`, w tym raport JSON) i nazwy modów nadane przez
  autorów.

**Testy PL/EN (`launcher/tests/test_i18n.py`, 7 testów; prawdziwe okna Qt, platforma offscreen):**
kompletność katalogu i zgodność parametrów, brak polskich literałów poza `tr()` i brak literałów w wywołaniach Qt
pokazujących tekst, brak `tr()` przy imporcie; scenariusz: start z `language: pl` → przełączenie na EN bez
restartu (wszystkie strony bez polskich słów, nie tylko diakrytyków) → komunikaty dynamiczne (pasek stanu,
problemy „Graj”, dziennik działań z wpisem zapisanym po polsku, konwersja) → zamknięcie i ponowne uruchomienie
(EN zapamiętany) → powrót na PL → język gry niezmieniony (efektywny język w ustawieniach runtime: pl przed i po);
kreator w EN i zmiana języka w kreatorze; komunikaty `mwcore` w obu językach. Zrzuty ekranów launchera w EN i PL
(`tools/screenshots.py KATALOG pl|en`) obejrzane – jedyny pominięty napis („Instaluj…”) znaleziony na zrzucie
i poprawiony. Testy launchera: 22 zaliczone, 1 pominięty (jak wcześniej); testy konwertera – zaliczone.

**Po ponownym uruchomieniu:** język przywracany z konfiguracji launchera (`launcher.json`), kreator i okno główne
od pierwszej klatki w wybranym języku.

## 6. Przechodzenie między komórkami

**Objaw:** przy wyjściu ze statku przez chwilę widać częściowo załadowany świat i błędy grafiki.

**Sonda klatek** (`godot/tests/probe_transition.gd`): zapis każdej narysowanej klatki od rozpoczęcia przejścia
(także klatek rysowanych przez ekran ładowania w trakcie synchronicznego wczytywania); dla każdej: czy ekran
ładowania zasłaniał obraz, zaciemnienie, wczytane komórki, postawienie gracza, kompilacje potoków shaderów,
różnica od obrazu ustalonego przyciemnionego o zamierzone zaciemnienie. Klatka pokazana graczowi z różnicą
> 0,06 = niekompletna scena. Prawdziwe dane (statek → Seyda Neen, budynek, teleport, granica komórek) na maszynie
użytkownika (Xvfb + lavapipe, obrazy tylko lokalnie, do chmury trafiły wyłącznie liczby).

**Przyczyna (dwie, obie potwierdzone sondą przed poprawką):**
1. Kompilacja potoków shaderów nowych materiałów w pierwszej klatce pokazanej graczowi: wyjście ze statku –
   12 potoków powierzchni i 19 specjalizacji skompilowanych w pierwszej widocznej klatce, różnica 0,079
   (obraz niekompletny, klatka 8 s na rendererze CPU). OpenMW rysuje komórkę od razu kompletną; Godot kompiluje
   potoki podczas rysowania.
2. Pokazywanie świata przed postawieniem gracza na podłożu (World::adjustPosition): kolizje Jolt są dostępne
   dla zapytań dopiero po kroku fizyki, więc pierwsze klatki pokazywały kamerę z punktu docelowego drzwi
   (budynek → świat: różnica 0,084).
Dodatkowe różnice z OpenMW: brak `fadeScreenOut(0.5)`/`fadeScreenIn(0.5)` przy zmianie komórki; ScreenFader w
warstwie nad całym interfejsem (OpenMW: FadeToBlack – nad sceną, pod HUD-em, oknami i ekranem ładowania); stara
scena usuwana dopiero po klatce.

**Przebieg przed:** drzwi → komórki zwalniane (queue_free) → loadingOn (zamrożona klatka) → synchroniczne
wczytanie → loadingOff → pierwsza klatka nowej sceny (kompilacja potoków, gracz jeszcze nie postawiony) →
postawienie po 2 klatkach fizyki.

**Przebieg po (jak Scene::changeToInteriorCell/changeToExteriorCell + gotowość pierwszej klatki):**
fadeScreenOut(0.5), jeśli była wczytana komórka → loadingOn (zamrożona klatka) → stara scena ukryta od razu →
synchroniczne wczytanie (ekran ładowania z paskiem po 50 ms; zaciemnienie postępuje w klatkach ekranu ładowania,
jak ScreenFader::onFrameStart w OpenMW) → gracz stawiany na podłożu → ekran ładowania zostaje do gotowości:
gracz postawiony i jedna klatka z nową kamerą narysowana bez nowych kompilacji potoków (gotowość wizualna;
mechanika, AI, nawigacja i mapa lokalna działają dalej) → loadingOff → fadeScreenIn(0.5). To samo przy
przekraczaniu granicy komórek (doczytanie siatki) i po wczytaniu zapisu (bez zaciemnienia). Odsłanianie działa
także w pauzie (podróż z rozmowy, film). Limit 240 klatek tylko jako zabezpieczenie (ostrzeżenie w logu), bez
stałego opóźnienia. Tło ekranu ładowania: w grze zamrożona klatka, bez gry – losowy obraz Splash/ (bez zmian).

**Wyniki sondy na prawdziwych danych (640×360, lavapipe):**

| Przejście | Przed: niekompletne klatki widoczne | Po |
|---|---|---|
| statek → Seyda Neen (wyjście ze statku) | 1 (0,079; kompilacja 31 potoków) | 0 (kompilacja za ekranem ładowania, potem zaciemnienie 0,5 s) |
| Seyda Neen → budynek | 0 (pierwsza klatka przed postawieniem: 0,029) | 0 |
| budynek → Seyda Neen | 1 (0,084; przed postawieniem) | 0 |
| teleport na ląd w innej komórce | 0 (0,015 przed postawieniem) | 0 |
| przekroczenie granicy komórki | – | 0 |
| statek → Seyda Neen przy obciążonym CPU | – | 0 |
| statek → Seyda Neen w 1280×720 | – | 0 |

Test regresji bez renderera `test_transition.gd` (43 sprawdzenia): warstwa FadeToBlack, zaciemnienie przy
przejściu z komórki, ekran ładowania do gotowości, stara scena ukryta, gracz postawiony przed odsłonięciem,
zagnieżdżenie 0 po odsłonięciu, zaciemnienie znika po 0,5 s – dla: świat → wnętrze (drzwi), wnętrze → to samo
wnętrze (COC/MWScript), wnętrze → świat (drzwi), teleport w świecie, podróż w pauzie, wczytanie zapisu w świecie
i we wnętrzu. Szybka podróż i Interwencje Almsivi/Boska używają tej samej ścieżki `travel()`/`travel_to_cell()`.
Nie zmierzono: 1440p/2160p (lavapipe na 2 rdzeniach nie mieści się w limicie czasu wywołania), obrazu OpenMW
w tym samym przejściu (porównano przebieg z kodem 0.51).

## 7. Pozostałe GUI

### 7.1 Okno ilości (cz. 7)
CountDialog jak OpenMW 0.51 (`mw_count_dialog.gd`): okno modalne MW_DialogNoTransp, wysokość 128, szerokość
max(nazwa + 160, 320), środek ekranu; komunikat, nazwa (z duszą), pole liczby 1…max (strzałki ±1, tekst
nieliczbowy – poprzednia wartość), suwak (pozycja = liczba − 1), OK/Cancel, domyślnie cały stos, Enter/Esc.
Wywołania: pojemnik ↔ ekwipunek (przeciągnięcie, dwuklik, Alt + kliknięcie – transferItem), upuszczenie w świat,
handel (sQuanityMenuMessage02 w oknie kupca, 01 w ekwipunku – zamiast przenoszenia po jednej sztuce). Ctrl – 1 sztuka,
Shift – cały stos bez pytania. Stan (wytrzymałość „#c:N”, dusza „@stworzenie”) zachowany w obu częściach.
Różnica wobec OpenMW usunięta w cz. 23: przeciąganie Godota zastąpione DragAndDrop OpenMW (kliknięcie podnosi,
okno ilości przy podniesieniu – punkt 7.16). Upuszczenie na postać (użycie) – bez okna ilości.
Test: test_count_dialog (46); test_interaction i test_menu_mode – dwuklik/upuszczenie stosu przez okno ilości.

### 7.2 Szybkie klawisze i wybór magii (cz. 8)
`mw_quick_keys.gd`: QuickKeysMenu (GM_QuickKeysMenu, F1 przełącza; 380 × 224 + przyrost instrukcji, 10 pól, OK),
QuickKeysMenuAssign, ItemSelectionDialog (sQuickMenu6, Filter_OnlyUsableItems), MagicSelectionDialog (330 × 370,
SpellView bez kosztu – wspólny `spell_model()` z oknem magii). activateQuickKey: klawisze 1–9 i 0 poza trybem GUI,
po tworzeniu postaci, nie jako wilkołak; w trakcie ataku/powalenia – odroczenie do następnej klatki; sparaliżowany lub
martwy – nic; brak przedmiotu – „sQuickMenu5 nazwa”, zastępstwo findReplacement (najmniejszy dodatni stan); przedmiot –
użycie jak z ekwipunku i dobycie broni z prawej ręki, przedmiot magiczny – założenie i wybór jako magia, czar – wybór,
pole 10 – walka wręcz. Zapis: 9 pól w `state.player.quick_keys` (REC_KEYS). Test: test_quick_keys (41).
Brak: obsługa pada (mControllerFocus), ustawianie klawiszy w ustawieniach (zakładka sterowania – osobny punkt).

### 7.3 Podpowiedzi (cz. 9)
`mw_tooltips.gd` – ToolTips OpenMW dla przedmiotów (ItemModelIndex/ItemPtr) i czarów (Spell, SpellCost w zakupie
czarów): createToolTip (nagłówek z ikoną, tekst, efekty MW_EffectImage, zaklęcie z ładunkiem), getToolTipInfo
wszystkich klas przedmiotów, ToolTips::position, tylko w trybie GUI. Podpięte w siatkach przedmiotów (ekwipunek,
pojemnik, handel, alchemia, zaklinanie, naprawa, ładowanie), szybkich klawiszach, oknie magii i wyborze magii.
Test: test_tooltips (32). Do zrobienia: podpowiedzi układów (`Layout`: umiejętności, atrybuty, klasa, rasa, znak,
efekty magiczne, poziom, zdrowie, frakcja) – dziś tekst Godota; podpowiedź obiektów w świecie z ikoną (HUD).

### 7.4 Podpowiedzi układów (cz. 10)
Układy `openmw_tooltips.layout` (Text, Faction, Race, Specialization, Class, Health, Attribute, Skill z paskiem postępu
albo sSkillMaxReached, SkillNoProgress, Level, BirthSign, MagicEffect) i ToolTipInfo ikon działających efektów
(SpellIcons: źródła z wielkością). Podpięte: okno statystyk (wszystkie wiersze), HUD (paski, ikony efektów), okno
magii (ikony efektów), kreator (premie rasy, atrybuty w przeglądzie, czary), edytor efektu (MagicEffectToolTip),
zaklinanie (teksty pomocy), mapa (znaczniki). Test: test_tooltips (43). Podpowiedź obiektu w świecie z ikoną –
cz. 22 (punkt 7.16). Brak: HandToHandToolTip i Spell/ItemPtr na polach broni i czaru w HUD.

### 7.5 Więzienie i towarzysz (cz. 11)
Więzienie (`mw_jail_screen.gd`): World::goToJail w dwóch krokach (najpierw grzywna, przedmioty i GetPCInJail przy
otwartej rozmowie, przeniesienie po pierwszej klatce bez pauzy), GM_Jail z zaciemnieniem, przeniesieniem do
prisonmarker, oknem sInPrisonTitle z paskiem (100 kroków co 1/60 s), odpoczynkiem, upływem czasu, jailTimeServed
i oknem ReleasedFromPrison ze zmianami umiejętności. Towarzysz: sCompanionShare (zmienna lokalna „companion”),
GM_Companion z oknem 600 × 300, filtrem, paskiem obciążenia, zyskiem (minimumprofit, sProfitValue), ostrzeżeniem
przy ujemnym zysku, bez kradzieży; bez powitania – od razu okno. Testy: test_crime (36), test_companion (17).
Brak: zrzutowe porównanie z OpenMW obu okien (do zrobienia razem z pozostałymi oknami).

### 7.6 Konsola (cz. 12)
`mw_console.gd` jak Console OpenMW 0.51: klawisz „`” (A_Console; nie przy oknie z pytaniem, w wierszu poleceń też
zamyka), otwarta konsola = isConsoleMode, czyli tryb GUI (pauza, kursor, MenuMode = 1), Esc zamyka najpierw konsolę.
Okno wg [Windows] console (0,255; 0,215; 0,49 × 0,3125) i openmw_console.layout: historia (czcionka o stałej
szerokości, biała, 10000 znaków), pasek wyszukiwania (<, >, pole, Aa, .*), wiersz poleceń z fokusem. Polecenie:
echo „> …”, kompilacja `mw_mwscript_compiler.gd` – port parsera konwertera (tabela sygnatur generowana z konwertera,
`tools/gen_gd_mwscript_sig.py`; wektory `tests/data/mwscript_vectors.json` i wszystkie 1231 skryptów Morrowind/
Tribunal/Bloodmoon dają identyczne drzewa) ze zmiennymi lokalnymi wybranego obiektu, wykonanie w jego kontekście;
wynik funkcji #FF00FF, błędy #FF2222. Wybór kliknięciem w świat, tytuł „Console (refid)”, ponowne kliknięcie
odznacza. Historia: strzałki, bez powtórzeń z rzędu, console_history.txt (bufor 4096). Tab: listNames (słowa
kluczowe, funkcje, identyfikatory obiektów), Ctrl+W, Ctrl+U. Polecenia konsoli: coc (findInteriorPosition, potem
komórka zewnętrzna o tej nazwie), coe, tgm (bez obrażeń, upadku, kosztów kondycji i magii gracza), tcl (swobodny
ruch bez kolizji), tai, fillmap, tm, sv, help; ra/fixme i polecenia Lua zgłaszane jako nieobsługiwane.
Na prawdziwych danych (VM): otwarcie, pauza, MenuMode, GetHealth, coc do wnętrza Seyda Neen, wybór NPC
i GetDisposition, sv, coe −2 −9, fillmap, tgm – bez błędów. Test: test_console (74).
Brak: porównanie zrzutem z OpenMW, przełączniki grafiki (tcb, twf, tsky…).

### 7.7 Notatki na mapie (cz. 13)
CustomMarkerCollection i EditNoteDialog jak OpenMW 0.51: dwuklik na mapie lokalnej (onMapDoubleClicked) – nowa
notatka w klikniętym miejscu (komórka zewnętrzna punktu albo wnętrze, położenie w jednostkach MW); okno modalne
openmw_edit_note.layout (336 × 242 na środku, #{sEditNote}, pole wielowierszowe 303 × 150 z fokusem, przyciski
#{sDelete} – tylko przy edycji, OK, Cancel; Esc = Cancel). Dwuklik na znaczniku – edycja (updateMarker), usuwanie
z potwierdzeniem #{sDeleteNote}. Znacznik CustomMarkerButton (icons\map_marker_red.dds 16 × 16, nad mgłą, kolor
0,6 / 1,0 pod kursorem, podpowiedź TextToolTipOneLine) na mapie lokalnej i minimapie HUD (komórki siatki 3 × 3,
wnętrze – komórka). Podpowiedzi znaczników drzwi i miejsc mapy świata pokazują notatki komórki docelowej
(ToolTipInfo::notes: ikona 8 × 8 w kolorze (1; 0,3; 0,3), pierwszy wiersz do 60 znaków + „ ...”). Znaczniki drzwi
z textures\door_icon.dds 8 × 8 w kolorze normal / normal_over (wcześniej czerwony kwadrat 6 px). Zapis w stanie gracza
(odpowiednik REC_MARK). Pole tekstowe TextInputDialog (imię w kreatorze) było już zgodne (cz. kreatora).
Na prawdziwych danych (VM): okno notatki, znacznik z map_marker_red, znacznik drzwi z door_icon, minimapa – bez
błędów. Test: test_map_notes (44).

### 7.8 Okno opcji, przypisania klawiszy, autozapis (cz. 14)
`mw_settings_window.gd` przepisany na SettingsWindow OpenMW 0.51 (dotychczasowe okno z „Zapisz/Anuluj” i własnym
układem nie było zgodne): MW_Window #{OMWEngine:SettingsWindow} w trybie GM_Settings, 0,8 × 0,8 ekranu (min.
640 × 550), zakładki Prefs / Audio / Controls / Video (Video, Detail Level, Water), OK z fokusem, Esc; zmiany od
razu, zapis przy zamknięciu (ingame_settings.json; nowe klucze dodane do schematu launchera, żeby nie ginęły przy
scalaniu). Suwaki MW_HScroll z zakresem i stroną z układu, wartość min + (max − min) × poz. / (Range − 1), nagłówki
z wartością (DifficultyValue, ActorsProcessingRangeValue, FieldOfViewValue, ViewDistanceValueCells – format ICU),
podpisy skrajne; przełączniki On/Off. Nowe działające ustawienia: przezroczystość menu (tło wszystkich okien od razu,
jak setMenuTransparency), opóźnienie podpowiedzi (ToolTips::onFrame – odliczanie bez ruchu myszy), trudność
(combat.difficulty), zasięg przetwarzania aktorów, autozapis przed odpoczynkiem (WaitDialog::startWaiting →
quickSave("Autosave")), „Always Use Best Attack” (getBestAttack), celownik, odwrócenie osi X, czułość kamery
(0,2…5,0 × dotychczasowa czułość), tryb okna (Fullscreen / Windowed Fullscreen / Windowed – lista rozdzielczości
i ramka wg OpenMW), ramka okna, VSync Off/On/Adaptive, lista rozdzielczości (getResolutionText, potwierdzenie
ConfirmResolution), pole widzenia 30…110, odległość widzenia (suwak „Large” 2500…81920 j.; ustawienie portu
w metrach), shader wody (od razu). Sterowanie (BindingsManager): akcje w kolejności getActionKeySorting z opisami
GMST, nazwy przypisań (klawisz, „#{sMouse} N” w numeracji SDL), przypisywanie z komunikatem stałym RebindAction
(Esc anuluje, F3/F4/F10/Win zastrzeżone, klawisz zabierany innej akcji), Reset Controls z pytaniem, zapis
input_bindings.json (odpowiednik input_v3.xml). Komunikat stały: staticMessageBox/removeStaticMessageBox.
Usunięte z okna w grze (nie ma ich w OpenMW, zostają w launcherze): cienie, mgła, limit FPS.
Na prawdziwych danych (VM): okno w trybie GM_Settings, 29 akcji – wszystkie opisy i „sMouse” z GMST gry.
Pominięte (port ich nie obsługuje – bez atrap): przetwarzanie końcowe, gamma, filtrowanie tekstur, anizotropia,
szczegóły wody poza shaderem, Lights, Scripts (Lua), Language (język – launcher); pad i „Enable Controller” doszły
w cz. 16 (punkt 7.10).
Różnice: domyślne klawisze skoku/aktywacji portu (Spacja/E) zostały – OpenMW ma E/Spację. Test: test_settings (71,
poprzednio „Anuluj przywraca” – zachowanie spoza OpenMW).

### 7.9 Nawigacja klawiaturą (cz. 15)
`mw_keyboard_nav.gd` jak KeyboardNavigation OpenMW 0.51 (przed przekazaniem klawisza do GUI, tylko w trybie GUI):
Tab / Shift+Tab – następna / poprzednia kontrolka okna z zawinięciem, bez fokusu – pierwsza kontrolka okna modalnego
(albo wierzchnich okien); pola z AcceptTab (filtry ekwipunku, handlu, magii, towarzysza, wiersz konsoli) zachowują
Tab; strzałki tylko na przyciskach, bez zawinięcia i tylko w kierunku, w którym leży sąsiad; Enter / Enter
numeryczny / Spacja klikają przycisk z fokusem (powtórzenia klawisza pomijane); poza trybem GUI fokus zdejmowany.
Wbudowana nawigacja Godota (Tab, strzałki między przyciskami) wyłączona tam, gdzie OpenMW jej nie ma. Domyślny fokus:
okno z pytaniem – przycisk #{sOk}/#{sYes} (getDefaultKeyFocus), potwierdzenie – OK, opcje – OK; saveFocus/restoreFocus
trybu przy przykryciu i zdjęciu trybu. Test: test_keyboard_nav (25).

### 7.10 Pad (cz. 16)
`mw_gamepad.gd` jak ControllerManager OpenMW 0.51 ([GUI] controller menus = false – menu sterowane jak klawiaturą):
domyślne przypisania loadControllerDefaults (A aktywacja, X broń, Y magia, B tryb menu, Start menu gry, Guide
szybki zapis, LB dziennik, RB odpoczynek, wciśnięcie lewej gałki skradanie, prawy spust atak, lewy skok; lewa gałka
ruch ze strefą martwą 0,1), rozglądanie prawą gałką (MouseManager::update: oś × dt × 1000 × czułość / 256 rad,
odwrócenie osi X/Y). W trybie GUI (gamepadToGuiControl): krzyżak = strzałki, A = Spacja albo kliknięcie (kursor
pada), B = wyjście z okna modalnego / trybu, LB/RB = Shift+Tab/Tab, wciśnięcie lewej gałki – kursor pada, lewa gałka
przesuwa kursor (× dt × 1500 / skala × gamepad cursor speed, wolniej z prawym spustem), prawa – kółko; przyciski pada
w trybie GUI nie trafiają do akcji gry. „Enable Controller” w zakładce Controls (i w launcherze). Zmiana klawisza nie
usuwa przypisań pada (clearAllKeyBindings). Brak: przełącznik Mouse/Keyboard – Controller (zmiana przypisań pada),
„controller menus”, żyroskop. Test: test_gamepad (23).
Ekrany ładowania: zgodne od etapu 9/10 cz. 5 (LoadingScreen: tapeta co 5 s, zamrożona klatka, initialDelay 50 ms
minus postęp, etykieta „ważna”, położenie okienka); różnica – GM_Loading nie jest kładziony na stos trybów (port
czeka w czasie ekranu ładowania na postawienie gracza przez fizykę, której pauza trybu GUI by nie puściła).

### 7.11 Porównania nowych okien z OpenMW 720p/1440p/2160p (cz. 17)
Przypadki `tools/openmw-xvfb/ui_cases/ui_stage10_{720,1440,2160,2160_tabs}.json` na prawdziwych danych (VM:
oficjalny OpenMW 0.51 i port w Xvfb, ta sama komórka i ustawienia, [GUI] menu transparency = 1,0 w obu silnikach,
żeby porównywać zawartość okien bez tła sceny): szybkie klawisze (I.UI.setMode QuickKeysMenu), konsola (klawisz `),
okno opcji (Esc → „Options”) i jego zakładki Audio, Controls, Video (kliknięcia w nagłówku). Porównanie liczbowe
(bez publikowania zrzutów): `ui_geom_compare.py` (prostokąty okien), `ui_block_diff.py` (nowe: bloki 8 × 8 z różnicą
jasności lub gęstości krawędzi w prostokącie okna) oraz położenia linii ramek w wierszach i kolumnach.
`mwscript_compare.py` wpisuje rozdzielczość przypadku do settings.cfg OpenMW (bez niej OpenMW startował w 800 × 600)
i stosuje ustawienia przypadku („settings”); sonda portu (`probe_mwscript.gd`) obsługuje QuickKeysMenu, klawisz `
i – w przypadkach z krokami UI – naciska klawisze na tym samym zegarze rzeczywistym co kroki UI (przy 1440p/2160p
wolniejsze klatki przesuwały naciśnięcia względem zrzutów). Przy 2160p zapis zrzutu trwa ok. 7 s w każdym silniku,
dlatego zakładki opcji są osobnym przypadkiem z rozsuniętymi krokami.

Wyniki po poprawkach: prostokąty wszystkich okien zgodne co do piksela (IoU 1,000, przesunięcie 0 px) we wszystkich
trzech rozdzielczościach; linie ramek i suwaków identyczne (Preferences: 138/166/178…/600, Audio 170/186…, Controls,
Video – lista rozdzielczości 152/345, FOV 436/452; przy 1440p i 2160p tak samo w skali). Bloki różne
(720p): szybkie klawisze 3,7 % (glify napisów), konsola 5,7 %, opcje 5,2 %, Audio 4,1 %, Controls 10,8 %, Video 7,4 %
– pozostałe różnice to braki funkcji opisane niżej, napisy (glify, tytuł okna opcji) i tekst z `--script-run` w
historii konsoli OpenMW (narzędzie porównań, nie gra).

Znalezione i naprawione:

| Błąd | Przyczyna | Naprawa | Test |
|---|---|---|---|
| Menu główne widoczne przez okno opcji (przy przezroczystości 1,0 przyciski menu na stronie opcji) | warstwa opcji 26 pod warstwą menu 40; w OpenMW Settings leży nad MainMenu (openmw_layers.xml) | opcje 41; komunikaty i napisy (Notification) 45 – nad opcjami | test_ui_geometry („warstwy…”) |
| Okno opcji: zakładki od 136 zamiast 144, strona od 127 zamiast 138, suwaki 16 px zamiast 14, odstępy i dół strony inne | układ z kontenerów (VBox/HBox) zamiast pozycji z openmw_settings_window.layout | położenia bezwzględne z układu: klient MW_Window (8, 28), TabControl (8, 8) – nagłówek 24, MW_Box od 30, TabItem z wcięciem 4; przyciski zakładek = napis + 8 co + 4 (MW_Button_RightPadding); suwaki Prefs (4, 4 + 60k) z paskiem 14 px w y + 20, Audio (4, 4 + 50k) pasek 18 px w y + 24, przełączniki od (4, 250) co 30, Controls z elementami przy dolnej krawędzi (Δ = wys. strony − 369), Video: TabControlInner (strony od y = 28 bez ramki), lista (0, 4, 195, 225), prawa kolumna od x = 207, FOV w y = 238, Detail Level – suwak w y = 126 | test_ui_geometry (1280 × 720 i 3840 × 2160) |
| Przycisk OK i Reset Controls szersze niż w OpenMW (OK 56 zamiast 48 px) | stała szerokość z układu; w OpenMW to AutoSizedButton (napis + 24) | szerokość napis + 24, OK przy prawej krawędzi (ExpandDirection Left) | test_ui_geometry |
| Lista rozdzielczości z podwójną ramką | dodatkowa ramka wokół listy, która ma własną (MW_List) | bez dodatkowej ramki | porównanie (linie 152/345) |
| Nagłówki suwaków i etykiety Window Mode/VSync w kolorze „normal” | NormalText ma fontcolour=header | kolor header | porównanie |
| Szybkie klawisze: pola bez ramki | brak MW_Box_Overlay z MW_ItemIconBox | nakładka MW_Box na każdym polu | test_ui_geometry (10 nakładek) |
| Konsola: brak paska tytułu z bokami | tytuł jako zwykła etykieta | pasek MW_Window (UI.add_head) | porównanie |
| Konsola: pole wyszukiwania i wiersz poleceń 28 px z ramką na całą wysokość, przyciski szersze niż 28 px, pasek do prawej krawędzi | brak wymiarów z openmw_console.layout / MW_ConsoleCommand | przyciski 28 × 28 co 4, HBox (1, 0, szer. − 5), pola z MW_Box 26 px (linie 206, 345/369 jak OpenMW) | test_ui_geometry |
| Test pada: obrót prawą gałką „< 0,1 rad na klatkę” nie przechodził przy wolniejszej klatce (0,11–0,13) | test zależny od czasu klatki | test sprawdza wzór (oś × dt × 1000 × czułość / 256) dla dt tej klatki | test_gamepad |

Wykluczony fałszywy trop: ramka wokół historii konsoli – dodana w trakcie pracy, porównanie pokazało, że
MW_TextBoxEdit OpenMW nie ma ramki, więc została usunięta.

Braki funkcji widoczne w porównaniu (nie atrapy – port ich nie ma): zakładki Scripts i Language (nagłówek OpenMW ma
6 zakładek), Lights i Shadows w Video, przełącznik „mouse emulation cursor” (Prefs), przetwarzanie końcowe i gamma
(Video), filtrowanie tekstur i anizotropia (Detail Level), przełącznik Mouse/Keyboard – Controller nad listą
przypisań; na liście przypisań brak akcji, których port nie obsługuje: widok z trzeciej osoby (TogglePOV), zbliżenie
kamery, stały bieg (AlwaysRun), automatyczny ruch, poprzedni/następny czar i broń, zrzut ekranu, HUD przetwarzania
końcowego. Tytuł okna opcji OpenMW zajmuje szerszy pasek (ok. 130 px zamiast 85 px) – przyczyna ustalona i usunięta
w cz. 18 (punkt 7.12: tekst z GMST sOptions).

### 7.12 Teksty silnika z GMST, zakładka Language, przełącznik pada w Controls (cz. 18)
**Teksty silnika z GMST („gmst overrides l10n”).** Przyczyna szerszego tytułu okna opcji: OpenMW 0.51 z danymi
Morrowinda ma udawany język „gmst” (`resources/vfs-mw/l10n/<kontekst>/gmst.yaml`: SettingsWindow = sOptions,
Preferences = sPrefs, OK = sOK, Audio = sAudio, ConsoleWindow = sConsoleTitle, DifficultyValue = „{gmst:sDifficulty}
({value})”, ReleasedFromPrison z formą plural…), a przy domyślnym [General] gmst overrides l10n = true stoi on przed
preferowanymi językami (l10n::Manager::setPreferredLocales). Teksty silnika pochodzą więc z GMST danych gry, nie
z en.yaml. Na danych użytkownika sOptions ma 12 znaków i różni się od „Options” z en.yaml (porównane tylko długość
i równość, bez wypisywania tekstu); pozostałe sprawdzone GMST okna opcji są równe tekstom en.yaml. Port używał
wyłącznie en.yaml. Naprawa: `mw_l10n.gd` ładuje gmst.yaml (wpis prosty = identyfikator GMST, mapa {pattern,
variables} – tokeny {gmst:…} i zamiana %s/%d na {zmienna} jak GmstFormatParser), kolejność „gmst” przed / po językach
wg ustawienia, wyszukiwanie GMST przez dialog (z warstwą tłumaczeń danych), formy ICU plural/select. Dodane konteksty
Interface (files/data/l10n/Interface) i Mechanics. Różnica: przy braku rekordu GMST OpenMW wypisuje „GMST:id”, port
bierze następny język (z prawdziwym Morrowind.esm wszystkie GMST istnieją; dane syntetyczne testów ich nie mają).
Po poprawce tytuł okna opcji zgodny z OpenMW co do kolumn glifów (720p).

**Zakładka Language** (openmw_settings_window.layout): uwaga LanguageNote, Primary / Secondary Language (MW_ComboBox
250 × 24 w (4, 52) i (262, 52), języki z nazw plików l10n poza „gmst”, druga lista z „None”), przełącznik „Strings
From ESM Files Have Priority” (gmst overrides l10n). Zmiana pokazuje okno ChangeRequiresRestart i zapisuje
preferred_locales / gmst_overrides_l10n (nowe klucze w schemacie launchera); teksty zmieniają się po ponownym
uruchomieniu jak w OpenMW (wcześniej preferred_locales było ustawiane przed wczytaniem ustawień z gry). Nazwy języków
po angielsku (TranslationServer) – OpenMW podaje je w języku głównym (ICU getDisplayName). Zakładki Scripts nadal brak,
więc Language jest piątą zakładką (w OpenMW szóstą).

**Mouse/Keyboard – Controller** (HBox (4, 4) nad listą przypisań, onKeyboardSwitchClicked / onControllerSwitchClicked):
lista pada w kolejności getActionControllerSorting (akcje obsługiwane przez port), nazwy sdlControllerButtonToString
/ sdlControllerAxisToString („A Button”, „Right Trigger”…), ruch z osi (A_MoveForwardBackward) – „None” jak w OpenMW;
przypisywanie: przycisk pada albo spust (wychylenie > 0,5), klawiatura i mysz pomijane, Esc przerywa, przycisk/oś
zabierane innej akcji; Reset Controls w trybie pada – resetToDefaultControllerBindings; zapis w input_bindings.json
(„controller”). loadControllerDefaults jak w OpenMW: domyślne tylko dla akcji bez przypisania i gdy przycisk nie jest
zajęty (wcześniej domyślny przycisk dodawany zawsze).

Znalezione i naprawione przy porównaniu (720p, potwierdzone 1440p/2160p):

| Błąd | Przyczyna | Naprawa | Test |
|---|---|---|---|
| Teksty silnika z en.yaml zamiast GMST (tytuł okna opcji szerszy w OpenMW) | brak języka „gmst” (vfs-mw/l10n) | punkt wyżej | test_language (7 sprawdzeń gmst) |
| Listy rozwijane (Window Mode, VSync, języki, zapis, alchemia) w ramce przycisku | OptionButton w skórce MW_Button | MW_ComboBox: MW_Box, tekst od x = 6, strzałka omw_menu_scroll_down 14 × 11, 7 px od prawej | porównanie (linie 194/216) |
| Napisy NormalText/SandText 2–3 px za wysoko | TextAlign „Left Bottom” w skórkach – port wyrównywał do góry | wyrównanie do dołu pola | porównanie (Audio: 0,8 % bloków) |
| Przełączniki On/Off i lista VSync 2 px za wysoko | MyGUI HBox wyśrodkowuje element 24 px w wierszu 28/32 px | wyśrodkowanie (autozapis y = 252, VSync y = 76) | test_ui_geometry, porównanie (394/414) |
| Domyślne przyciski pada dopisywane mimo innego przypisania | register_defaults bez warunku isJoystickButtonBound | jak loadControllerDefaults(false) | test_settings, test_gamepad |
| Gra uruchomiona z launchera kończyła się kodem 6 („corrupted size vs. prev_size in fastbins”) – wykryte w pełnym zestawie (test_launcher, prawdziwy Godot) po dodaniu języka „gmst” | wyszukiwanie GMST zapisane w zmiennej statycznej skryptu jako lambda trzymająca scenę główną; zmienna statyczna żyje dłużej niż scena | wywołanie metody obiektu dialogu (Callable z bind) i czyszczenie przy usuwaniu sceny | test_launcher (test_real_godot_game_and_editor, 2 powtórzenia przed – błąd, po – zaliczony) |

Wyniki (prostokąty okien IoU 1,000 i przesunięcie 0 px we wszystkich przypadkach; bloki różne): 720p – opcje 2,0 %,
Audio 0,8 %, Controls 6,9 % (brakujące akcje), Video 3,6 % (Lights/Shadows, gamma, przetwarzanie końcowe), Language
1,6 %; 1440p – 0,5 / 0,2 / 3,3 / 1,5 / 0,3 %; 2160p – Audio 1,1 %, Controls 2,5 %, Video 1,8 %, Language 1,1 %.
Testy: test_settings (90), test_language (45), test_ui_geometry (129), test_gamepad (23).

### 7.13 Dodatki: Tribunal i Bloodmoon (§12, cz. 19)
Przypadki `ui_tribunal_720` (Mournhold Temple: Reception Area) i `ui_bloodmoon_720` (Raven Rock, Bar) na danych
z Morrowind.esm + Tribunal.esm + Bloodmoon.esm: HUD z minimapą, tryb Interface (statystyki, ekwipunek, magia,
mapa lokalna wnętrza dodatku), dziennik, szybkie klawisze; teleport na pierwszy punkt siatki ścieżek komórki.
Dla porównania ten sam zestaw w Arrille's Tradehouse (`ui_windows_720`, obejmuje też okna kreatora).
Dane do porównań konwertowane teraz z `--openmw-cfg` (fallbacki jak w OpenMW): bez nich world/fallbacks.json był
pusty i kreator nie pokazywał opcji pytań (różnica danych testowych, nie gry).

Wyniki: prostokąty okien jak w Morrowindzie (dziennik, szybkie klawisze, statystyki, ekwipunek IoU 1,000; okno
magii 0,979 – linie ramek identyczne, detektor dokleja tło sceny, jak w etapie 7); bloki różne w dodatkach na
poziomie Arrille's (np. dziennik 2,7 %, szybkie klawisze 3,7 %), więc bez różnic właściwych dla dodatków.
W Bloodmoonie detektor łączy mapę z jaśniejszą sceną 3D za oknem (oświetlenie wnętrza – nie interfejs).

Znalezione i naprawione (wszystkie dotyczyły także Morrowinda):

| Błąd | Przyczyna | Naprawa | Test |
|---|---|---|---|
| Mapa lokalna: brak znaczników drzwi w nieodkrytej części (Mournhold: OpenMW 4, port 0) | port pomijał drzwi pod mgłą; w OpenMW (LocalMapBase::updateDoorMarkers) znaczniki są zawsze, a podpowiedź tylko w odkrytej części (ToolTips: isPositionExplored) | znaczniki zawsze (od 2026-12-31 rysowane pod mgłą, jak `Local_MarkerLayer`), podpowiedź tylko w odkrytej części | test_map |
| Mapa lokalna w oknie mapy w skali o połowę za małej (drzwi ±22 zamiast ±40 px od gracza) | segment 256 px; OpenMW: getWidgetSize = zoom 1 × [Map] local map widget size = 512 (HUD: zoom 0,5 = 256) | segment 512 px w oknie mapy | test_map; porównanie: znaczniki w miejscach OpenMW |
| Minimapa HUD bez znaczników drzwi | brak updateDoorMarkers w HUD (HudWindow to LocalMapBase) | znaczniki door_icon 8 × 8 na minimapie | test_map_notes |
| Minimapa HUD z mgłą | OpenMW: [Map] local map hud fog of war = false | minimapa bez mgły (ustawienie hud_fog_of_war) | test_map |
| Paski przewijania MW_ScrollView przy samej krawędzi (statystyki, przegląd w kreatorze, lista przypisań) 4 px za daleko w prawo | Godot kładzie pasek przy krawędzi, skórka MW_ScrollView ma VScroll w (szer. − 18, 3) | `UI.mw_scroll_view` – margines 4 px z prawej (linie 527/539 i 876/888 jak OpenMW) | test_ui_geometry |
| Wartości umiejętności w statystykach 6–10 px za daleko w lewo; w przeglądzie kreatora szerszy widok przesuwał pasek | dopełnienie 12 px; OpenMW: wartość do W − 24 (addSkills); płótno przeglądu szersze od widoku | dopełnienie wg W − 24, płótno do krawędzi paska | test_ui_geometry (W − 24) |
| test_progress raz nie przeszedł w pełnym zestawie (sen do 10 h zamiast przerwania po 3 h) | test zależny od długości klatki: TimeAdvancer (jak w OpenMW) sprawdza przerwanie raz na klatkę, a jedna wolna klatka przechodziła kilka godzin | test prowadzi okno klatkami o stałym dt = 1/60 s (logika okna bez zmian) | test_progress (4 powtórzenia) |
| ClassChoiceDialog 2 × 2 px za mały | fitToText przycisku: napis + 8 (port + 6), okno: 10 + … + 10 (port + 8) | wymiary jak InfoBoxDialog (ramka 454…823 × 287…431 jak OpenMW) | test_ui_geometry |

Pozostało: HUD 1 px niżej niż w OpenMW – przyczyna ustalona i usunięta w cz. 22 (układ HUD sprzed 0.51,
punkt 7.16); górne 3 px paska
MW_ScrollView (Godot przesunąłby też treść). Mapa lokalna wnętrz w OpenMW na Xvfb jest czarna (poza znacznikami)
także w odkrytej części, więc obrazu mapy nie porównano – tylko położenia znaczników. Mody: nie sprawdzone
w tej części (punkt 7.15).

### 7.14 Samoczynny obrót kamery po wczytaniu gry (zgłoszenie, cz. 20)
**Objaw:** po wczytaniu zapisu kamera obraca się sama i trzeba ręcznie przeciwdziałać.

**Sprawdzone:** przywracanie orientacji z zapisu (`_apply_state`: odchylenie gracza i pochylenie kamery – raz,
poprawnie), mysz (jedyna ścieżka obrotu: `mw_player_controller._unhandled_input`, tylko w trybie przechwyconym,
bez podwójnego przetwarzania – inne skrypty z InputEventMouseMotion tylko przeciągają okna), skrypty (Rotate pomija
gracza, Position/SetAngle ustawiają kąt raz), AI (gracz nie jest na liście aktorów AI), przejścia GUI ↔ gra i wczytanie
z menu, utrata fokusu (Godot zwalnia klawisze; osie pada zostają). Jedyne źródło obrotu ciągłego bez udziału
gracza to prawa gałka w `mw_gamepad.gd` (cz. 16).

**Przyczyna:** port czytał osie urządzenia nr 0 (`Input.get_joy_axis(0, …)`), gdy tylko Godot zgłaszał jakiekolwiek
urządzenie „joypad”, a zdarzenia pada w akcjach miały urządzenie „wszystkie”. Godot zgłasza także urządzenia, które
nie są kontrolerami gry (nierozpoznane pady, czujniki położenia, część klawiatur/myszy z osiami) – ich osie
w spoczynku mają wartości ≠ 0 (np. −1), poza strefą martwą 0,1, więc prawa gałka „była wychylona” bez przerwy.
OpenMW otwiera tylko urządzenia rozpoznane jako kontroler gry (SDL_IsGameController – z mapowaniem), więc takie
urządzenia nie sterują grą. Dodatkowo „Enable Controller = Off” nie wyłączał akcji z pada (Godot ustawia stan akcji
przed wywołaniem `_input`).

**Naprawa (bez wyłączania obrotu i bez opóźnień):** aktywny pad to pierwszy rozpoznany kontroler gry
(`Input.is_joy_known`); zdarzenia pada we wszystkich akcjach gry są wiązane z tym urządzeniem (bez pada albo przy
„Enable Controller = Off” – z nieistniejącym urządzeniem), także po zmianie przypisań i przy podłączeniu/odłączeniu
(`joy_connection_changed`); prawa gałka, kursor pada i przyciski w GUI – tylko z aktywnego urządzenia.

**Diagnostyka:** `mw_look_diag.gd` co klatkę rozdziela zmianę odchylenia i pochylenia na źródła „mouse”, „pad”
(z osiami i urządzeniem), „script”, „state” (wczytanie, podróż) i resztę „other” (logika kamery, fizyka). Z argumentem
`--look-diag` (np. w polu dodatkowych argumentów launchera) gra wypisuje co sekundę `MWGODOT_LOOK …` ze sumami źródeł
i listą urządzeń pada (nazwa, rozpoznane, osie) – pozwala potwierdzić źródło na komputerze użytkownika.

**Test regresji `test_look_stability.gd` (25):** wczytanie w trakcie gry i z menu głównego, zapis we wnętrzu i na
zewnątrz – 90 klatek bez wejścia: orientacja z zapisu i zero klatek z obrotem; bez pada; urządzenie spoza kontrolerów
gry z osiami −1 (bez obrotu i bez ruchu gracza); rozpoznany pad z gałkami w spoczynku i w strefie martwej; „Enable
Controller” wyłączone przy wychylonej gałce; powrót z GUI; diagnostyka przypisuje obrót z pada do „pad”, a obrót bez
źródła do „other”. test_gamepad (26): wybór pada, wiązanie zdarzeń z urządzeniem. Ograniczenie: mysz w trybie
przechwyconym nie jest dostępna w trybie headless (ścieżka myszy sprawdzona kodem i diagnostyką); urządzeń
wejściowych komputera użytkownika nie mam z maszyny wirtualnej – potwierdzenie źródła na jego sprzęcie: `--look-diag`.

### 7.15 Glitche przy wczytywaniu zapisu (P0, cz. 21)

**Zbadane** (main.gd): `load_slot`, `load_game`, `_apply_state`, `travel`/`travel_to_cell`, `_begin_reveal`/
`_update_reveal`, `cleanup`, start z `--load`, ekran ładowania (`mw_loading_screen.gd`), HUD, ScreenFader, pogoda,
porównane z `StateManager::loadGame`, `LoadingScreen::loadingOn/Off`, `Scene::changeToCell`, `WeatherManager`.
Sonda `tests/probe_loadgame.gd` zapisuje każdą narysowaną klatkę (także rysowaną przez ekran ładowania w trakcie
synchronicznego wczytania) i za błąd uznaje klatkę pokazaną graczowi (bez zasłony ekranu ładowania), w której:
obraz różni się od ustalonego (> 0,06), kamera jest gdzie indziej (> 5 cm), liczba komórek jest inna, gracz wisi
nad ustaloną pozycją (> 25 cm), nie ma HUD-u, pogoda (bieżąca/następna) jest inna albo w drzewie są węzły komórek
spoza `loaded` (duplikaty). Aktorzy zamrożeni na czas pomiaru (ruch NPC to nie błąd wczytania).

**Przyczyny (wszystkie potwierdzone sondą przed poprawką):**

| Objaw | Przyczyna | Naprawa |
|---|---|---|
| Start z `--load` zapisu we wnętrzu: geometria i aktorzy podwójnie, migotanie (z-fighting) do końca sesji | `_ready` po `load_game` wywoływało drugi raz `_load` tej samej komórki (stara ścieżka startu `--cell`); `_begin_reveal` w tej ścieżce nie było – świat pokazywany bez ekranu ładowania | start z `--load` przez `load_slot` – ta sama ścieżka co z menu (Engine::go → StateManager::loadGame) |
| Pierwsza klatka po zdjęciu ekranu ładowania bez HUD (każde wczytanie i każde przejście) | HUD ustalał widoczność w `_process` przed `loading_off` w tej samej klatce | `loading_off` odświeża HUD i minimapę od razu (WindowManager::updateVisible przy GM_Loading) |
| Wczytanie w trakcie gry: zamrożona klatka poprzedniej gry na ekranie ładowania, potem nowy świat | OpenMW wywołuje `cleanup()` (State_NoGame) przed ScopedLoad – ekran ładowania z tapetą; port – przed cleanup | `cleanup()` i stan „bez gry” przed `loading_on` |
| Ekran ładowania w trakcie wczytania czasem zmieniał tryb (tapeta → zamrożona klatka) | zagnieżdżone `loading_on` liczyło tryb od nowa, gdy ekranu jeszcze nie narysowano (OpenMW: `if (mNestedLoadingCount++ > 0) return;`) | zagnieżdżone wywołanie nie zmienia trybu (wykryte testem regresji – 2 z 3 przebiegów) |
| Po wczytaniu niebo, mgła, światło zmieniały się przez wiele sekund | pogoda nie była zapisywana: trwało przejście od pogody poprzedniej sesji | stan pogody w zapisie (WeatherManager::write/readRecord: bieżąca, następna, w kolejce, mTransitionFactor, czas do zmiany, region); stary zapis – pogoda regionu od razu |

Bez sztucznych opóźnień i bez wydłużania czarnego ekranu: ekran ładowania znika w tej samej klatce co wcześniej
(`reveal_frames` 1–2 na danych syntetycznych, 2–8 na danych gry). Zachowane: odsłanianie po gotowości pierwszej
klatki (cz. 5) i limit 240 klatek; kamera, Jolt i postawienie gracza – w sondzie bez odchyleń (OpenMW przy
wczytaniu też nie poprawia pozycji – changeToCell(adjustPlayerPos = false)).

**Pomiary (klatki z niekompletnym światem pokazane graczowi, przed → po):**

| Scenariusz | Dane gry, VM, gl_compatibility 1280 × 720 | 3440 × 1440 (dane gry) | Dane syntetyczne, lavapipe Forward+ 1280 × 720 | 3440 × 1440 Forward+ |
|---|---|---|---|---|
| wczytanie w grze – zapis zewnętrzny (Seyda Neen, 6 komórek, wielu NPC) | 1 → 0 | 1 → 0 | 1 → 0 | → 0 |
| wczytanie w grze – wnętrze (Census and Excise Office) | 1 → 0 | 1 → 0 | 1 → 0 | → 0 |
| ten sam zapis ponownie | 1 → 0 | – | 1 → 0 | → 0 |
| inny zapis bez restartu | 1 → 0 | – | 1 → 0 | → 0 |
| z menu głównego w trakcie gry (wnętrze / zewnątrz) | 1+1 → 0 | – | 1+1 → 0 | → 0 |
| z menu głównego bez gry | 1 → 0 | – | 1 → 0 | → 0 |
| po podróży między komórkami | 1 → 0 | – | 1 → 0 | → 0 |
| start z `--load` (wnętrze) | 44 → 0 (duplikat komórki w każdej klatce, bez ekranu ładowania) | zewnątrz: → 0 | 49 → 0 | – |

Kolumna „3440 × 1440 Forward+” – przebieg po poprawce na danych syntetycznych (lavapipe, Vulkan, domyślny
renderer projektu): 8 scenariuszy, 0 złych klatek. **Ograniczenie:** VM nie ma Vulkana (renderer zgodności), a lavapipe kompiluje potoki inaczej niż sterownik
GPU – pełnego potwierdzenia na karcie i monitorze użytkownika stąd nie da się zrobić. Do lokalnego potwierdzenia
(Forward+, 3440 × 1440): `godot --path godot --resolution 3440x1440 -s res://tests/probe_loadgame.gd -- --data=<dane>
--start="Seyda Neen" --interior="Seyda Neen, Census and Excise Office" --out=/tmp/lg --size=3440x1440` (wynik
`RESULT … bad_visible_frames`, zrzuty klatek tylko lokalnie z `--png=1`).

Test regresji `test_load_reveal.gd` (59) w `run_tests.sh`: wczytanie w grze (świat, wnętrze, ten sam zapis, stary
zapis bez pogody), z menu bez gry, start z `--load`: tapeta na ekranie ładowania, odsłanianie, brak duplikatów komórek,
HUD w klatce zdjęcia ekranu, pogoda z zapisu (w trakcie przejścia), stary zapis – bez przejścia.

### 7.16 Audyt GUI wobec OpenMW 0.51 – 3440 × 1440 i zachowanie (cz. 22–23)

Porównania na tych samych danych (Morrowind + Tribunal + Bloodmoon, konwersja z `--openmw-cfg`) w Xvfb: OpenMW
0.51.0 (oficjalne wydanie) i port (renderer zgodności). Metryki: prostokąty okien (ui_geom_compare – IoU), linie
ramek (wiersze/kolumny maski ramek), mapy krawędzi bloków 8 px (ui_block_diff) i mapy gęstości krawędzi obszarów
(ocena wizualna w postaci liczbowej – zrzutów z danymi gry nie przenoszę poza VM; zostają lokalnie w `/tmp/uicmp*`
na VM do obejrzenia). Każdą różnicę bloków sprawdziłem do przyczyny – „IoU 1,000” okna nie kończył sprawdzania.

**Macierz porównań:** 720p, 1440p, 2160p – części 17–19 (opcje, konsola, szybkie klawisze, HUD, tryb menu,
dziennik, kreator, dodatki); 1080p – etapy 8–9 (rozmowa, handel, pojemnik, odpoczynek, usługi, alchemia,
zaklinanie, awans, naprawa, perswazja, komunikaty, menu główne); **3440 × 1440 (21:9) – nowe przypadki `*_3440`:**
`ui_windows_3440` (HUD, Interface: statystyki/ekwipunek/magia/mapa, dziennik, 6 okien kreatora), `ui_stage10_3440`
(szybkie klawisze, konsola, opcje: 5 zakładek), `ui_windows_e8_3440` (HUD z podpowiedzią obiektu, odpoczynek,
rozmowa, handel, pojemnik, menu główne), `ui_services_e8_3440` (trening, zakup zaklęć, podróż),
`ui_messagebox_e9_3440` (komunikaty), `ui_levelup_e9_3440`, `ui_alchemy_e9_3440`, `ui_enchanting_e9_3440`
(zaklinanie, tworzenie czarów), `ui_repair_e9_3440` (naprawa młotkiem, naprawa u kupca); `ui_mainmenu_e8_3440` –
w repozytorium, menu główne porównane w `ui_windows_e8_3440`.

**Wyniki 3440 × 1440 (bloki różne – po poprawkach):**

| Zrzut | Okna (IoU) | Bloki | Pozostałe obszary różnic |
|---|---|---|---|
| HUD | – | 0,4 % (było 0,6) | scena 3D (jasność oświetlenia, mapa lokalna wnętrza w OpenMW czarna pod Xvfb) |
| Interface (4 okna) | 1,000 × 4 | 2,1 % (2,8) | podgląd postaci 3D w ekwipunku (oświetlenie modelu) |
| dziennik | 0,997 | 1,3 % | tekst strony (rasteryzacja czcionki księgi), księga teraz od x 936 jak OpenMW |
| kreator (imię, rasa) | 1,000 | 0,3 / 0,7 % | podgląd głowy 3D |
| kreator (klasa, wybór, znak, przegląd) | okno porównywane liniami ramek: zgodne | – | OpenMW przy przełączaniu trybów sondą zostawia okno rasy pod spodem (w zwykłej grze znika po OK) |
| szybkie klawisze, konsola | 1,000 | 0,4 % | scena |
| opcje (5 zakładek) | 1,000 | 0,5–1,1 % (1,3–2,7) | zakładka Scripts w OpenMW (brak w porcie), Controls – brakujące akcje, Video – brakujące ustawienia |
| odpoczynek | 0,974 → ramki zgodne | 0,4 % (0,5) | rasteryzacja glifów 1 px |
| rozmowa | 1,000 | 0,6 % | zawijanie i rasteryzacja tekstu |
| handel | 1,000 × 2 | 2,5 % (2,7) | **lista towarów kupca w innej kolejności/składzie** (do zbadania), podgląd postaci |
| pojemnik | 1,000 × 2 | 1,2 % | podgląd postaci |
| trening / zakup zaklęć / podróż | 1,000 | 0,4–0,5 % | przycisk teraz tekst + 24 (był ≥ 60) |
| komunikaty | – | 0,5 % | scena |
| awans | 1,000 × 2 | 0,5 % | scena |
| alchemia | 1,000 | 0,3 % | scena |
| zaklinanie / tworzenie czarów | 1,000 / 1,000 | 0,3 / 0,3 % | scena |
| naprawa / naprawa u kupca | 1,000 / 1,000 | 0,4 / 0,3 % | wiersz nazwy narzędzia i pole przycisku w naprawie (27 i 15 bloków – do sprawdzenia) |

**Wykryte i naprawione (cz. 22–23):**

| Różnica | Przyczyna | Naprawa | Test |
|---|---|---|---|
| Słabe pionowe linie co ~546 px w tle szerokich okien (opcje, ekwipunek, handel; najwyraźniej w 21:9) | ramki MW_Window jako StyleBoxTexture w trybie TILE_FIT: kafel skalowany, filtr liniowy próbkował ramkę; MyGUI TileRect kafelkuje bez skalowania | tryb TILE (jak TileRect) – też wierniejszy wzór krawędzi | porównanie: kolumny z liniami 12 → 2 (krawędzie), opcje 1,5 % → 0,6 % |
| HUD 1 px niżej i w lewo (zgłoszone wcześniej jako „HUD 1 px niżej przy 720p”) | port wg układu sprzed 0.51 (12, 147) | openmw_hud.layout 0.51: paski (13, 146/161/176), broń 82, czar 122, skradanie 162, minimapa y 123, efekty y 168 | test_ui_geometry (155, w tym 3440 × 1440); linie ramek identyczne |
| Celownik większy | 32 × 32 zamiast 27 × 27 (HUD_Crosshair) | 27 × 27 w ((szer. − 27) / 2, (wys. − 27) / 2) | test_ui_geometry |
| Dziennik i księgi 1 px w prawo (21:9) | środek liczony w pikselach; OpenMW – WindowBase::center w jednostkach ScalingLayer i przeskalowanie ProxyRenderTarget | `UI.book_origin` | test_ui_geometry (4 rozdzielczości) |
| Podpowiedź obiektu w świecie: jeden wiersz pod celownikiem; w OpenMW pełna podpowiedź nad obiektem (u góry ekranu, gdy obiekt wychodzi poza ekran) | brak odpowiednika ToolTips::update poza trybem GUI | getToolTipViaPtr dla obiektu pod celownikiem (przedmiot z ikoną, wagą, wartością; drzwi „to” + cel; zamek, pułapka; aktor – nazwa, w walce bez podpowiedzi) w położeniu getScreenCoords | test_tooltips (50); zrzut: ramka co do piksela |
| Podpowiedzi o 5 px za wysokie | nagłówek 18 px, tekst z minimalnego rozmiaru etykiety; MyGUI: getTextSize = wiersze × 16 | wiersze × 16 px | test_tooltips |
| Okno odpoczynku: teksty przy lewej krawędzi | VBox::align środkuje dzieci bez HStretch | wyśrodkowane | zrzut |
| Przyciski w wierszach HBox (handel, pojemnik, okno ilości, notatka, odpoczynek) 1–3 px za wysoko i 1 px niższe | przycisk 23 px u góry wiersza; AutoSizedButton = tekst + (24, 8), HBox środkuje w pionie | `UI.auto_button_row`: 24 px, wyśrodkowane | test_trade, test_count_dialog, test_map_notes; zrzut: linie przycisków handlu i pojemnika |
| Przycisk usług (trening, zaklęcia, podróż, naprawa) za szeroki | szerokość ≥ 60 | tekst + 24 (AutoSizedButton, ExpandDirection Left) | zrzut: krawędzie przycisków jak OpenMW |
| **Przenoszenie przedmiotów jak w Godocie** (przytrzymaj i przeciągnij, dwuklik – użyj) | przeciąganie Godota | DragAndDrop OpenMW – punkt niżej | test_count_dialog (59) |

**Zachowanie (C):**
* przenoszenie przedmiotów – teraz jak `draganddrop.cpp`/`InventoryWindow::onItemSelected`: kliknięcie podnosi
  (okno ilości przy stosie, Ctrl – 1, Shift – cały stos, Alt – przełożenie), z pojemnika przedmiot trafia do
  ekwipunku od razu (startDrag), założony jest zdejmowany, ikona 42 × 42 z liczbą przy kursorze, podniesiona liczba
  znika z siatki, kliknięcie odkłada (ekwipunek, pojemnik, postać – użyj/załóż, poza oknami – na ziemię),
  zamknięcie okna zostawia przedmiot w ekwipunku. Handel, alchemia i wybór przedmiotu działają kliknięciami jak w
  OpenMW (tam też bez przenoszenia);
* klawiatura, Tab/Enter/Esc/strzałki, pad, fokus, stos trybów, pauza, położenie okien – cz. 1, 9, 14–16, 20
  (testy); rozdzielczość 21:9: okna trybu menu z ułamków [Windows] (test_ui_geometry dla 3440 × 1440);
* **nie sprawdzone w tej części:** przełączanie pełny ekran ↔ okno i zmiana rozdzielczości w trakcie gry na
  21:9 z porównaniem do OpenMW, podpowiedzi przy krawędziach ekranu w 21:9, przewijanie list rozwijanych, ekran
  ładowania OpenMW w 21:9 (port: tapeta 4:3 z czarnymi pasami jak BackgroundImage bez [GUI] stretch menu
  background – zgodnie z kodem, bez zrzutu OpenMW).

**Brakujące funkcje (stan rzeczywisty, nie „zgodne”):** akcje sterowania TogglePOV, zoom kamery, AlwaysRun,
AutoMove, Cycle* (broń/czar), Screenshot; ustawienia: zakładka Scripts (Lua), Lights, Shadows, gamma,
przetwarzanie końcowe, filtrowanie tekstur, mouse emulation cursor, [GUI] stretch menu background; konsola bez Lua
i bez przełączników grafiki (tcb, twf, tsky…); pasek zdrowia wroga w HUD; kursor gry (tx_cursor); skórka
„Owned” podpowiedzi i kolor celownika dla cudzych rzeczy ([Game] show owned – w OpenMW domyślnie wyłączone).

### 7.17 Ekran ładowania na sprzęcie użytkownika i lista towarów kupca (cz. 24–25)

**Ekran ładowania – „nie ma ekranu ładowania, tylko glicze” (zgłoszenie po cz. 23).** Pomiar na komputerze
użytkownika (RTX 5090, Vulkan Forward+, 3440 × 1440 pełny ekran, prawdziwe dane Morrowind + Tribunal + Bloodmoon,
kopia zapisu `test.mwsave`), gra uruchamiana przez moduł MCP Godota z `--load-diag` i `--diag-menu-load` (ta sama
ścieżka co wybór zapisu w oknie wczytywania: `close_main_menu` → `load_slot`). Diagnostyka zapisuje co klatkę
tylko liczby: czas klatki, kompilacje potoków, obiekty/wywołania rysowania, komórki, zasłonę, HUD oraz – z odczytu
obrazu – sygnaturę 8 × 4 średnich jasności i jasność pasów lewy/środek/prawy (bez zrzutów, obraz gry nie opuszcza
komputera).

| Klatki wczytania z menu (12 zasłoniętych) | Przed | Po |
|---|---|---|
| klatka 0 (tuż po `loading_on`) | menu główne | tapeta + okienko |
| klatki 1–9 (komórki 1…9 budowane w trakcie `load_game`) | **budowany świat** – sygnatura zmienia się z każdą komórką | tapeta + okienko (sygnatura stała) |
| klatki 10–11 (odsłanianie, `nested` = 1) | tapeta | tapeta |
| klatka 12 (zdjęcie ekranu) | świat + HUD | świat + HUD |

**Przyczyna:** wczytanie jest synchroniczne, a klatki ekranu ładowania rysuje `RenderingServer.force_draw`
(jak OpenMW `LoadingScreen::draw`). Kontrolki Godota rysują się jednak dopiero przy opróżnieniu kolejki komunikatów
na końcu klatki (`CanvasItem::queue_redraw` → `call_deferred`) – nowo zbudowany ekran ładowania, zmieniona tapeta,
etykieta i pasek nie miały w tych klatkach żadnych poleceń rysowania. Ekran był niewidoczny, a pod nim gracz widział
menu i świat budowany komórka po komórce. Potwierdzone także minimalnym projektem (lavapipe): nowa `ColorRect` po
`force_draw` – brak, prostokąt dodany przez `RenderingServer.canvas_item_add_rect` – od razu.
Wcześniejsze sondy (cz. 21) tego nie wykryły, bo w nich ekran ładowania był już zbudowany i narysowany w zwykłej
klatce wcześniej w sesji, a z launchera (menu główne od startu) jest budowany przy pierwszym wczytaniu.

**Naprawa** (`mw_loading_screen.gd`): obraz ekranu ładowania składany wprost w RenderingServer (`_render()`:
czarne tło, tapeta 4:3 albo zamrożona klatka, okienko MW_Box z etykietą i paskiem – z tych samych stylów i układu
co dotąd). Drzewo kontrolek zostaje dla układu i testów, ale jest przezroczyste. Dotyczy wszystkich ścieżek:
wczytanie z menu, w grze, `--load`, przejścia między komórkami (zamrożona klatka).
Test regresyjny `test_loading_render.gd` (wymaga wyświetlacza, w `run_tests.sh` w części ze zrzutami): w każdej
zasłoniętej klatce odczyt obrazu – róg ekranu czarny (tło ekranu ładowania), okienko narysowane. Przed poprawką
5 z 6 zasłoniętych klatek pokazywało świat, po poprawce 0.

**Wynik po poprawce na RTX 5090:** 12/12 zasłoniętych klatek – tapeta z okienkiem; świat i HUD od klatki
odsłonięcia. Średni czas klatki po odsłonięciu ok. 35 ms (do sprawdzenia osobno – wydajność nie jest częścią tego
punktu). **Ograniczenie:** proces uruchomiony przez MCP nie miał dostępu do X11 (brak autoryzacji) i działał na
Wayland (bez protokołu FIFO), a launcher uruchamia grę przez X11/XWayland – przyczyna jest niezależna od systemu
okien (kolejka komunikatów Godota), ale potwierdzenie z launchera należy do użytkownika.

**Lista towarów kupca (P1.1).** Porównanie z `TradeWindow::setPtr`, `ContainerItemModel`, `TradeItemModel::update`,
`World::getItemsOwnedBy/getContainersOwnedBy`, `SortFilterItemModel::Compare`:

| Różnica | Przyczyna (warstwa) | Naprawa |
|---|---|---|
| brak przedmiotów leżących w sklepie (półki, lady) | model danych: port brał tylko kupca i jego pojemniki; OpenMW dodaje `getItemsOwnedBy` – referencje aktywnych komórek o właścicielu = kupiec | `world_items()`, łączenie w stosy z towarem pojemników; kupno z referencji – `setCount` (liczba w zapisie gry, `refs[sid].count`) albo `deleteObject` |
| towar z pojemników o pojemności 0 i wyłączonych | mechanika: brak warunków `GetContainersOwnedByVisitor` | pojemność > 0, tylko dostępne |
| lista nie urywała się na świetle bez flagi Carry | mechanika: OpenMW `return` (nie `continue`) w `TradeItemModel::update` | to samo (w OpenMW dotyczy to tylko przedmiotów ze świata – pojemniki pomijają takie światła wcześniej) |
| inna kolejność siatek kupca i gracza | prezentacja: siatki handlu bez sortowania, sprzedawane rzeczy na końcu | `SortFilterItemModel::Compare`: Type_Barter, Type_Equipped, Type_Normal, rodzaj, nazwa, ładunek zaklęcia (%; stały 101), stan, czas użycia, wartość, waga, id – wspólne z ekwipunkiem i pojemnikiem (dodane brakujące poziomy) |
| ekwipunek gracza w handlu tylko z rzeczami „do sprzedania” | prezentacja: OpenMW pokazuje cały ekwipunek, kliknięcie rzeczy, której kupiec nie przyjmuje – dźwięk i `sBarterDialog4` | to samo |

Test `test_trade_sources.gd` (26) w `run_tests.sh`; `test_trade.gd` bez zmian zaliczony.

**Okno naprawy (P1.2, wiersz narzędzia):** wg `openmw_repair.layout` i `Gui::Box` – odstęp 4 px w wierszu i między
etykietami sUses/sQuality (było 0), etykiety w skórce SandText, ikona narzędzia i ToolBox wyśrodkowane w pionie
wiersza (HBox::align). Porównanie zrzutem z OpenMW (`ui_repair_e9_3440`, VM, renderer zgodności, 3440 × 1440,
cz. 28): ramka okna IoU 1,000; wiersze tekstu sUses/sQuality w OpenMW zaczynają się w y = 861 i 881 – przed poprawką
w porcie 863 i 879, po poprawce 861 i 881 (dół wierszy 872/896 wobec 871/894 – rasteryzacja czcionki); przycisk
Cancel 866–887 wobec 866–888; bloki 8 × 8 z różnicą w oknie: 136 → 133 z 2016 (pozostałe – tekst).

**Ekran ładowania – pozostałe ścieżki na RTX 5090 (cz. 29):** start z `--load` i wczytanie w trakcie gry
(`--diag-ingame-load`). Przy starcie z `--load` wczytanie trwa jeszcze w oknie 1152 × 648, a w trakcie okno przechodzi
w pełny ekran 3440 × 1440 – obraz ekranu ładowania (polecenia RenderingServer bez kotwic) zostawał w starym
rozmiarze i w dwóch klatkach odsłaniania poza nim widać było świat. Naprawa: przy zmianie rozmiaru widoku w trakcie
ładowania układ i obraz składane na nowo. Po poprawce: start z `--load` – 12/12 zasłoniętych klatek to tapeta
(także po zmianie rozmiaru), wczytanie w grze – 11/11. `test_loading_render` sprawdza też zmianę rozmiaru okna
pod ekranem ładowania (przed poprawką – świat w nowym obszarze). Przejście do wnętrza w trakcie gry
(`--diag-travel`, jak coc do „Seyda Neen, Census and Excise Office”): 3 zasłonięte klatki z zamrożonym obrazem
poprzedniej sceny, potem czerń zaciemnienia (fade 0,99) i rozjaśnianie w nowym wnętrzu – bez klatek z niekompletną
sceną.
Uwaga z pomiaru startu z `--load`: wczytanie odbywało się w oknie domyślnym 1152 × 648, a pełny ekran włączał się
w trakcie (na Wayland zmiana trybu okna jest asynchroniczna – nawet `apply_display` na początku `_ready` nie zdąży).
OpenMW tworzy okno od razu w trybie z ustawień (Engine::createWindow). Naprawa (cz. 30): launcher przekazuje Godotowi
`--fullscreen` albo `--resolution SZERxWYS` z ustawień profilu, więc okno powstaje od razu we właściwym trybie;
dodatkowo gra ustawia tryb okna zaraz po wczytaniu ustawień. Test `test_game_command_window_args` (pytest).

**Lista kupca – porównanie zrzutem** (`ui_windows_e8_3440`, handel u Arrille, VM, cz. 28): siatka okna kupca
podzielona na pola 42 × 42 (600 pól) – pola z różnicą średniej jasności > 12: przed poprawkami cz. 25 **43**,
po **15** (średnia różnica 3,48 → 2,48). Pozostałe różnice są pojedyncze w pierwszych kolumnach siatki (nie ma
przesunięcia całej listy – kolejność i skład zgodne co do pozycji); przyczyna pojedynczych pól (liczby sztuk,
tła przedmiotów magicznych) – zbadana w cz. 31 (niżej). Odstępstwa
modelu stosów usunięte w cz. 32 (niżej). Przedmioty przywołane (Flag_Bound – identyfikatory z GMST sMagicBound*, MechanicsManager::isBoundItem)
od cz. 31 są pomijane w towarze kupca jak w TradeItemModel::update (test_trade_sources, 28 sprawdzeń).

**Lista kupca – przyczyna pozostałych różnic (cz. 31, analiza danych na VM, tylko identyfikatory i liczby):**
pojemniki Arrille, które są źródłami towaru (właściciel = kupiec, pojemność > 0), zawierają listy poziomowane:
`random_ingredient` ×10, `random_armor_steel` ×3, `l_n_armor_shields` ×2, `random_de_weapon` ×7,
`random_de_shoes_common` ×2 i `random_expensive_de_fclothes_02` ×1 (w dwóch workach). OpenMW rozstrzyga je losowo:
`ContainerCustomData` → `fillNonRandom(…, seed)` z `World::getPrng()` (ziarno losowe przy każdym starcie,
o ile nie podano `--random-seed`), potem `resolve()` przy otwarciu; port – deterministycznie, ziarnem z referencji
(`_rng_for(sid)`). Wylosowane przedmioty (zbroje, broń, ubrania – w kolejności SortFilterItemModel na początku
listy, czyli w pierwszych kolumnach siatki – i składniki) różnią się więc między przebiegami samego OpenMW,
a różna liczba odrębnych identyfikatorów przesuwa sąsiednie pola. Dopasowanie pól 42 × 42 (każde pole OpenMW do
najbliższego pola portu) pokazuje w pierwszych kolumnach przesunięcia o 1–3 pozycje (obok niejednoznacznych dopasowań powtarzających się ikon).
Przedmioty stałe sprawdzone wprost: przedmioty w świecie należące do Arrille (48 referencji) – bez skryptów, bez
zaklęć, uszkodzona broń (srebrny krótki miecz 270/570, srebrny kij 240/270) jako osobne pojedyncze sztuki, strzały
bez wytrzymałości (WeaponType bez HasHealth – łączą się w stos, jak w porcie), klucz `key_arrile` odrzucony
(Miscellaneous::canSell – flaga Key), założone ubrania kupca pominięte (TradeItemModel: isEquipped). Potwierdzenie
pomiarem: dwa przebiegi samego OpenMW 0.51 (VM, Xvfb, 3440 × 1440, ten sam przypadek handlu u Arrille) różnią się
w siatce kupca w **7** polach 42 × 42 (kolumny 4–6 z ok. 6 zajętych przez towar), port względem
OpenMW – w 15. Wniosek:
pozostałe pola różnic to losowość list poziomowanych, nie błąd modelu towaru; zgodności co do pola nie da się
uzyskać bez wspólnego ziarna losowania (porównanie z `--random-seed` wymagałoby odtworzenia generatora OpenMW
w porcie – poza zakresem etapu 10).

**Stosy przedmiotów jak ItemStack OpenMW (cz. 32):** inwentarz portu był liczony po identyfikatorze (stan
i dusza już wcześniej w identyfikatorze stosu: „id#c:N”, „id@stworzenie”). Teraz:
* przedmioty ze skryptem nigdy nie łączą się w stos (ContainerStore::stacks) – wpis inwentarza trzyma `parts`
  (liczby sztuk kolejnych stosów: wpis NPCO rekordu, podniesiona referencja, przełożona część); zabieranie od
  ostatniego stosu; `parts` w zapisie gry (wpis bez `parts` – jeden stos, zgodność ze starymi zapisami);
* założony egzemplarz gracza to osobny stos (InventoryStore::stacks, InventoryItemModel – Type_Equipped, sortowany
  przed zwykłymi), dwa jednakowe założone pierścienie – dwa stosy; amunicja i broń miotana – cały stos założony
  (getEquipmentSlots().second); podniesienie stosu niezałożonego nie zdejmuje założonego egzemplarza
  (ensureSelectedItemUnequipped dotyczy tylko wybranego stosu), okno ilości – liczba sztuk klikniętego stosu;
* towar kupca: stosy przedmiotów ze skryptem osobno (ContainerItemModel::update), założony egzemplarz kupca
  niewidoczny, amunicja założona – cały stos niewidoczny; przedmioty w świecie z uszkodzeniem (INTV) jako osobny stos
  „id#c:N” – także po kupnie i po podniesieniu ze świata (wcześniej trafiały do ekwipunku jako pełne), z duszą jak
  dotąd; koszyk zabiera sztuki od ostatnich niezałożonych stosów;
* test_item_stacks (18 sprawdzeń); test_trade_sources, test_trade, test_menu_mode, test_interaction,
  test_count_dialog, test_alchemy, test_repair, test_quick_keys, test_keyboard_nav, test_crime, test_language bez zmian.
Cz. 33 domyka oba wyjątki: zwłoki i towarzysz – założone przedmioty NPC (dobór wyposażenia aktora, jak przy wyglądzie
i u kupca) osobnym stosem Type_Equipped z tłem „założony”, przed zwykłymi (InventoryItemModel aktora); sprzedaż ze
stosu założonego – koszyk zapamiętuje sztuki z założonego stosu, po transakcji egzemplarz zdjęty (InventoryStore::remove),
sprzedaż sztuk niezałożonych nie zdejmuje założonego (test_item_stacks: 22 sprawdzenia).

**HUD, kursory, świat w trybie GUI (cz. 33):**
* pasek zdrowia wroga (HUD::setEnemy / updateEnemyHealthBar / onFrame, openmw_hud.layout 0.51: EnemyHealth
  MW_EnergyBar_Yellow 13 131 65 12, kolor 1 0,729 0): pokazywany przy ataku gracza w zwarciu (Npc::hit – przed rzutem,
  także przy chybieniu), trafieniu pociskiem gracza (projectileHit) i efekcie czaru gracza zmieniającym zdrowie celu
  (applyMagicEffect – affectedHealth: obrażenia żywiołów, Uszkodzenie/Wyssanie/Pochłonięcie/Przywrócenie zdrowia,
  Trucizna, Słońce); wartość int(zdrowie/maks × 100), czas fNPCHealthBarTime, wygaszanie fNPCHealthBarFade,
  WeaponSpellName 20 px wyżej przy widocznym pasku, HUD::clear przy nowej grze i wczytaniu (test_enemy_health, 10);
* kursory z tekstur gry jak WindowManager::createCursors (openmw_pointer.xml): arrow (tx_cursor, punkt 7 0),
  hresize/vresize/dresize/dresize2 (tx_cursormove obrócony o 0/90/−45/45°, SDL_RenderCopyEx z kątem −Rotation),
  drop_ground (cursor_drop_ground, 0 24) – obraz skalowany do 32 × 32; tekstury z istniejącej konwersji (prefiksy
  textures/tx_cursor, textures/cursor_drop_ground);
* zmiana rozmiaru okien wszystkimi krawędziami i rogami jak widżety „Action” skórki MW_Window (16 stref: krawędzie
  4 px od 14 px od rogów, rogi z trzech części, Scale – lewa/górna krawędź przesuwa okno; kursory jak w skórce;
  wcześniej tylko uchwyt 12 px w prawym dolnym rogu);
* upuszczanie przedmiotu w świat jak WorldItemModel: canPlaceObject (promień kamery przez kursor, 200 j. głębokości,
  bez gracza i aktorów, powierzchnia nachylona < 30°) → w punkcie kursora, inaczej dropObjectOnGround – pod nogi
  gracza (wcześniej zawsze 0,8 m przed graczem); kursor drop_ground nad światem, gdy nie da się postawić przedmiotu
  (HUD::onWorldMouseOver);
* kliknięcie przedmiotu w świecie przy otwartym ekwipunku lub pojemniku (HUD::onWorldClicked → pickUpObject):
  getFocusObject w trybie GUI (kursor, iMaxInfoDist + Telekineza), przedmiot do ekwipunku i od razu przy kursorze
  (Alt – tylko do ekwipunku), kradzież jak przy podniesieniu, skrypt z OnActivate – aktywacja przez skrypt,
  sparaliżowany/powalony/martwy gracz – bez podniesienia;
* podpowiedź obiektu pod kursorem w trybie GUI (ToolTips::update – kursor nad światem bez przedmiotu przy kursorze,
  tryb ekwipunku, pojemnika albo konsoli): od razu (bez tooltip delay), przy kursorze; w konsoli także obiekt bez
  podpowiedzi – nazwa albo identyfikator (test_cursor_drop, 19).

**Kradzież kieszonkowa i aktywacja aktorów (cz. 33)** – wcześniej brak (aktywacja żywego NPC zawsze otwierała rozmowę):
* Npc::activate: walka z graczem (isInCombat(gracz) albo pościg) – bez rozmowy i kradzieży, komunikat sActorInCombat;
  NPC powalony – ActionOpen (przeszukanie), gracz się skrada – ActionOpen (kradzież); gracz-wilkołak – sWerewolfRefusal
  także przy stworzeniach (dźwięk WolfCreature); Creature::activate: powalone stworzenie – bez rozmowy;
* ContainerWindow z PickpocketItemModel: przy otwarciu każdy stos ukryty, gdy rzut 0–99 > Skradanie (nie dla
  powalonego), bez stosów założonych (Type_Equipped) i przywołanych; bez wkładania (onDropItem – przedmiot zostaje przy
  kursorze), przycisk Take All – onTakeItem kolejno do pierwszego wykrycia;
* Pickpocket::pick (valueTerm = 10 × fPickPocketMod × wartość stosu) i finish przy zamknięciu okna: getDetected –
  t = 2x − y z (add + 0,2 Zręczność + 0,1 Szczęście + Skradanie) × fatigueTerm, iPickMinChance/iPickMaxChance;
  wykrycie – commitCrime(OT_Pickpocket, ofiara świadoma), okno zamknięte, przedmiot zostaje; powodzenie – postęp
  Skradania (Sneak_PickPocket) i itemTaken bez alarmu (rejestr skradzionych z właścicielem NPC); powalony NPC –
  itemTaken z alarmem (kradzież, gdy ktoś widzi) (test_pickpocket, 13).

**Głosy NPC i zasięg dźwięków (cz. 34, zgłoszenie użytkownika: „NPC nie mają głosów, nie pozdrawiają”):**
diagnostyka na RTX 5090 użytkownika (`--voice-diag`, prawdziwe dane, zapis z Seyda Neen – tylko identyfikatory i liczby)
pokazała, że powitania i okrzyki są wybierane i odtwarzane jak w OpenMW (Fargoth: hello – Hlo_WM133, strażnik:
attack), ale odtwarzacz głosu miał zasięg 5–40 j. (unit_size 0,07 m, max_distance 0,6 m): port brał
fAudioDefaultMin/MaxDistance bez mnożników i bez osobnych GMST głosu – z 1,5 m głos był wycięty. Teraz jak OpenMW:
głos – fAudioVoiceDefaultMin/MaxDistance × fAudioMin/MaxDistanceMult (SoundManager::say), pozostałe dźwięki 3D –
MinRange/MaxRange rekordu albo fAudioDefaultMin/MaxDistance, zawsze × mnożniki (SoundBufferPool::insertSound; wcześniej
dźwięki bez zasięgu w rekordzie też miały 5–40 j.), głośność rekordu 10^((v/255 × 3348 − 3348)/2000) zamiast v/255
(test_audio_ranges, 6). Pasek zdrowia wroga w tej samej diagnostyce: widoczny po ataku gracza (także chybionym),
fNPCHealthBarTime z danych = 3 s, wygaszanie w ostatniej sekundzie – pasek pojawia się tylko po ataku gracza, nie
gdy atakuje wróg (jak HUD::setEnemy w OpenMW).

**Sterowanie po wczytaniu z menu głównego (cz. 35, zgłoszenie: „po wczytaniu nie mogę ruszać postacią, dopiero po
2 × Esc”):** diagnostyka na RTX 5090 (`--load-diag --diag-menu-load`, `--voice-diag --diag-move` – klawisz ruchu
przez Input.parse_input_event): po wczytaniu z menu bez gry świat bez pauzy i bez trybów GUI, ale kursor zostawał
widoczny (Input.mouse_mode 0) – close_main_menu przechwytuje kursor tylko w stanie „running”, a wczytanie z menu
zamyka menu jeszcze w stanie „nogame”. Esc otwierał i zamykał menu pauzy, które dopiero wtedy przechwytywało kursor.
Teraz po wczytaniu jak WindowManager::updateVisible w StateManager::loadGame: bez trybów GUI – bez pauzy, kursor
ukryty i przechwycony, bez fokusu klawiatury z zamkniętego okna zapisów (test_load_ui: wczytanie przez interfejs
w grze z potwierdzeniem i z menu głównego, 9 sprawdzeń; wcześniej sprawdzenie kursora nie przechodziło).

**Napisy kwestii (cz. 36):** port pokazywał własną etykietę „imię: tekst” z obrysem w 78 % wysokości ekranu,
domyślnie włączoną. OpenMW: [GUI] subtitles = false (settings-default.cfg); włączone – DialogueManager::say i Say ze
skryptu wywołują WindowManager::messageBox z samym tekstem kwestii. Teraz tak samo: domyślnie wyłączone (okno opcji,
launcher), włączone – zwykły komunikat (MessageBoxManager) bez imienia (test_settings). Profil, który ma już zapisane
„subtitles = true”, zachowuje wybór użytkownika.

**Kamera trzeciej osoby (cz. 37, wybór użytkownika):** przeniesione MWRender::Camera (camera.cpp) i skrypty
omw/camera 0.51 (camera.lua, third_person.lua) w `mw_camera.gd`:
* tryby pierwsza / trzecia osoba, podgląd (Preview), vanity; tryb główny; TogglePOV (Tab, prawa gałka pada):
  krótkie wciśnięcie ≤ 0,25 s przełącza widok, przytrzymanie – podgląd z obrotem kamery myszą/gałką
  (World::vanityRotateCamera), z trzeciej osoby podgląd od razu; po podglądzie kamera wraca za gracza
  (obrót odroczony, deferredPreviewRotation = false: min(Δ, (Δ + 1)·3·dt));
* Zoom3rdPerson: ZoomIn/ZoomOut (kółko myszy) ±10 j., spusty pada przy wciśniętym TogglePOV 100 j./s; odległość
  bazowa 192 j., zakres 30–800, przybliżenie przy 30 → pierwsza osoba, oddalenie w pierwszej → trzecia z 30 j.
  (z poprawką o przeszkodę jak camera.lua zoom);
* punkt śledzenia: początek gracza + 124 j. × skala; kolizja sferami 10 j. (ogniskowa, +10 j. nad głową) i 5 j.
  (kamera) z pominięciem aktorów; vanity po fVanityDelay bezczynności (+0,5 s isIdle), 3°/s, wejście kończy;
  blokady DisablePlayerViewSwitch / DisableVanityMode, paraliż blokuje przełączanie;
* zmiana z/na pierwszą osobę czeka (mQueuedMode) na upperBodyReady – animacja śmierci, powalenie;
* celownik tylko w pierwszej osobie i nie w trybie GUI (Camera::update: showCrosshair(!isGuiMode() && …));
* aktywacja (World::getFocusObject): promień z kamery widoku, dłuższy o odległość kamery, bez gracza;
* słuchacz dźwięku poza pierwszą osobą – gracz na 1,85 × połowy wysokości (World::updateSoundListener);
* pod wodą (mgła, efekt) – wg pozycji kamery widoku;
* zapis: widok (REC_CAM_ FIRS) i odległość (camera.lua onSave); wczytanie: toggleVanityMode(false), togglePOV
  przy innym widoku; nowa gra – Camera::reset (pierwsza osoba, 192 j.);
* skrypty: PCGet3rdPerson, PCForce1stPerson, PCForce3rdPerson, ToggleVanityMode/TVM (komunikat w konsoli);
* akcje TogglePOV, ZoomIn, ZoomOut na listach przypisań (kolejność getActionKeySorting/getActionControllerSorting,
  domyślnie Tab, kółko w górę/w dół, prawa gałka).
Postać gracza (`mw_player_body.gd`): model z rekordu „player” z wyglądem i ekwipunkiem (ten sam co podgląd
w ekwipunku), przebudowa po zmianie wyglądu/ekwipunku, w pierwszej osobie siatki ukryte (światło trzymanej
pochodni zostaje); animacje ruchu idle/idlesneak/idleswim, walk/run/sneak/swimwalk/swimrun × forward/back/left/
right z tempem wg prędkości, jump w powietrzu. Śmierć jak CharacterController::playRandomDeath: World::useDeathCamera
(trzecia osoba), losowa grupa deathN (chooseRandomGroup), swimdeath w wodzie, deathknockdown/deathknockout przy
powaleniu; askLoadRecent po końcu animacji (wcześniej stałe 3 s – zostaje tylko, gdy szkielet nie ma grupy śmierci).
Na RTX 5090 użytkownika (proces przez MCP, Wayland, zapis użytkownika z kopii, --camera-diag --diag-death):
trzecia osoba po TogglePOV, odległość 192 → 242 j. po pięciu ząbkach, podgląd i powrót, chód walkforward,
w szkielecie 7 grup śmierci – śmierć zagrała death3 (2,2 s) w trzeciej osobie; wygląd obrazu – do oceny przez
użytkownika. Poprawka po zgłoszeniu (bieg „jakby się resetował”): grupy ruchu i bezczynności były zapętlane w całości
(start → stop, z odcinkiem wejściowym) – co cykl skok pozy; teraz jak Animation::play z nieskończoną pętlą: w pętli
tylko „loop start” → „loop stop” (np. runforward 0,93 s zamiast 1,33 s), także u NPC; prędkość grupy i klawisze
kroków z odcinka pętli (test_anim_loop). Animacja skoku tylko od skoku do lądowania albo przy spadku dłuższym niż
0,25 s (is_on_floor Godota migocze na stokach). Zmierzone na RTX: podczas biegu bez przebudów modelu i bez zmian grupy.
**Odbicia wody (cz. 38, zgłoszenie: woda „pojawia się i znika” zależnie od kąta, także w pierwszej osobie):**
przezroczystość wody z shaderem bez załamania to w OpenMW i w porcie ten sam wzór (water.frag: clamp(fresnel · 6 +
odblask)) – z góry woda prawie przezroczysta, pod płaskim kątem kryjąca. Różnica: port odbijał tylko kolor nieba
i mgły („reflection detail = 0”), więc kryjąca kałuża była jasnoniebieska zamiast ciemna od odbitego otoczenia.
Teraz kamera odbicia jak klasa Reflection z water.cpp (`mw_water_reflection.gd`): pozycja i kierunek odbite względem
poziomu wody bieżącej komórki, tekstura RTT [Water] rtt size (512/1024/2048) z proporcjami ekranu, bez cieni
punktowych, maska wg [Water] reflection detail (calcNodeMask: niebo, teren, świat, obiekty, aktorzy, roślinność;
we wnętrzach ≥ 2; domyślnie 2), ToggleWorld także w odbiciu; shader wody próbkuje teksturę jak water.frag
(screenCoords.y = 1 − y, przesunięcie od fal). Odcięcie pod wodą (ClipCullNode): teren odrzuca fragmenty poniżej
poziomu wody w przebiegu odbicia (warstwa 20 kamery, globalny parametr mw_water_clip_y); siatki aktorów, roślinności,
terenu i wody na osobnych warstwach. Okno opcji, Video → Water: listy Texture Quality i Reflection Shader Detail
jak openmw_settings_window.layout (Rain Ripple Detail pominięte – port nie ma kręgów deszczu). Testy
test_water_reflection (22), test_settings (+4). Zostaje: siatki statyczne z GLB nie są odcinane pod wodą (Godot nie ma
płaszczyzn obcinania ani ukośnej płaszczyzny bliskiej) – zanurzone części obiektów mogą pojawić się w odbiciu;
cienie kierunkowe liczone także dla kamery odbicia (OpenMW je wyłącza).

**Migotanie kałuż (zgłoszenie po cz. 38: woda „pojawia się i znika”, także z załamaniem i w pierwszej osobie):**
przyczyną był test głębokości, nie przezroczystość. Na płaskich bagnach teren leży dokładnie na wysokości wody
(wierzchołki o wysokości 0, całe kwadraty siatki w płaszczyźnie wody) i przy każdym ruchu kamery zaokrąglenia
rozstrzygały test raz na korzyść wody, raz terenu. Zmierzone na RTX 5090 w miejscu z zapisu użytkownika
(`--water-flicker`: woda jednolita, bez fresnela, kamera przesuwana o 1 cm, pomiar w stanie ustalonym): bez
przesunięcia 2555 i 4117 pikseli zmieniało stan przy 4300–5100 pikselach wody; bez ruchu kamery 0 (to nie zmiana
w czasie); niezależne od roślinności i płaszczyzny bliskiej (0,05 → 1 m – więc nie precyzja bufora głębokości).
OpenMW rysuje wodę z AutoDepth (GEQUAL przy odwróconym Z) – przy równej głębokości wygrywa woda; w porcie ten sam
skutek daje względne przesunięcie głębokości wody ku kamerze (z_ndc · (1 + 5·10⁻⁵), w świecie ok. 0,5 mm na 10 m),
w shaderze wody i prostej wodzie. Po zmianie w tych samych widokach zmienia stan 122 i 148 pikseli – tyle, co
zwykłe przesunięcie krawędzi przy ruchu kamery (widok kontrolny bez terenu w płaszczyźnie wody: 202). Test
test_water_coplanar (renderowanie, teren w płaszczyźnie wody: woda przykrywa teren i nie migocze).

**Cofnięte: „odcięcie płytkiego dna” w załamaniu.** Na podstawie water.cpp (ClipCullNode, clipFudge) przyjąłem, że
kamera załamania OpenMW pomija geometrię do ~3 j. pod wodą; ponowna analiza: płaszczyzna odcięcia leży w drzewie
obok sceny, przesunięta o +clipFudge w górę – OpenMW zachowuje w teksturze załamania geometrię do ~3 j. NAD wodą
(„przeciw przeciekaniu na brzegu”), więc płytkie dno jest w niej, a brzeg łagodzą „chwiejne brzegi”. Zmiana dawała
kałuże z ostrymi krawędziami („od linijki”, zgłoszenie użytkownika) i została wycofana; shader załamania znów liczy
głębokość z dna jak water.frag.

**Pierwsza osoba z rękami i bronią (roadmapa 1.6, zgłoszenie: „nie widać wyciągniętej broni w pierwszej osobie”):**
jak NpcAnimation z VM_FirstPerson – osobny model pierwszej osoby: szkielet getActorSkeleton(1st)
(xbase_anim.1st, base_anim_female.1st, base_animkna.1st), animacje xbase_anim.1st (+ xbase_animkna.1st), części
„<id>.1st” (addPartGroup z rozszerzeniem .1st; bez niej część 3. osoby tylko dla dłoni, nadgarstka, przedramienia
i ramienia), części rasy „…1st” (getBodyParts(firstPerson)), bez głowy i włosów, broń w dłoni i lewa ręka.
Model ukryty w trzeciej osobie; w pierwszej grają na nim animacje ruchu i broni (kontroler broni przełącza się na
jego warstwy – rebind). Szyja obracana o nachylenie kamery × (0,75 + 0,25 × celowanie) (RotateController szyi –
modyfikator szkieletu po animacji), węzeł „Camera” szkieletu 1st w punkcie oka (kamera OpenMW śledzi ten węzeł).
Na RTX 5090 (zapis użytkownika, sztylet): w pierwszej osobie model 1st aktywny, broń widoczna od „equip attach”
do „unequip detach”, idle1h, trafienie na kluczu; dłonie w układzie kamery przy nachyleniu −0,6 / 0 / +0,6 rad:
y −0,16 / −0,22 / −0,27 m (bez obrotu szyi przesunięcie byłoby ok. 4 × większe), bez broni dłonie poniżej kadru
(y −0,66 m) – jak w OpenMW. Zostaje: osobne pole widzenia pierwszej osoby ([Camera] first person field of view)
i czyszczenie głębi przed rękami (RenderBin_FirstPerson „DepthClear” – ręce mogą wchodzić w ściany), test
automatyczny (dane testowe bez modeli 1st).

**Opady (roadmapa 1.8):** jak SkyManager (sky.cpp) – deszcz przy pogodach z Weather_<pogoda>_Using_Precip=1:
cząsteczki tx_raindrop_01 (rozmiar 5–15 j., pionowe, ściśnięte poziomo 0,1, życie 1 s) emitowane w prostopadłościanie
Rain_Diameter × Rain_Diameter × średnia (Rain_Height_Min, Rain_Height_Max) wokół kamery, tempo Max_Raindrops /
Rain_Entrance_Speed × 20 na sekundę (RainCounter, dt ≤ 0,2 s), prędkość z Weather_Precip_Gravity nachylona wiatrem
(RainShooter: a = −atan(wiatr / 50)), zawijanie przy ruchu kamery (WrapAroundOperator), alfa = alfa opadów × 0,6,
zamrożenie pod wodą. Przejście pogody: do progu Rain_Threshold pogody docelowej opady obecnej gasną, potem narastają
opady docelowej (calculateTransitionResult). Burze popiołu/zarazy, śnieg i zamieć – modele ashcloud/blightcloud/
snow/blizzard przy kamerze, obrócone w kierunku burzy. We wnętrzach brak opadów. Test test_precip (14 sprawdzeń:
parametry z ini, tempo, zakres, prędkość z wiatrem, zawijanie, alfa, zamrożenie, efekty, wnętrze).
Błyskawice jak Weather::calculateThunder: od udziału pogody ≥ Thunder_Threshold szansa uderzenia
Thunder_Frequency × 10 / 60 × dt × (udział − próg) / (1 − próg), błysk 1 − 0,25 × odległość (0–3, sumuje się),
spadek Flash_Decrement / s, grzmot Thunder_Sound_ID_<odległość>, w pauzie błysk stały; w przejściu suma obu pogód,
błysk dodany do koloru mgły, otoczenia i słońca (calculateWeatherResult). Test test_thunder (14 sprawdzeń, burza:
3,8 uderzenia/min przy oczekiwanych 4). Na RTX 5090 (MCP capture, Seyda Neen, Rain, 12:00, official-ref vs
openmwgodot): w porcie 1299 kropli (tempo 1285,7/s × 1 s – jak RainCounter), alfa 1,0; udział cienkich pionowych
smug w górnej części kadru względem pochmurnego nieba rośnie o 0,0011 (OpenMW: o 0,0008), średnia jasność 36,4
vs 36,6. Poprawka trybu zrzutu: pogoda podana nazwą OpenMW (Thunderstorm, Ashstorm) dawała w porcie czyste niebo
(nieznana nazwa → indeks 0) – teraz mapowana na nazwę portu. Thunderstorm na RTX: 2651 kropli (tempo 2600/s), udział smug w górnej
części kadru 0,0057 (OpenMW 0,0056); zrzut portu trafił w błysk (0,7 – kadr ok. 2× jaśniejszy), więc porównania
burzy na zrzutach są losowe jak w OpenMW. Bez zatrzymywania grzmotów przy zmianie komórki (stopSounds) – grzmot to krótki dźwięk.

**Efekty wizualne czarów (roadmapa 1.7):** jak OpenMW 0.51. Konwerter: modele efektów (STAT Casting/Hit/Area Visual
i WEAP Bolt Visual z MGEF, VFX_Default*, VFX_Hands, VFX_Multiple<n>) trafiają do objects.json, choć nie stoją
w komórkach (WORLD_EXPORT_VERSION 21), tekstury cząsteczek PTEX do konwersji, a w modelach węzły z pierwszym
NiTexturingProperty korzenia dostają extras.mw_override_fx (nifloader – „overrideFx”); modele z meshes/e/ mają własną
wersję konwertera (nif2gltf-0.1.4), więc zmiana nie wymusza konwersji wszystkich modeli; tę samą wersję dostają
modele efektów spoza meshes/e/ (pociski VFX_*Bolt to WEAP w meshes/w/, np. magic_target_dst – korzeń i cząsteczki
dzielą NiTexturingProperty), zapisane w export_state (vfx_models, WORLD_EXPORT_VERSION 22). Po konwersji danych
użytkownika: 55 modeli z meshes/e/, magic_cast_dst i magic_hit_dst bez overrideFx (własne tekstury węzłów – jak
w nifloader), hand01 (VFX_Hands) z overrideFx na cząsteczkach; cząsteczki dostają znacznik także, gdy emiter leży
poza węzłem overrideFx. Gra (`mw_vfx.gd`,
`mw_spell_vfx.gd`): Animation::addEffect / EffectManager::addEffect – kontrolery modelu efektu (animacje kontrolerów
NIF i emitery cząsteczek) w czasie efektu (EffectAnimationTime, ControllerFunction: częstotliwość, faza, cykl),
długość = największy „stop” kontrolerów, pętla od początku z resztą, efekt jednorazowy znika od razu; emisja
cząsteczek w zakresie emit_start–emit_stop; tekstura PTEX na węzłach overrideFx (CLAMP); materiały bez cieniowania
(białe otoczenie węzła efektów); stworzenia – skala i przesunięcie wg rozmiaru (autoTransform).
playSpellCastingEffects na początku animacji rzucania (gracz i NPC, także przy braku magii; moc już użyta –
komunikat bez animacji, jak startSpellCast): Casting Visual każdego efektu bez powtórzeń modelu i dźwięk rzucenia
(Cast Sound albo „<szkoła> cast” – zamiast dawnego dźwięku przy udanym rzucie), przy udanym rzucaniu VFX_Hands na
„Bip01 L/R Hand” z teksturą ostatniego efektu. playEffects przy pierwszym nałożeniu efektu czaru: dźwięk trafienia
(Hit Sound albo „<szkoła> hit”) i Hit Visual, w pętli dla ContinuousVfx (bez dublowania), usuwany po wygaśnięciu,
gdy żaden czar nie ma już tego efektu, i po śmierci. explodeSpell: Area Visual w świecie w skali obszar × 2
i dźwięk obszaru (Area Sound albo „<szkoła> area”). Pociski: model Bolt Visual (kilka efektów na cel –
VFX_Multiple<liczba efektów czaru> z modelami na Dummy01…), oś lotu modelu w kierunku lotu, obrót 2π rad/s
(RotateCallback), światło w średnim kolorze efektów (promień 66 j.), tekstura cząsteczek pierwszego efektu tylko
przy jednym pocisku, dźwięki lotu w pętli (Bolt Sound albo „<szkoła> bolt”); bez modelu – dawna kula. Pocisk: czas efektu rośnie bez zawijania (ProjectileManager::update). Na RTX 5090 (--spell-diag=fireball, Seyda
Neen, dane użytkownika po konwersji): na początku rzucania efekt rzucania ognia (3 emitery) i VFX_Hands na obu
dłoniach (po 2 emitery), długość 1 s, znikają po czasie; na kluczu „target release” pocisk z modelem, światłem
i dźwiękiem lotu, ok. 17 m/s, po ok. 7 m trafienie w teren i model obszaru (4 kontrolery, 1 s); bez błędów skryptów.
Test
test_spell_vfx (38 sprawdzeń; modele z kontrolerami budowane w teście – dane testowe nie mają efektów), pytest
test_magic_vfx. Różnice: magia odejmowana dopiero przy rzucie (OpenMW – startSpellCast na początku animacji);
tłumienie światła pocisku przybliżone (OmniLight3D); zostają poświata zaklętych przedmiotów (enchantedGlow),
addSpellCastGlow dla obiektów, VFX_Summon_start/end, odbicie (VFX_ReflectTarget) i sprawdzenie na RTX po
ponownej konwersji danych.

**Blok tarczą (roadmapa 1.4):** jak blockMeleeAttack: blokuje każdy aktor z ekwipunkiem (dotąd tylko gracz) – NPC
i stworzenia z flagą „Weapon & Shield”; bez bloku przy powaleniu i paraliżu; isReadyToBlock = bieżący typ broni
bez flagi dwuręcznej (updateCarriedLeftVisible – także bez dobytej broni; dotąd gracz musiał mieć broń w ręku i nie
zamachiwać się); kąt do atakującego (signedAngleRadians względem kierunku patrzenia, oś Z) w zakresie
fCombatBlockLeftAngle…fCombatBlockRightAngle (dotąd bez sprawdzania – blok także od tyłu); premia fBlockStillBonus,
gdy aktor nie idzie do przodu (NPC – z prędkości); dźwięk Light/Medium/Heavy Armor Hit wg umiejętności tarczy;
postęp umiejętności tylko gracza; setBlock → refreshHitRecoilAnims: grupa „shield” od „block start” do
„block stop”, priorytet Hit, lewe ramię Block, dół WeaponLowerBody (w danych użytkownika: klip shield 336,27–337,6 s
z kluczami Block Start/Hit/Stop). Odrzut po trafieniu (Npc/Creature::onHit): obrażenia od atakującego bez powalenia →
setHitRecovery (dotąd brak) → losowa grupa hit1…hit5 (chooseRandomGroup; w wodzie swimhit), priorytet Hit, całe
ciało, kolejne trafienia w trakcie nie zaczynają jej od nowa, po końcu flaga znika; w odrzucie bez bloku;
stworzenia w trakcie ataku bez odrzutu. Test test_block (21 sprawdzeń). Zostaje: w odrzucie nie można zacząć
ataku (updateWeaponState: mHitState None/Block).

**Strzały NPC i ataki stworzeń (roadmapa 1.4):** NPC z łukiem/kuszą/bronią rzucaną strzela z animacją jak
AiCombat + updateWeaponState: atak tylko z bronią w gotowości, siła docelowa los 0..1 (startAttackIfReady),
naciąganie do niej (updateAttack), strzał na kluczu „shoot release” (dotąd strzał od razu, bez animacji) z prędkością
min + (max − min) × siła naciągu (releaseArrow; dotąd zawsze maksymalna) i tą siłą w obrażeniach. Stworzenia
bez grup broni: losowa grupa attack1…N (w wodzie swimattackN – chooseRandomAttackAnimation), od „start” do „stop”,
priorytet Weapon, całe ciało, bez zamachu; trafienie na kluczu „hit”, a gdy go nie ma – na „start”; attack1/2/3 →
chop/slash/thrust, siła min(1, 0,1 + los) (prepareHit), dźwięk Weapon Swish, chybienie poza zasięgiem (getHitContact);
kolejny atak dopiero po końcu animacji (readyToStartAttack) i odstępie fCombatDelayCreature (dotąd cios od razu
i odstęp z długości attack1). Klucze tekstowe grup w animacjach stworzeń (dotąd brak – wypieczone sceny)
uzupełniane z .anim.json przy pierwszym użyciu. Stworzenia dwunożne (flaga Bipedal): animacje xbase_anim
z własnymi stworzenia z pierwszeństwem (CreatureAnimation: addAnimSource(xbaseanim) – dotąd np. szkielet miał tylko
własne walkforward1h), z flagą „Weapon & Shield”: broń w dłoni i tarcza na „Shield Bone” z ekwipunku
(CreatureWeaponAnimation::updateParts, autoEquip, poświata zaklęć) i animacje broni jak NPC (dobycie, zamach,
strzał). Na RTX 5090 (--combat-diag, Seyda Neen): krab błotny – ataki attack1–3 z trafieniem na kluczu „hit”
(ok. 0,55 s od początku), kolejne co ok. 0,9 s, odrzut gracza hit1–hit5 po trafieniach; szkielet-wojownik –
ciosy weapononehand z siłą 0,62–1,0; szkielet-łucznik – strzały na „shoot release” z siłą naciągu 0,34–0,82;
bez błędów skryptów. test_npc_weapon_anim 23 sprawdzenia. Poprawka po zgłoszeniu użytkownika („szkielety jak na
nartach”): nogi szkieletu to zwykłe węzły modelu (nieskórowane części), nie kości Skeleton3D – animacje xbase_anim
budowane były tylko na kościach, więc nogi stały. Teraz ścieżki z _anim_targets (kości i węzły), zdejmowanie ruchu
korzenia także dla węzła Bip01, maski warstw (dół/tułów/ramiona) również dla węzłów (przodek w ścieżce = korzeń
grupy). RTX: szkielet-wojownik w runforward1h – stopa (węzeł) względem aktora krąży z = −0,8…+0,14 m,
y = 0,16…0,7 m w cyklu, tempo 0,68 przy 2,18 m/s.
Druga poprawka po zgłoszeniu („niewidzialny miecz u szkieleta”): „Weapon Bone” i „Shield Bone” szkieletu to także
węzły, nie kości – broń nie była przypinana (attach_rigid tylko do kości). Teraz mocowanie do węzła modelu o nazwie NIF,
gdy nie ma kości, i zapas „Weapon Bone” dla broni z kością typu (updatePart). RTX: skeleton_vemynal (topór, tarcza) –
broń ukryta przed dobyciem, widoczna od klucza „equip attach”, tarcza przypięta; szkielet-łucznik – łuk widoczny.
showCarriedLeft jak updateWeaponState (bez animacji tarczy – [Game] shield sheathing wyłączone): przy zmianie typu
broni lewa ręka (tarcza na „Shield Bone”, MWShield stworzeń, trzymane światło) widoczna tylko dla typu bez flagi
dwuręcznej (broń dwuręczna, łuk, kusza i przygotowany czar – ukryta; brak broni, jednoręczna, rzucana – widoczna);
także po przebudowie modelu (rebind) – gracz (3. i 1. osoba), NPC i stworzenia. test_weapon_anim 26 sprawdzeń.

**Efekty przywołań, pułapki dusz i odbicia (roadmapa 1.7):** VFX_Summon_Start na przywołanym stworzeniu
(summoning.cpp), VFX_Summon_End w świecie w miejscu usuwanego stworzenia (cleanupSummonedCreature), VFX_Soul_Trap
w miejscu stworzenia przy udanej pułapce dusz i dźwięk „conjuration hit” w tym miejscu (dotąd bez pozycji),
VFX_Reflect na celu, który odbił czar (ActiveSpells; konwerter: VFX_Reflect zamiast błędnego VFX_ReflectTarget,
WORLD_EXPORT_VERSION 23). test_spell_vfx 41 sprawdzeń (odbicie z rekordem Odbicia dopisanym w teście).

**Poświata zaklętych przedmiotów (roadmapa 1.7):** jak SceneUtil::addEnchantedGlow i shader obiektów z @envMap
(`mw_glow.gd`): 32 tekstury textures/magicitem/caust00–31 (Texture2DArray), klatka = czas × 16 mod 32, współrzędne
z mapy sferycznej (odbicie kierunku widoku od normalnej w przestrzeni widoku – objects.vert), kolor pierwszego efektu
zaklęcia (Class::getEnchantmentColor; zaklęcie bez efektów – biel), dodawane po oświetleniu (preLightEnv = 0) – w porcie
drugi przebieg materiału (next_pass: addytywny, bez oświetlenia i mgły) z testem/mieszaniem alfa materiału bazowego;
ponowna poświata zastępuje poprzednią. Gdzie: części zaklętej odzieży i zbroi NPC i gracza (insertBoundedPart),
tarcza, broń w dłoni (także pierwsza osoba), zaklęte przedmioty w świecie (ObjectAnimation: broń, zbroja, odzież,
księgi/zwoje) i poświata czasowa 1,5 s na drzwiach/pojemnikach przy Zamknięciu/Otwarciu (addSpellCastGlow). Test
test_glow (19 sprawdzeń, także z renderowaniem Vulkan – bez błędów shadera). Różnice: czas animacji z TIME
(OpenMW – czas symulacji), mgła nie wygasza poświaty (OpenMW dodaje ją przed mgłą). Przy okazji pociski broni
(strzały, bełty, broń rzucana – dotąd niewidoczne) dostały model przedmiotu bez kolizji, poświatę zaklęcia
(launchProjectile) i orientację wzdłuż prędkości bez przechyłu co klatkę (lookAt w moveProjectiles); test_glow
22 sprawdzenia.

**Czary z animacją (roadmapa 1.5):** updateWeaponState dla Weapon::Spell – gotowa magia to „broń” spellcast
(dobycie equip start → equip stop bez broni w dłoni), naciśnięcie przy gotowości gra „<zasięg> start” →
„<zasięg> stop” wg zasięgu pierwszego efektu czaru (0 na siebie, 1 dotyk, 2 cel), a czar rzucany jest dopiero na
kluczu „<zasięg> release” (handleTextKey → World::castSpell); przedmioty magiczne bez animacji ([Game] use magic
item animations wyłączone – jak domyślnie w OpenMW). NPC: wybrany czar przełącza na DrawState_Spell (spellcast),
rzut na kluczu release, odstęp jak dotąd. Przebudowa postaci (zmiana wyglądu/ekwipunku) nie zeruje już stanu broni
(rebind – animacja w toku przerwana, broń w gotowości). Bez grupy spellcast w szkielecie – rzut od razu jak dotąd.
Testy: test_player_weapon_anim (18), test_npc_weapon_anim (11). Zostają efekty wizualne czaru (VFX_Hands, 1.7).

**Kałuże – przyczyna znaleziona (porównanie z OpenMW użytkownika, ten sam widok):** w OpenMW w miejscu „kałuży”
z komórki (-2,-10) jest suchy teren. MWWorld::Cell ustawia poziom wody komórek zewnętrznych na −1 j.
(mWaterHeight = −1; GetWaterLevel zwraca 0 – „vanilla oddity” w cellextensions.cpp), a port i konwerter
przyjmowały 0. Teren w tym miejscu ma wysokość dokładnie 0 (LAND, wysokość wg MCP openmw_land_point 0,44 j.,
w danych portu wierzchołki 0 i 8 j.), więc w porcie leżał w płaszczyźnie wody (stąd migotanie, „kałuża od
linijki”, znikanie z załamaniem), a w OpenMW – 1 j. nad wodą. Teraz woda zewnętrzna na −1 j. (płaszczyzna wody,
pływanie gracza i aktorów, odbicia; MWCellBuilder.water_height_m), konwerter zapisuje −1 j. (dane bez ponownej
konwersji – port nadpisuje 0 z danych). Wcześniejsze poprawki (przesunięcie głębokości wody, krawędzie kałuż)
zostają – dotyczą terenu w płaszczyźnie wody, który teraz praktycznie nie występuje.

**Woda – kolejne zgłoszenia:** (1) z głębokiej wody nie dało się wyjść: pod wodą pozycję po poślizgu po zboczu
obcinano do poziomu pływania i nie było próby stopnia; MovementSolver OpenMW odrzuca tylko składową ruchu w górę,
a zderzenie pod wodą też próbuje Stepper::step – tak pływak wchodzi na brzeg; teraz tak samo, a stworzenie tylko
wodne (mIsAquatic) nie wychodzi stopniem ponad wodę (test_swim_exit: stary kod – pływak zostaje w wodzie, nowy –
wychodzi; ryba zostaje). (2) Kroki w kałuży: dobór dźwięku jak Npc::getSoundIdFromSndGen (stopy poniżej poziomu
wody → FootWater) – zmierzone na RTX w miejscu zgłoszenia: w kałuży, gdzie stopy są pod wodą, gra FootWaterLeft/
Right; tam, gdzie teren leży na wysokości wody lub wyżej (y ≥ 0), stopy nie są pod wodą – jak w OpenMW. (3) Podczas
tego pomiaru co chwilę grał dźwięk „drown”: port topił wszystkie istoty pod wodą (np. kraby błotne), a
Actors::update wywołuje updateDrowning tylko dla NPC – poprawione.

**Śmierć aktora – kolejność jak Actors::update/notifyDied:** OpenMW gra animację śmierci, a dopiero gdy się
skończy (isAnimPlaying == false), wywołuje notifyDied: zdejmuje efekty magiczne, kończy przywołania aktora,
zwiększa licznik śmierci (GetDeadCount) i ustawia OnDeath. Port robił to w chwili spadku zdrowia do zera. Teraz
kończy śmierć sygnał końca animacji AnimationPlayer (bez animacji – od razu); stan „w trakcie śmierci” jest w zapisie,
a wczytanie kończy przerwaną śmierć (pozycja leżąca od razu). test_death_anim (12): OnDeath dopiero po animacji,
licznik +1; test_combat i test_magic bez zmian.

**Animacje broni (roadmapa 1.4, część 1 – gracz):** konwerter zapisywał tylko grupy z kluczami „start” i „stop”,
więc grup broni i czarów (WeaponOneHand, WeaponTwoHand, HandToHand, BowAndArrow, Crossbow, ThrowWeapon, SpellCast –
klucze „Equip Start”, „Chop Start”…) w danych nie było. Teraz klip grupy bez start/stop obejmuje jej klucze od
pierwszego do ostatniego (OpenMW odtwarza grupę od dowolnego klucza – Animation::reset); pliki .kf mają własną
wersję konwertera (kf2anim-0.2.0), więc ponowna konwersja dotyczy tylko animacji, nie modeli. `mw_weapon_anim.gd`
– CharacterController::updateWeaponState na warstwach: grupy i krótkie nazwy z weapontype.cpp z zastępczymi
getWeaponAnimation (np. krótkie ostrze → weapononehand), dobycie equip start → equip stop („equip attach”),
schowanie unequip start → unequip stop („unequip detach”), zamach „<typ> start” → „<typ> max attack” trzymany
przyciskiem, puszczenie – prepareHit (siła = calculateWindUp, świst), odcinek „max attack” → „hit” z pominięciem
części wg siły, trafienie na kluczu „chop/slash/thrust hit” (handleTextKey, mReadyToHit), potem small/medium/large
follow; strzał – „shoot release”. Gracz: trafienie i strzał dopiero na kluczu animacji (wcześniej w chwili
puszczenia przycisku, siła z czasu trzymania 0,6 s), ruch i bezczynność z krótką nazwą broni (idle1h,
walkforward1h – fallbackShortWeaponGroup). Bez grup broni w szkielecie (dane sprzed ponownej konwersji) – dawne
zachowanie. Testy: test_weapon_anim (21, syntetyczne), test_player_weapon_anim (10). Zostaje: NPC (AiCombat),
modele broni w dłoni i na pochwie (showWeapons), czary (spellcast), pierwsza osoba (1.6).

**Animacje broni – część 2 (NPC) i sprawdzenie na RTX 5090:** po ponownej konwersji danych użytkownika
(xbase_anim: weapononehand, weapontwohand, handtohand, bowandarrow, spellcast…) przebieg `--weapon-diag` na
zapisie użytkownika: dobycie handtohand (tułów i ręce z grupy broni, nogi z ruchu, AnimationTree włączone tylko
na czas animacji), bezczynność idlehh, zamach chop do pełnej siły w 0,31 s, puszczenie, trafienie na kluczu
„chop hit” 0,31 s po puszczeniu z siłą 1, large follow, schowanie, powrót do idle; bez błędów skryptów. NPC
(dwunożni) jak AiCombat: broń dobyta przez cały czas walki (DrawState_Weapon), atak tylko z bronią w gotowości
(readyToStartAttack), siła docelowa los 0..1 i trzymanie zamachu, dopóki zamach jej nie osiągnie
(AiCombatStorage::updateAttack), trafienie na kluczu animacji w zasięgu broni, odstęp fCombatDelayNPC + los;
ruch i bezczynność z krótką nazwą broni; po walce broń chowana. Stworzenia i strzały NPC – dawna ścieżka.
test_npc_weapon_anim (8).

**Model broni w dłoni:** NpcAnimation::updateParts (CarriedRight) – model broni z objects.json na kości z
weapontype.cpp („Weapon Bone”, łuk „Weapon Bone Left”, lewa strona odbita jak attach.cpp), ukryty, dopóki broń
nie jest dobyta; pokazywany na kluczu „equip attach” (bez klucza – na początku dobycia) i ukrywany na „unequip
detach” (showWeapons), u gracza i NPC; po przebudowie postaci (zmiana ekwipunku) widoczność wraca do stanu
kontrolera. [Game] weapon sheathing (broń na pochwie) – domyślnie wyłączone w OpenMW, nieprzeniesione.
test_player_weapon_anim (12).
Na RTX 5090 (zapis użytkownika, `--weapon-diag --diag-equip="chargen dagger"`): sztylet (krótkie ostrze →
zastępcza weapononehand), model ukryty do „equip attach” (0,2 s dobycia), widoczny przez zamach, trafienie
(siła 1) i follow, ukryty na „unequip detach”; bezczynność idle1h z bronią, idle po schowaniu; bez błędów skryptów.

**Warstwy animacji (roadmapa 1.3) – `mw_anim_layers.gd`:** podstawa pod animacje broni, czarów i pierwszej
osoby. Jak MWRender::Animation: cztery grupy kości z detectBlendMask (dolna część / korzeń, tułów od
„Bip01 Spine1”, lewa i prawa ręka od obojczyków), stany grup z priorytetem na każdą grupę kości (MWMechanics::
Priority), maską, prędkością, odcinkiem start → stop z kluczy tekstowych grupy (Animation::reset – ostatnie
wystąpienie, „loop start” bez klucza → „start”), pętlami „loop start” → „loop stop” z liczbą powtórzeń,
setLoopingEnabled, autowyłączaniem, zastępowaniem stanu o tym samym priorytecie i powiadamianiem o kluczach
tekstowych w kolejności (TextKeyListener – pod trafienia broni). W każdej grupie kości wygrywa najwyższy
priorytet (resetActiveGroups); podstawą jest dotychczasowy AnimationPlayer (ruch, bezczynność) z
Priority_Movement. Bez nadpisań AnimationPlayer działa jak dotąd; z nadpisaniem AnimationTree w trybie ręcznym
składa pozę (na grupę kości: animacja + TimeSeek, Blend2 z filtrem ścieżek kości), a AnimationPlayer jest
przesuwany ręcznie przed drzewem. Konwerter danych bez zmian: klucze tekstowe grupy z anim.json trafiają do meta
klipu. Pierwszy użytkownik: powalenie i nokaut (Priority_Knockdown, pętla nokautu przez setLoopingEnabled jak
refreshHitRecoilAnims); śmierć czyści warstwy. Testy: test_anim_layers (21, szkielet syntetyczny: maski, nogi
z ruchu przy broni w tułowiu i rękach, maska jednej ręki, klucze, pętle, autowyłączanie), test_knockdown (12),
test_death_anim, test_combat.

**Powalenie i nokaut (roadmapa 1.2):** jak CharacterController::refreshHitRecoilAnims – powalony aktor gra
grupę knockdown (swimknockdown w wodzie) od „start” do „stop” i wstaje po jej końcu (wcześniej stałe 2 s, bez
animacji); nokaut (kondycja < 0) gra knockout i zapętla odcinek „loop start” → „loop stop”, dopóki kondycja jest
ujemna (setLoopingEnabled), potem dogrywa wstawanie. Animacje ruchu AI nie nadpisują powalenia. Bez grupy w
szkielecie – dawne 2 s. test_knockdown (12).

**Cz. 39 – księżyce Masser i Secunda.** Port nie miał księżyców (GetMasserPhase/GetSecundaPhase zwracały 0
z wpisem „missing”, TurnMoonRed/White nic nie robiły). Teraz jak OpenMW 0.51:
* `MoonModel` (weather.cpp) w `mw_weather.gd`: kąt od horyzontu (15° × prędkość na godzinę, minimalna prędkość
  180/23/15, wschód przesuwany co dzień o Daily_Increment w pętli 24-dniowej od 16 Last Seed), faza co 3 dni
  (pełnia 16 Last Seed) ze zmianą dopiero, gdy księżyc jest niewidoczny (moonPhaseHour), mieszanie cienia
  (Fade_Start/End_Angle), alfa = earlyMoonShadowAlpha × hourlyAlpha (Fade_In/Out, gaszenie minutę przed końcem).
  Arytmetyka pojedynczej precyzji jak w C++ – w podwójnej precyzji 7 z 4896 stanów wypadało dokładnie na granicy
  180° (zachód) inaczej. Dzień = DaysPassed (TimeStamp::getDay).
* Odniesienie: `tools/moon_ref.cpp` – kod MoonModel z OpenMW skopiowany dosłownie (zaślepki TimeStamp/Fallback),
  wartości Moons_* z domyślnych OpenMW; wynik `godot/tests/data/moon_ref.json` (dni 0–50 co pół godziny, oba
  księżyce). test_moons: kąt, faza, mieszanie cienia i alfa – 0 różnic na 2448 wierszach.
* Rysowanie jak Moon (skyutil.cpp) i paintMoon (sky.frag) w shaderze nieba: kierunek rotX(kąt)·rotZ(Axis_Offset)·
  (0, 1, 0), kwadrat zwrócony do kamery o boku 450 × Size/125 w odległości 1000, tekstury
  tx_{masser|secunda}_{faza}.dds i maska tx_mooncircle_full_{m|s}.dds; mieszanie premultiplied: maska w kolorze
  nieba zasłania tło i gwiazdy, faza × kolor księżyca × mieszanie cienia dodawana; przezroczystość = alfa ×
  Glare_View pogody (setState, potem adjustTransparency); chmury rysowane na księżycach. test_moons_render
  (renderowanie: oświetlona połowa fazy, cień w kolorze nieba, gwiazdy zasłonięte, alfa 0 – niewidoczny, kolor
  skryptu).
* GetMasserPhase/GetSecundaPhase = Moon::getPhaseInt (0 nów … 4 pełnia); TurnMoonRed/White – Secunda
  w Moons_Script_Color albo biała; kolor nie jest zapisywany i wraca do białego po wczytaniu (RenderingManager::clear).
  Inwentaryzacja MWScript: brakujących funkcji 0.
* Porównanie z OpenMW przez MCP (po naprawie autoryzacji XWayland w MCP-openMW: serwer miał nieaktualne XAUTHORITY
  z poprzedniej sesji – runner uzupełnia je plikiem bieżącej sesji): Masser w tym samym miejscu kadru i podobnej
  wielkości (promień ok. 90 px przy 1080 p), kontrast tarczy do nieba zbliżony (OpenMW +0,08/+0,06/+0,06, port
  +0,10/+0,04/+0,04), ale niebo nocne portu ok. 2 × jaśniejsze (0,13–0,16 wobec 0,06–0,08). Przyczyna: emisja chmur
  „mgła + 0,13” i mieszanie liczone w porcie liniowo, a w OpenMW w przestrzeni gamma (sky.frag bez framebuffera
  sRGB) – 0,13 dodane liniowo to ok. 0,4 po wyświetleniu. Poprawione: chmury i księżyce liczone w przestrzeni gamma
  (L^(1/2,2), jak tablica gamma środowiska).

Test `test_camera.gd` (45 sprawdzeń); test_player_controls (kolejność i domyślne klawisze nowych akcji),
test_console_toggles (PCForce1st/3rdPerson) zaktualizowane do zachowania OpenMW.
Różnice, które zostają: strona ustawień „Camera” skryptów Lua (view over shoulder, standing preview, move360,
head bobbing, zmiana ramienia, ignoreNC) – port nie ma ustawień skryptów Lua, obowiązują domyślne wartości OpenMW
(wyłączone); w pierwszej osobie brak rąk i broni 1st (VM_FirstPerson); w trzeciej osobie brak animacji broni
i czarów (postawy, ataki, wyciągnięta broń w dłoni), obrotu w miejscu (turnleft/right) i animacji trafienia;
ciała zabitych NPC nadal układane obrotem, nie animacją śmierci.

### 7.18 Akcje sterowania OpenMW 0.51 (P2, cz. 26)

Porównane z `BindingsManager::loadKeyDefaults/loadControllerDefaults/getActionKeySorting/getActionControllerSorting/
actionValueChanged`, `ActionManager::executeAction`, `InventoryWindow::cycle`, `SpellWindow::cycle`,
`scripts/omw/input/playercontrols.lua`, `ScreenCaptureHandler`/`WriteScreenshotToFileOperation`.

| Akcja | Domyślnie (klawiatura / pad) | Stan |
|---|---|---|
| Activate / Jump | **Spacja / E** (było odwrotnie: E / Spacja) · A / lewy spust | poprawione domyślne (zapisane przypisania gracza bez zmian – jak input_v3.xml) |
| AlwaysRun | Caps Lock · – | zaimplementowane: bieg = Run ≠ alwaysRun, przełącznik zapisywany w ustawieniach (`always_run`), tylko gdy ruch dozwolony (bez pauzy, trybu GUI i blokady skryptu) |
| AutoMove | Q · – | zaimplementowane: ruch do przodu, wyłączany pierwszym ruchem przód/tył (ruch w bok go nie wyłącza) |
| CycleWeaponLeft/Right | [ / ] · X + lewy/prawy spust | zaimplementowane: kolejna broń prawej ręki w kolejności SortFilterItemModel bez grupowania typów, z pominięciem stosów tego samego przedmiotu, założenie jak użycie w ekwipunku; nie w trybie GUI, w ataku, przy paraliżu, powaleniu, śmierci; wilkołak – sWerewolfRefusal |
| CycleSpellLeft/Right | - / = · Y + lewy/prawy spust | zaimplementowane: kolejna pozycja SpellModel (moce, czary, przedmioty magiczne), bez wyboru – pierwsza |
| Screenshot | F12 · – | zaimplementowane: `screenshots/screenshotNNN.<format>` w katalogu danych (launcher: obok `saves`), `[General] screenshot format` (png), komunikat ScreenshotMade/Failed tylko przy `notify on saved screenshot` (domyślnie wył.) |
| TogglePOV, ZoomIn/ZoomOut | Tab, kółko · prawa gałka | zgodne od cz. 37 (kamera trzeciej osoby – punkt 7.17) |
| TogglePostProcessorHUD | F2 | zależne od nieprzeniesionego post-processingu (shadery Lua/omwfx) |

Nowe akcje są na liście przypisań okna opcji w kolejności OpenMW (klawiatura i pad) z opisami z GMST
(sAlways_Run, sAuto_Run, sPrevSpell, sNextSpell, sPrevWeapon, sNextWeapon, OMWEngine:Screenshot).
Test `test_player_controls.gd` (45): domyślne klawisze i przypisania, kolejność listy, AlwaysRun (bieg, zapis),
AutoMove (bok/przód/tył), Cycle Weapon (pierwsza bez broni, następna, poprzednia, zawinięcie, blokada w menu),
Cycle Spell (pierwsza, następna, zawinięcie, wilkołak). `test_settings` i `test_gamepad` – oczekiwane domyślne
klawisze poprawione na wartości OpenMW (wcześniej test utrwalał odwrócone Activate/Jump).
Ustawienie „Always Run” w GUI jest w OpenMW 0.51 na stronie skryptów Lua (Scripts → OpenMW Controls) – zakładka
Scripts zależy od nieprzeniesionego Lua (punkt 7.16); przełącza je klawisz.

### 7.19 Okno ↔ pełny ekran i rozdzielczości na sprzęcie użytkownika (P3, cz. 27)

Diagnostyka `--diag-display` (`mw_display_diag.gd`) uruchomiona przez MCP na RTX 5090 użytkownika (3440 × 1440,
dane gry, kopia zapisu): kolejno okno 1280 × 720, 2560 × 1440, 3440 × 1440, 3840 × 2160, pełny ekran w oknie,
pełny ekran wyłączny, okno 1280 × 720, pełny ekran – przez `main.apply_display` (ta sama ścieżka co okno opcji),
po 45 klatkach wiersz liczb. Wyniki:

| Sprawdzenie | Wynik |
|---|---|
| rozmiar widoku = rozmiar okna we wszystkich krokach (bez rozciągania 16:9 do 21:9 – projekt bez trybu stretch) | tak (8/8) |
| HUD po zmianie: paski przy lewej krawędzi (x = 15), minimapa i ikony efektów przy prawej, dół ekranu – według rozmiaru widoku | tak (8/8) |
| celownik na środku ((widok − 31) / 2) | tak (8/8) |
| powrót z pełnego ekranu do okna i ponownie do pełnego ekranu | tryb i rozmiar zgodne |
| wyśrodkowanie okna | **niesprawdzalne w tym przebiegu**: proces z MCP działał na Wayland (bez autoryzacji X11), a Wayland nie pozwala programowi ustawiać ani odczytywać położenia okna (zawsze 0, 0); launcher uruchamia grę przez X11 |
| pełny ekran wyłączny | na Wayland Godot daje tryb pełnoekranowy okna (brak trybu wyłącznego) |
| skala interfejsu | na Wayland `screen_get_scale` = 2,0 z ułamkową skalą pulpitu – UI w tym przebiegu 1,15; przez X11 (launcher) skala 1,0. OpenMW na Wayland/XWayland – nieporównane |

Do potwierdzenia przez użytkownika z launchera (X11): wyśrodkowanie okna po przejściu z pełnego ekranu, przełączanie
w trakcie gry, podpowiedzi przy krawędziach 21:9 i przewijanie list (automatycznie sprawdzone tylko w testach
`test_tooltips` i `test_ui_geometry`).
OpenMW przy pełnym ekranie wyłącznym zmienia tryb monitora na wybraną rozdzielczość; Godot 4 nie zmienia trybu
monitora (pełny ekran zawsze w rozdzielczości pulpitu) – **odstępstwo zależne od silnika Godot**: w pełnym ekranie
wybór rozdzielczości nie ma skutku.

### 7.20 Konsola i ustawienia – trzy kategorie (P4, cz. 27)

**Konsola / MWScript** – 298 nazw instrukcji i funkcji z `components/compiler/extensions0.cpp` (OpenMW 0.51):

| Kategoria | Nazwy |
|---|---|
| 1. zaimplementowane (285) | wszystkie pozostałe; w cz. 27–28 doszły: GetPCRunning, GetWindSpeed (0 we wnętrzach), Get/Set/ModPCVisionBonus (Night Eye ograniczony do [0, 1]), PCGet3rdPerson (0 – widok zawsze pierwszoosobowy), PCForce1stPerson, ToggleSky (ts), ToggleWater (twa), ToggleWireframe (twf), ToggleWorld (tw), ToggleScripts, ToggleFullHelp (tfh – pełna pomoc w podpowiedziach: Owner, Owner Faction, Rank, Global, Script), ToggleFogOfWar (tfow), User1–4; **cz. 28:** AddToLevCreature, AddToLevItem, RemoveFromLevCreature, RemoveFromLevItem (kopia listy z dopisaną/usuniętą pozycją jako rekord w GameState.created – ESMStore::overrideRecord, w zapisie gry), TogglePathGrid (tpg – romby i krawędzie jak createPathgridGeometry), ToggleCollisionBoxes / ToggleCollisionGrid (tcb / tcg – kształty kolizji), ToggleBorders (tb – CellBorder: 2 × 40 odcinków 10 j. nad terenem, czarno-żółte), BetaComment / bc / ORI (czas, plik treści, RefNum, RefID, komórka, siatka, współrzędne, model, skrypt, notatki), MenuTest, TestCells, TestInteriorCells (tylko bez gry, jak OpenMW), TestModels (t3d) |
| 2. brakujące, możliwe teraz | brak |
| 3. zależne od nieprzeniesionych części | (PCForce3rdPerson, ToggleVanityMode – przeniesione w cz. 37); GetMasserPhase, GetSecundaPhase, TurnMoonRed/White – księżyce nieba (SkyManager::Moon); ReloadLua – Lua; ShowSceneGraph – graf sceny OSG; ToggleNavMesh, ToggleRecastMesh, ToggleActorsPaths (tap), SetNavMeshNumber – DetourNavigator (port używa nawigacji Godota) |

BetaComment bez listy tekstur modelu (TextureFetchVisitor i archiwa BSA w VFS – port czyta przekonwertowane modele).
Pełna pomoc: bez wierszy „Stolen … from …” (port nie prowadzi rejestru skradzionych przedmiotów według właścicieli,
MechanicsManager::getStolenItemOwners) i bez dopisku postaci wilkołaka w nazwie NPC.

**Ustawienia okna opcji** (37 ustawień z `openmw_settings_window.layout` 0.51):

| Kategoria | Ustawienia |
|---|---|
| 1. zaimplementowane | GUI: menu transparency, tooltip delay, subtitles; Game: difficulty, actors processing range, best attack; Saves: autosave; HUD: crosshair; Sound: 5 głośności; Input: invert x/y, camera sensitivity, enable controller; Video: rozdzielczość, tryb okna, VSync, window border; Camera: field of view, viewing distance; Water: shader; General: gmst overrides l10n; Language; w cz. 27: **[General] anisotropy** (suwak w Detail Level, poziom filtrowania anizotropowego widoku), **[Water] refraction, sunlight scattering, wobbly shores** (przełączniki w zakładce Water; gałęzie @waterRefraction / @sunlightScattering / @wobblyShores w shaderze wody, bez załamania – kolor wody z odbiciem i przezroczystość waterTransparency; domyślnie jak settings-default.cfg: refraction wyłączone) |
| 2. brakujące, możliwe teraz | brak – w cz. 28 doszły [Shaders] maximum light distance i light fade start (wygaszanie świateł z odległością od kamery: distance fade świateł Godota od start × odległość do odległości) oraz minimum interior brightness (ambient wnętrza); ustawiane w pliku ustawień gry (`maximum_light_distance`, `light_fade_start`, `minimum_interior_brightness`) – zakładki Lights w oknie opcji nie dodano, bo jej pozostałe pola (lighting method, max lights, light bounds multiplier, przełączniki Shaders) zależą od potoku oświetlenia OpenMW, a układ VBox tej zakładki bez nich byłby inny niż w 0.51 |
| 3. zależne | Texture Filtering (Bilinear/Trilinear) – filtr mipmap próbników Godota ustalany przy starcie (rendering/textures/default_filters), OpenMW zmienia go w trakcie gry; Shadows – w oknie opcji 0.51 tej zakładki nie ma; Post Processing enabled – post-processing OpenMW (omwfx) nieprzeniesiony; Video gamma – rampa gammy monitora (SDL_SetWindowGammaRamp), Godot nie ma odpowiednika; Shaders: lighting method, force per pixel lighting, classic falloff, clamp lighting, match sunlight to sun – potok oświetlenia OpenMW (Godot Forward+ ma własny); Water: texture quality, reflection detail, rain ripple detail – odbicie wody jest przybliżeniem nieba (bez kamery odbicia RTT) i bez zmarszczek deszczu; zakładka Scripts – Lua |

Pliki `godot/l10n/OMWEngine/*.yaml` i `Calendar/en.yaml` pochodziły z nowszej wersji OpenMW niż 0.51 (np.
`LightsClusteredLighting` zamiast `LightingMethod`, Calendar `timeFormat`) – w cz. 28 zastąpione plikami 0.51; żaden
usunięty klucz nie był używany w kodzie poza `timeFormat` (godzina w oknie odpoczynku i zapisu liczona teraz jak
WaitDialog/SaveGameDialog 0.51: „%i %s” z #{Calendar:am}/#{Calendar:pm} – ten sam wynik).
Test `test_console_toggles.gd` (53).

### 7.21 Werdykt etapu GUI

Etapu 10 **nie można zamknąć** bez potwierdzenia na sprzęcie użytkownika z launchera (X11): ekran ładowania przy
wczytaniu zapisu, przejścia okno ↔ pełny ekran i wyśrodkowanie okna. Okno naprawy i lista kupca porównane zrzutami
z OpenMW na VM (punkt 7.17) – w liście kupca zostały pojedyncze różnice pól (do sprawdzenia lokalnie). Kategoria 2
z punktu 7.20 – wyczerpana; pliki l10n OMWEngine i Calendar – z 0.51 (cz. 28).
Ekran ładowania przy wczytaniu zapisu – naprawiony i zmierzony na RTX 5090 użytkownika (punkt 7.17; proces przez
MCP na Wayland – potwierdzenie z launchera po stronie użytkownika). Lista towarów kupca – przyczyny usunięte
(punkt 7.17), porównanie zrzutem z OpenMW u tego samego kupca – do zrobienia.

### 7.21a Cast/ExplodeSpell aktorów jak AiCast (roadmapa 1.5)

Polecenia `Cast` i `ExplodeSpell` wywołane na aktorze (nie graczu) wstawiają pakiet AI `cast` (AiCast, TypeId 9,
priorytet 3) zamiast natychmiastowego efektu. Pakiet obraca aktora do celu, dobywa magię (animacja spellcast
self/touch/target), a w chwili „release” rzuca czar skryptowo jak `CastSpell::cast(..., manualSpell=true)`:
bez kosztu many, bez losowania powodzenia. Aktor bez animacji rzuca od razu. Ponowne `Cast` w trakcie rzucania
jest pomijane jak w OpenMW (`isCastingSpell`). ExplodeSpell wywołuje eksplozję w miejscu rzucającego.
Test: test_ai_cast (11 sprawdzeń); regresja test_magic, test_enchanting, test_ai_mechanics, test_combat_ai,
test_npc_weapon_anim, test_scripts, test_mwscript_functions – zielone (Xvfb + lavapipe).

### 7.21b Pierwsza osoba – osobne FOV i głębia (roadmapa 1.6)

NpcAnimation OpenMW w widoku VM_FirstPerson dodaje do korzenia modelu OverrideFieldOfViewCallback
([Camera] first person field of view, domyślnie 60°, clamp 1–179) i przenosi go do RenderBin_FirstPerson
z DepthClearCallback (bufor głębi czyszczony przed rękami – broń nie wchodzi w ściany ani w przeciwnika).
W porcie (mw_first_person.gd): każdy materiał modelu 1st (ręce, broń, strzała, efekty na dłoniach, także węzły
dodane później – SceneTree.node_added) dostaje kopię z `use_fov_override` (pionowe FOV jak keep_height)
i `Z_CLIP_SCALE = 0,01` (głębia ściśnięta przy bliskiej płaszczyźnie – zasłania wszystko dalsze niż ~5 cm,
oświetlenie i cienie bez zmian). Poświata zaklęć (shader next_pass) ma te same parametry (fp_clip, fp_fov).
Materiały współdzielone i model trzeciej osoby bez zmian. Opcja launchera „First person field of view”
(first_person_fov). Diagnostyka: `--fp-diag=1` → wiersz MWGODOT_FP.
Testy: test_first_person (14), render_first_person (obraz na Vulkan/lavapipe: model 1st widoczny przed ścianą
bliższą od niego, zwykły obiekt za ścianą zasłonięty, szerokość wg FOV 1st); regresja test_glow, test_spell_vfx,
test_player_weapon_anim, test_camera, test_weapon_anim, pytest konwertera i launchera – zielone.

### 7.21c Pływanie – porównanie z OpenMW i poprawki (roadmapa 1.1)

Nowe narzędzie MCP `swimcmp` (scenariusz Lua `rlf_swim` w OpenMW, ten sam w porcie: `tools/swim_compare.gd`
albo gra z `--swim-compare` na karcie użytkownika): gracz w głębokiej wodzie przy Seyda Neen, trzecia osoba,
fazy: stanie, płynięcie, szybkie płynięcie, obrót w miejscu, do tyłu, w bok, nurkowanie i wynurzanie. Co 0,1 s:
grupy animacji części ciała, tempo grupy, pozycja, poziom wody. Stworzenia w pobliżu wyłączone (ryby zabijały
gracza w pierwszym przebiegu), zdrowie podtrzymywane.

Różnice znalezione (OpenMW 0.51 → port przed poprawką):
* obrót w miejscu: `swimturnright` z tempem 0,5 → port `idleswim` (brak grup turn*/swimturn* w ogóle);
* ruch w bok: 44 j./s (Actor::getCurrentSpeed × 0,75 przy mIsStrafing) → port 66 j./s;
* rytm ruchu: OpenMW bierze ruch z animacji (movementFromAnimation) – pływak przyspiesza przy wyrzucie rąk
  (~112 j./s) i zwalnia w ślizgu (~30–48 j./s); port płynął ze stałą prędkością;
* poziom pływania: mSwimLevel z wymiarów renderowania (Bounding Box szkieletu × wzrost rasy: 66,5 j. dla Dunmera)
  → port ze stałej wysokości 1,8 m (o ~6 j. za wysoko);
* nurkowanie: tempo animacji z prędkości 3D, port liczył z poziomej składowej (0,53 zamiast 0,62);
* przy okazji: NPC nie mieli skali rasy (Npc::adjustScale – wzrost i waga, np. Altmer 1,1) i w wodzie grali
  walkforward/idle zamiast swimwalk*/idleswim.

Po poprawkach (RTX 5090, te same fazy): wszystkie grupy zgodne, tempo obrotu 0,499/0,5, ruch w bok 48,7/44,2,
w bok biegiem 87,4/82,3, poziom wynurzenia −120,4/−119,8, rytm przyspieszeń jak w OpenMW; średnia prędkość
na wprost o 5–9 % wyższa (start fazy, próbkowanie). Testy: test_swim_move (25), regresja pełnego zestawu.
Dalsze kroki (ta sama seria porównań):
* wstęp grup ruchu: OpenMW gra grupę od klucza „start” (pierwsze ~0,5 s powolne, ~19 j./s), potem pętlę –
  port od razu pętlę; po dodaniu wstępu prędkości 3D w fazach zgodne do ~3 % (nurkowanie 56,4/56,3,
  w bok 43,0/44,2, wstecz 59,2/60,2), tempo animacji przy wynurzaniu z prędkości zamierzonej (0,616/0,616);
* wysokość oka: OpenMW w pierwszej osobie śledzi węzeł „Camera” szkieletu 1st – 124,7 j. nad stopami Dunmera,
  w trzeciej punkt 124 j. × skala węzła bazowego (z wzrostem rasy); port miał stałe 1,65 m (115,5 j.) – teraz
  124,7 / 124 jak OpenMW (pomiar w obu silnikach na lądzie przy Seyda Neen);
* kształt kolizji NPC i gracza z „Bounding Box” szkieletu (0,84 × 1,9 × 0,81 m, środek 0,95 m, bez skali rasy –
  Npc::adjustScale nie dotyczy kolizji) zamiast stałego 0,7 × 1,8 × 0,7 m.
Pełny zestaw testów: zielony (Xvfb + lavapipe).

### 7.21d Błysk i odblask słońca (roadmapa 2.1)

Sun (skyutil.cpp): zapytanie okluzji – piksele tarczy tx_sun_05 o alfie > 0,8 widoczne na najdalszej głębi wobec
wszystkich na ekranie, zmiana ≤ 10/s; błysk tx_sun_flash_grey_05 (kwadrat 2,6 × słońca, bez testu głębi,
skala v × 0,4 + 0,6, poniżej 0,1 – zanikanie); odblask na cały ekran addytywnie: kolor Fader_Color × 2 obcięty
do 1, alfa (1 − kąt/30°) × 0,5 × pora dnia × Glare_View × widoczność. Port (mw_sunglare.gd): zamiast zapytania
GPU – promienie fizyki z kamery w kierunkach punktów tej samej maski (tylko punkty na ekranie; liście drzew bez
kolizji nie zasłaniają – różnica wobec OpenMW), pod wodą zasłonięte. Przy okazji dwie różnice tarczy słońca:
rozmiar jak CelestialBody (bok 450 w odległości 1000: połowa kąta atan 0,225 – port miał 5 × mniejszą) i
przezroczystość × Glare_View (adjustTransparency – przy pochmurnej i deszczowej pogodzie tarcza znika; port
ją pokazywał). Diagnostyka `--sun-diag=1` (MWGODOT_SUN). Testy: test_sunglare (21), render_sunglare (obraz).

### 7.21e Kręgi na wodzie i plusk (roadmapa 2.2)

* kręgi aktorów (RippleSimulation + RipplesSurface przy wodzie z shaderem): mapa 1024² tekseli po 2,5 j. wokół
  gracza (RGBA16F), wbicie kręgów (12 tekseli × getTemporalWaveSizeMultiplier) i równanie falowe applySprings,
  krok raz na klatkę przy ≥ 1/60 s, przesunięcie mapy za graczem; emiterem każdy aktor w wodzie, nie całkiem
  zanurzony (isUnderwater i !isSubmerged), albo chodzący po wodzie; shader wody dodaje normalną z mapy
  (rippleAdd, blendClose/blendFar). Port: blobber i symulacja w jednym przebiegu (wbicie liczone też dla
  próbek sąsiadów), dwa SubViewporty na zmianę – mw_ripples.gd;
* pociski: płaszczyzna wody koliduje z pociskami (CollisionType_Water) – strzała kończy lot na wodzie, czar
  wybucha na powierzchni, krąg w miejscu trafienia (port wcześniej przelatywał przez wodę);
* deszcz: rain_ripples.glsl (rainCombined, połysk rainSpecular), rainIntensity = przezroczystość opadów przy
  hasRipples (Weather_Rain_Ripples / Weather_Snow_Ripples – esmfallbacks.lua) – także fale i brzegi zamiast
  dawnego 0/1; [Water] rain ripple detail (0/1/2) w oknie opcji (Water) i w launcherze;
* plusk: po wylądowaniu NPC i gracza „DefaultLandWater” w wodzie lub na niej, „DefaultLand” na podłożu
  (wcześniej bez dźwięku; port pomija pojedyncze klatki bez podłoża na stokach – < 0,2 s lotu bez skoku).
Woda prosta (bez shadera) w OpenMW ma kręgi cząsteczkowe (ripple00–03, Water_MaxNumberRipples) – do zrobienia.
Testy: test_ripples (20), render_ripples (obraz: kręgi aktora i deszczu zmieniają wodę przy płaskiej mapie fal).

### 7.21f Odbicie wody – cienie i odcięcie pod wodą (roadmapa 2.3)

Reflection (water.cpp): kamera odbicia bez cieni (disableShadowsForStateSet) i z płaszczyzną odcięcia na poziomie
wody (ClipCullNode). Port: słońce z cieniami na warstwie widocznej tylko dla kamery gracza, w odbiciu jego kopia
bez cieni (ten sam kierunek, kolor, widoczność) – wcześniej kamera odbicia liczyła własne kaskady cieni słońca.
Odcięcie: teren jak dotąd (discard w przebiegu odbicia); siatki statyczne z GLB (StandardMaterial3D) nie mają
płaszczyzny odcięcia w Godocie – całkiem zanurzone (granice poniżej poziomu wody komórki, także po SetWaterLevel)
trafiają na warstwę, której kamera odbicia nie rysuje (zanurzone skały i wraki nie zasłaniają już odbitego nieba);
częściowo zanurzone zostają w całości – różnica wobec OpenMW. Diagnostyka `--reflect-diag=1` (MWGODOT_REFLECT).
Test: test_water_reflection (27, w tym 6 nowych).

### 7.21g Wydajność w Seyda Neen (CPU, skrypty)

Pomiar `--perf=1` (MWGODOT_PERF: średni i największy czas części klatki co 5 s, czas procesu, GPU, renderowania
CPU, liczniki mikserów animacji/szkieletów/świateł) na RTX 5090 użytkownika, okno 1920 × 1080, V-Sync wyłączony,
Seyda Neen 13:00, 9 komórek, ~40 aktorów. Gra była ograniczona przez CPU (GPU ~0,5–1 ms):

| stan | FPS | AI | rpg+walka+magia |
|---|---|---|---|
| przed (cz. 37) | ~25 | ~17 ms | ~7 ms |
| po zapamiętaniu autoEquip/autoobliczania/statystyk gracza | ~50 | ~5 ms | ~5,5 ms |
| po mapie efektów, atrybutach i umiejętnościach NPC z kluczem wejść | ~67 | ~5 ms | ~1,1 ms |
| końcowo (opis walczącego, ciężar, GMST w AI) | ~77–79 | ~3,2 ms | ~1,1 ms |

Przyczyna: te same wielkości liczone od nowa przy każdym pytaniu (dziesiątki razy na klatkę na aktora) –
OpenMW liczy je raz (ActiveSpells::update, autoEquip przy zmianie ekwipunku) i w C++. Zapamiętane wyniki mają
pełny klucz wejść porównywany wartością (bez skrótów), więc zmiana czarów, ekwipunku, podstaw efektów czy atrybutów
od razu daje nowy wynik; w obrębie klatki mapa efektów jest ważna tylko przy tych samych działających czarach
i ekwipunku. Przy okazji wyszedł błąd: unieważnianie mapy efektów po funkcjach skryptu nie działało (`game` to
gospodarz skryptów, nie main) – SetResistFire → GetResistFire dawało starą wartość; poprawione. Dialogi wczytywane
są przy starcie jak ESMStore – pierwszy głos bezczynności NPC zatrzymywał wcześniej klatkę na ~0,25 s.

Miksery animacji (88–100 aktywnych) kosztują ~2 ms (`--perf-ab=anim` wyłącza je na przemian co raport).
Zostają: unikanie zderzeń (~0,7 ms), ścieżki AiWander (pojedyncze klatki do ~10 ms przy budowie drogi),
reszta silnika. Pomiar na jednym miejscu i bez skryptów (`--scripts=0`); inne miejsca i pełne skrypty mogą dać
inne liczby.

### 7.21h Wygląd wilkołaka (roadmapa 2.4)

Jak NpcAnimation::updateNpcBase z Type_Werewolf (OpenMW 0.51): korzeń obiektu to skóra wilkołaka
`[Models] wolfskin` / `wolfskin1st` w wariancie „x” (correctActorModelPath: `meshes/wolf/xskin.nif`,
`xskin.1st.nif`) – z jej kształtami (ze skinningiem i sztywnymi, przypiętymi do kości przodka) i animacjami
z `.kf` tej skóry (bez xbase_anim); głowa i włosy z części `WerewolfHead`/`WerewolfHair` (tylko 3. osoba);
getBodyParts dla wilkołaka jest puste – bez części ciała rasy; kolizja z modelu klasy (Npc::getModel:
base_anim). Zmiana typu postaci (BecomeWerewolf/UndoWerewolf → updateParts) przebudowuje wygląd gracza i NPC.
Player::update: wilkołak w pierwszej osobie – nakładka `textures/werewolfoverlay` (ScreenFader pod oślepieniem,
ustawienie `[GUI] werewolf overlay`) i pole widzenia `General_Werewolf_FOV` (gdy ≠ 0), poza tym pole widzenia
z ustawień. CharacterController: `WolfEquip*` przy dobyciu, `WolfSwing*` zamiast `Weapon Swish`, `WolfRun`
w pętli przy biegu gracza bez dobytej broni.

Konwerter: skóry wilkołaka i części głowy/włosów zawsze w potrzebnych modelach, nakładka wśród tekstur
interfejsu, `[General] Werewolf FOV` z Morrowind.ini → `General_Werewolf_FOV` (jak openmw-iniimporter).
Dane gracza mają już skóry i nakładkę (konwersja wszystkich modeli); pole widzenia wilkołaka zadziała po
ponownej konwersji (fallbacks.json bez klucza – jak OpenMW bez fallbacku: bez zmiany pola widzenia).

Sprawdzenie: test_werewolf (32 sprawdzenia na danych syntetycznych); na danych gracza (RTX, `--wolf-diag=become`):
3. osoba – 11 kształtów ze skinningiem i 8 sztywnych, 54 kości, 110 grup animacji, gra „idle”; 1. osoba –
8 + 3 kształty, 102 grupy; nakładka widoczna w 1. osobie. Porównania z OpenMW (zrzut wilkołaka) nie było –
scenariusze MCP nie umieją jeszcze zmienić gracza w wilkołaka. Reszta wilkołactwa (rozmowy, sen, ekwipunek,
fWereWolfRunMult, obciążenie) – punkt 3.6.

### 7.21i Daleki teren (roadmapa 2.5, część 1 – teren)

`[Terrain] distant terrain` (ustawienie `distant_terrain`, domyślnie wyłączone jak w OpenMW; `lod_factor` – `[Terrain]
lod factor`). MWDistantLand odtwarza QuadTreeWorld: drzewo czwórkowe nad komórkami z terenem, węzeł rysowany, gdy
`log2(rozmiar/minSize) ≤ log2(odległość/(komórka·minSize·lod factor))` (DefaultLodCallback, minSize 1/8, odległość
do granic węzła z wysokościami), węzły przecinające aktywną siatkę – głębiej, dalej niż odległość widzenia –
pominięte. Kawałek ma 65 × 65 wierzchołków z co 2^lod wierzchołka danych (getVertexLod), próbkowanych jak
Storage::fillVertexBuffers + sampleCellGrid (granica komórek z komórki na zachód/południe, komórka bez terenu –
wysokość domyślna −2048, fixNormal/fixColour/averageNormal), krawędzie zszyte z mniej dokładnymi sąsiadami
(lodFlags, BufferCache::createIndexBuffer). Tekstury jak teren komórek, ze wspólną paletą (OpenMW dla kawałków ≥ 1
komórki używa map złożonych 512 px – tu bezpośrednio warstwy, obraz z odległości ten sam). Nad kawałkami z terenem
poniżej morza – woda. Różnice: najmniejszy kawałek to komórka (w aktywnej siatce port ma pełny teren komórek), węzły
stykające się z aktywną siatką też idą głębiej (teren komórek nie jest zszywany).

Dane: konwerter zapisuje `world/distant/land.{json,bin}` (wszystkie komórki z terenem, ~43 KB na komórkę); dane
sprzed tej wersji – te same bloki składane w pamięci z `world/terrain` (dane gracza: 1436 komórek w 1,3 s).
Na RTX gracza (Seyda Neen, odległość widzenia 1500 m): 63 kawałki w 0,3–0,5 s pod ekranem wczytywania, FPS bez
zmian (~77). Poprawione po pierwszym uruchomieniu: punkt widzenia z oka gracza (bieżąca kamera widoku chwilowo
bywała inną kamerą i wybór kawałków skakał). Sprawdzenie obrazu na danych gracza (`--distant=mask`) – niepełne:
okno gry przestało dostawać klatki (prawdopodobnie zablokowany ekran), do powtórzenia. Obiekty na horyzoncie
(ObjectPaging) – część 2.

### 7.21j Daleki teren (roadmapa 2.5, część 2 – obiekty) i sprawdzenie na RTX

MWObjectPaging jak ObjectPaging (`[Terrain] object paging`, `object paging min size`; ustawienia `object_paging`,
`object_paging_min_size`): dla każdego kawałka dalekiego terenu referencje jego komórek typu Static, Activator,
Door, Container tylko w kawałkach mniejszych niż 2 komórki (typeFilter), bez ukrytych znaczników i obiektów
wyłączonych w stanie gry, pominięte, gdy promień kuli granicznej modelu × skala < odległość od punktu widzenia ×
min size × min size merge factor (pierwszy próg ObjectPaging; drugi, zależny od kosztu scalania – nie);
geometria ze skinningiem w pozie wiązania (CopyOp: getSourceGeometry), bez kolizji, świateł i cząsteczek.
Obiekty liczone dla (kawałek, rozmiar), niezależnie od zszywania terenu (ObjectPaging::getChunk), budowane po
terenie w kolejnych klatkach. Zamiast scalania geometrii – wspólny MultiMesh na część modelu dla wszystkich
kawałków (pierwsza wersja z MultiMesh na kawałek dawała 28 tys. wywołań rysowania).

Na RTX gracza (Seyda Neen, odległość widzenia 1500 m): 63 kawałki terenu, 31 881 obiektów z 989 modeli (16 873
odrzuconych jako za małe), około 12,8 tys. wywołań rysowania, 40–50 FPS (bez obiektów ~77). Pokrycie
(`--distant=mask`, kamera 70 m nad Seyda Neen, widok na północ): daleki teren we wszystkich kolumnach obrazu od
horyzontu w dół do granicy wczytanych komórek; cienkie przerwy tylko przy tej granicy (obiekty wczytanych komórek
na tle dalekiego terenu), bez pęknięć dalej. Wcześniejsze zawieszenia okna przy sprawdzaniu: gracz ustawiony
17 m nad ziemią ginął od upadku (scenariusz diagnostyczny, nie błąd). Wydajność obiektów – do optymalizacji
na końcu (scalanie po materiałach, mniej przebiegów).

### 7.21k Pozycja startowa AiWander względem adjustPosition (roadmapa 3.1)

OpenMW: AiWander::execute ma własny AiReactionTimer (AiWanderStorage::mReaction; początkowo
Misc::Rng::deviate(0; 0,1), potem deviate(0,25; 0,1); DeviatingPeriodicTimer mija w aktualizacji, gdy zostało
≤ 0), a mInitialActorPosition zapisuje dopiero w pierwszym reactionTimeActions. W Actors::update AI działa przed
adjustPosition (pierwsza aktualizacja aktora), więc start sprzed postawienia na podłożu tylko wtedy, gdy pierwsza
reakcja wypada od razu (losowe opóźnienie ≤ 0, ok. połowa aktorów); inaczej start z pozycji po adjustPosition.

Port przed zmianą: start zapisywany w pierwszym wywołaniu AI (wspólny timer reakcji, bez opóźnienia), zawsze
przed postawieniem – i to kilka klatek wcześniej, bo AI działa w `_process`, a adjustPosition czeka na kolizje
Jolt. Teraz (`mw_ai.gd`): osobny timer wędrówki `wreact` z semantyką DeviatingPeriodicTimer (nowy przy
mAiState.reset), wędrówka niepostawionego aktora wykonuje tylko działania co klatkę (aktor jeszcze nie był
aktualizowany w OpenMW), a reakcja w klatce adjustPosition zapisuje pozycję sprzed postawienia
(`mw_actor.pre_adjust_mw`, `adjust_frame`). Reakcje wędrówki (wybór punktu, wanderNearStart, koniec czasu
pakietu) idą według tego timera.

Weryfikacja: test_wander_start (12: semantyka timera, zakres okresu i opóźnienia początkowego, brak reakcji przed
postawieniem, start sprzed/po adjustPosition zależnie od opóźnienia). OpenMW 0.51 (`openmw_ai_compare_start`,
Seyda Neen, 30 s): slaughterfish @0x95 z odradzania +54 j. – pierwsza próbka −140 j. (dno), ostatnia −38 j.
(płynie w górę ku startowi), inne ryby pod wodą bez zmiany wysokości lub w poziomie – zachowanie, które port
wcześniej pokazywał zawsze, a teraz z tym samym prawdopodobieństwem co OpenMW. Strony portu na prawdziwych danych
po zmianie nie uruchomiłem: maszyna wirtualna (2 rdzenie, 3 GB) kończy `ai_compare.gd` w Seyda Neen bez wyniku,
a MCP Godota na RTX uruchamia tylko scenę główną – do powtórzenia przy porównaniach z sekcji 4.

### 7.21l SetAngle w osiach X/Y (roadmapa 3.2)

OpenMW (OpSetAngle → World::rotateObject): oś x/y/z ustawia kąt z flagą RotationFlag_inverseOrder – węzeł
obrócony w odwróconej kolejności (makeInversedOrderObjectOsgQuat: Rz·Ry·Rx zamiast Rx·Ry·Rz), jak SetAngle
oryginalnego Morrowinda; u/v/w – kolejność zwykła (jak TESCS i reszta gry); inna oś – nic. Kolejność dotyczy
bieżącego węzła – po ponownym wczytaniu komórki addObject buduje obrót zwykły z zapisanych kątów. Aktor: X
ograniczone do ±90°, Y i Z normalizowane, węzeł obracany tylko wokół Z (makeActorOsgQuat); gracz: X to
pochylenie widoku.

Port (`mw_script_host.set_angle`): wcześniej tylko Z (X/Y zgłaszane jako nieobsługiwane). Teraz wszystkie osie;
kąty w stanie gry, odwrócona kolejność jako znacznik węzła (`mw_rot_inverse`) przenoszony przy przebudowie węzła
po innych zmianach stanu (SetPos, zamek…), znikający przy ponownym wczytaniu komórki i przy u/v/w. Węzeł aktora
(`mw_cell_builder`) obracany tylko wokół Z także z danych (wcześniej pełny obrót z rekordu). GetAngle x gracza
zwraca pochylenie kamery (wcześniej 0). Test: test_set_angle (24).

### 7.21m GetLOS z wysokości oczu, GetDetected z zasięgu przetwarzania (roadmapa 3.3)

OpenMW: World::getLOS → PhysicsTaskScheduler::hasLineOfSight – promień między punktami
getCollisionObjectPosition + (0, 0, 0,9 × halfExtents.z) obu aktorów, maska World | HeightMap | Door.
Port liczył stałe 1,5 m nad pozycją (zła wysokość dla stworzeń i ras o innym wzroście). Teraz `MWAI.eye_point`:
środek kształtu kolizji aktora („Capsule”, prostopadłościan z Bounding Box) + 0,9 × połowa jego wysokości – ten
sam punkt w GetLOS, GetDetected i AI (powitania, walka, świadkowie przestępstw). Actors::isActorDetected bez
obserwatora-NPC: getObjectsInRange(pozycja aktora, Settings::game().mActorsProcessingRange) – zasięg z ustawienia
`actors_processing_range` (wcześniej stała 7168 j.), gracz wśród sąsiadów (wcześniej tylko aktorzy AI); martwy
obserwator odpada w awarenessCheck. Test: test_los (9: punkt oczu NPC i stworzenia, ściana tuż poniżej/powyżej
oczu, aktor pomiędzy nie zasłania, zasięg z ustawień).

### 7.21n Zakładka Scripts – ustawienia skryptów kamery i sterowania w GDScript (roadmapa 3.4)

OpenMW 0.51 pokazuje w opcjach zakładkę Scripts ze stronami rejestrowanymi przez skrypty Lua (renderScriptSettings:
filtr, lista stron wg wagi dopasowania, strona z omw/settings/menu.lua); bez wczytanej gry –
#{OMWEngine:ScriptsDisabled}. Wbudowane strony: Camera (omw/camera/settings.lua) i Controls
(omw/input/settings.lua). Port nie uruchamia Lua – obie strony i ich działanie przeniesione do GDScript:

* `mw_script_settings.gd`: grupy i domyślne jak w settings.lua, argumenty rendererów (maxDistance 30–2400,
  przesunięcia ramienia wyłączone bez viewOverShoulder, move360TurnSpeed bez move360, kołysanie: step ≥ 1, roll
  0–90), Reset grupy; wartości jak storage.playerSection z permanentStorage – plik `player_storage.json` obok
  ustawień z gry (zapis atomowy; w testach w pamięci); alwaysRun – wspólne z ustawieniem portu `always_run`;
  teksty z l10n OMWCamera/OMWControls (pliki OpenMW); parser l10n obsługuje teraz bloki `|` z wcięciem i `>`.
* zakładka Scripts w `mw_settings_window.gd` (przed Language): ScriptFilter 300 × 28, ScriptList, ScriptView;
  strona: nagłówek 22, linie, opis 300, grupy z nagłówkiem 20 i przyciskiem Reset, wiersze (nazwa + opis |
  renderer); checkbox „Yes/No” (#{Interface}), number – pole 80 zatwierdzane przy utracie fokusu (liczba
  przycięta do min/max), wyłączone – półprzezroczyste i nieaktywne.
* `mw_camera.gd`: third_person.lua (widok zza ramienia: stany prawe/lewe ramię, walka (0, 15), pływanie;
  automatyczna zmiana ramienia promieniami 90°/30°; odległość z pochylenia i wygładzonej prędkości ×
  zoomOutWhenMoveCoef; narastanie odległości), Camera::updateFocalPointOffset (przejście ogniskowej z prędkością
  i wpływem poprzedniego przejścia, przesunięcie w osi poziomej kamery), celownik zza ramienia, podgląd w bezruchu,
  obrót odroczony, rodzaj kolizji kamery (ignoreNC), move360 (podgląd, ruch względem kamery, obrót postaci
  ku ruchowi, przejście do/z pierwszej osoby kółkiem przy 30 j.), slowViewChange, first_person_auto_switch
  (promienie wstecz ±30 j. na 65 j.), head_bobbing (łuk 60° na krok, przesunięcie oka i przechył;
  oko pierwszej osoby przesuwane w `mw_player_body`, ręce bez przesunięcia), maxDistance.
* sterowanie (`mw_player_controller.gd`): toggleSneak (przełącznik), smoothControllerMovement (remapToWalkRun:
  chód poniżej połowy wychylenia ×2, dalej bieg z prędkością dopasowaną do chodu; zawsze bieg przy skradaniu,
  w powietrzu i w wodzie) oraz Movement::mSpeedFactor = min(|ruch|, 1) w `mw_actor.move_mult` (port dotąd
  normalizował ruch – analogowa gałka dawała pełną prędkość).
* kolizje obiektów z flagą NC (BulletNifLoader): „NC…” – CollisionType_VisualOnly, „NCC” i pusty RootCollisionNode
  – CameraOnly (kolizja z widocznej geometrii). Dotąd port dawał im zwykłą kolizję – blokowały aktorów i promienie
  (w danych gracza: 452 modele z NC/NCO i 50 z NCC na 7369). Warstwy `MWCoords.LAYER_VISUAL_ONLY` /
  `LAYER_CAMERA_ONLY`; zapytania świata (`MASK_WORLD`: linia wzroku, AI, stawianie aktorów, odpoczynek, nawigacja
  i inne) je pomijają, kamera widzi CameraOnly zawsze, VisualOnly przy ignoreNC.

Test: test_script_settings (53: magazyn i argumenty, zakładka – lista, filtr, renderery, Reset; kamera – maxDistance,
ogniskowa ramienia i walki z przejściem, lewe ramię, podgląd w bezruchu, ignoreNC, move360, slowViewChange,
auto pierwsza osoba przy ścianie, kołysanie głowy; sterowanie – remap, mSpeedFactor, toggleSneak; NC/NCC/pusty
RootCollisionNode i promienie). test_camera: `_tap` czeka na klatki bez pauzy (po śmierci pierwsze klatki mogą być
w pauzie – test był niestabilny także przed zmianą). Na RTX niesprawdzone wizualnie.

### 7.21o Menu sterowane padem – controller menus, część 1 (roadmapa 3.5)

OpenMW 0.51 ([GUI] controller menus = false domyślnie): przyciski pada w trybie GUI trafiają najpierw do
aktywnego okna (WindowBase::onControllerButtonEvent; gdy zwróci false – dotychczasowe mapowanie na klawisze),
spusty L2/R2 przełączają okna trybu (cycleActiveControllerWindow z progami trigger press/release, dźwięk
„Menu Size”), na dole pasek podpowiedzi (ControllerButtonsOverlay: BlackBG 48 j., ikony 24 × 24 #ccb589 α 0,7,
HeaderText, kolejność z openmw_controllerbuttons.layout) z przyciskami, które definiuje okno; okno może wyłączyć
kursor pada (mDisableGamepadCursor), A klika myszą tylko po ruchu kursora gałką.

Port (`mw_controller_menus.gd`, wpięte w `mw_gamepad.gd`): ustawienia `controller_menus`, `controller_trigger_press`,
`controller_trigger_release` (schemat launchera), aktywne okno (okno z przyciskami, pytanie, ilość, zapis/wczytanie,
opcje, wierzchni tryb GUI z indeksem okna, menu główne), pasek z ikonami wg typu pada (PlayStation, Xbox,
Switch Pro, inne – Steam; ikony OpenMW w `ui/omw`), prawa gałka przewija pole okna (mControllerScrollWidget),
okno z przyciskami liczy się jak tryb GUI dla pada (isInteractiveMessageBoxActive). Okna z obsługą jak w C++:
InteractiveMessageBox (fokus od OK/Yes, krzyżak bez zawijania przy dwóch przyciskach, B przy jednym),
ConfirmationDialog, CountDialog (L1/R1 – 1/maksimum, krzyżak ±1), MainMenu (krzyżak = Tab, B/Start – powrót),
WaitDialog (A odpoczynek/czekanie, X do wyleczenia, krzyżak ±1 godz., L1/R1 – 1/24), BookWindow (L1/R1 strony,
A weź, B zamknij), ScrollWindow (krzyżak ±40 j.), LevelupDialog (siatka 3 kolumn, A wybór, X „Done”),
SaveGameDialog (domyślna nazwa zapisu „Day N - dzień miesiąc godz. a.m./p.m.”, Y – następna postać, krzyżak
po liście i między OK/Anuluj), SettingsWindow (L1/R1 zakładki, B – OK). Okno bez obsługi pada (część 2) zachowuje
dotychczasowe sterowanie – w OpenMW wszystkie okna mają obsługę, więc to tymczasowa różnica. Test:
test_controller_menus (62).

### 7.21p Controller menus, część 2a – tryb menu, pojemnik, towarzysz, handel (roadmapa 3.5)

Tryb menu portu to jeden węzeł z kilkoma oknami; dla pada rozbity na okna trybu jak GuiModeState w OpenMW:
GM_Inventory {mapa, ekwipunek, magia, statystyki}, GM_Container {pojemnik, ekwipunek}, GM_Companion {ekwipunek,
towarzysz}, GM_Barter {ekwipunek, kupiec}. Wejście w tryb (pushGuiMode): pojemnik – okno pojemnika, inne –
następne widoczne okno od zapamiętanego (ekwipunek zaczyna od strony ekwipunku; handel i towarzysz – od okna
kupca/towarzysza); wyjście z trybu wyższego przywraca stan aktywności (popGuiMode).

* GM_Inventory: aktywne okno na środku ekranu (ekwipunek do 1600 × 750, magia i statystyki 600 × 750, w granicach
  wysokości bez paska i zakładek), nieaktywne pod dolną krawędzią; InventoryTabsOverlay u góry (MW_Dialog 48 j.,
  L2, #{sMap}/#{sInventory}/#{sMagicMenu}/#{sStats}, R2; klik zakładki – aktywne okno).
* ItemView: fokus komórki z ramką omw_menu_icon_active, krzyżak po kolumnach jak onControllerButton (góra/dół
  w kolumnie z zawinięciem, lewo/prawo o kolumnę, ostatnia kolumna – ostatni przedmiot), przewinięcie, gdy kolumna
  > 3; fokus utrzymany po odświeżeniu siatki.
* ekwipunek: A – użyj/załóż (bez okna ilości), w pojemniku/u towarzysza – przełóż, w handlu – sprzedaj; X – upuść
  (okno ilości #{sDrop}), w pojemniku – weź wszystko, w handlu – oferta; L1/R1 – kategorie; B – wyjście.
* pojemnik: A – weź, X – weź wszystko, R1 – pozbądź się ciała (gdy przycisk widoczny), B – zamknij.
* towarzysz: A – weź, B – zamknij; kupiec: A – kup, X – oferta (okno ilości kwoty: kupno do oferty kupca,
  sprzedaż do złota kupca, potem oferta), L1/R1 – kategorie, B – anuluj.
* magia: lista czarów z fokusem (krzyżak ±1/±10 z zawinięciem jak MWGui::wrap, L1/R1 – pierwszy czar
  poprzedniej/następnej grupy, A – wybór); statystyki: B; mapa: X świat/okolica, Y – wyśrodkowanie, krzyżak
  przesuwa mapę świata o 100 j. (mapa okolicy portu jest zawsze wyśrodkowana na graczu – bez przewijania).

Bez podpowiedzi przedmiotów pada ([GUI] controller tooltips, R3 „Info”) – w części 2b. Test: test_controller_menus
(79; w tym zakładki, układ okien, fokus siatki, kategorie, magia, statystyki, pojemnik). Handel bez testu
automatycznego (wymaga rozmowy z kupcem).

### 7.21q Controller menus, część 2b – rozmowa, dziennik, szybkie klawisze, usługi (roadmapa 3.5)

* DialogueWindow: fokus na liście tematów i „Żegnaj” (indeks = liczba tematów; krzyżak z zawinięciem i pominięciem
  separatora, L1/R1 ±5), A – temat / usługa / „Żegnaj”, B – „Żegnaj” (tylko bez odpowiedzi do wyboru); odpowiedzi
  (mChoices) – po nowym zestawie bez wybranej (−1), krzyżak wybiera (kolor aktywnego łącza), A – jedyna albo
  wybrana; fokus na tym samym temacie po odświeżeniu, na górze przy nowym rozmówcy; prawa gałka przewija historię.
* PersuasionDialog: przyciski dostępnych akcji (łapówki tylko przy złocie), krzyżak z zawinięciem, A, B.
* JournalWindow: w księdze L1/R1 i krzyżak – strony, X – zadania, Y – tematy, B – wstecz/zamknij; w nakładce
  indeks liter 2 × 13 (góra/dół w kolumnie z zawinięciem, lewo/prawo o kolumnę, kolor nagłówka dziennika
  0,6/0/0), listy tematów i zadań (krzyżak z zawinięciem, L1/R1 ±5, przewinięcie od piątej), R3 – wszystkie /
  aktywne zadania, X/Y przełączają listy, B – wstecz.
* QuickKeysMenu: ramka na klawiszu (rzędy po 5: góra/dół – drugi rząd, lewo/prawo z zawinięciem w rzędzie), A –
  przypisanie, B – OK; QuickKeysMenuAssign (4 przyciski z zawinięciem), MagicSelectionDialog (jak SpellView).
* TravelWindow, TrainingWindow, SpellBuyingWindow, MerchantRepair: lista z fokusem (krzyżak z zawinięciem,
  przewinięcie od szóstej pozycji), A – wybór, B – anuluj, bez kursora pada.

Test: test_controller_menus (105).

### 7.21r Controller menus, część 2c – kreator postaci, okna rzemiosła, podpowiedzi pada (roadmapa 3.5)

* Kreator postaci: RaceDialog (krzyżak – rasa, Y – płeć, L1/R1 – włosy/twarz, X – dalej, B – wstecz), BirthDialog,
  PickClassDialog, InfoBoxDialog (wybór sposobu, pytania; bez kursora pada), GenerateClassResultDialog (OK/wstecz
  w poziomie; bez kursora pada), ReviewDialog i CreateClassDialog (przyciski z zawinięciem, X – gotowe),
  SelectSpecialization/Attribute/SkillDialog (umiejętności: selectNextColumn), DescriptionDialog, TextInputDialog.
* AlchemyWindow: ItemView składników aktywny od otwarcia, A – składnik, B – zdjęcie składnika z prawej (bez
  składników – zamknięcie), X – Create, L1/R1 – ilość (nie mniej niż 1), Y – wyczyszczenie filtra albo rozwinięcie
  listy filtrów (krzyżak jak ListBox: zmiana pozycji od razu filtruje, A/Y – wybór, B – bez filtra). Lista portu
  nie jest rozwijana na ekranie (wybrana pozycja widoczna w polu) – rozwinięty PopupMenu Godota przejmowałby
  przyciski pada.
* Repair, Recharge: ItemChargeView (fokus: tekst w kolorze odnośnika i ramka ikony, góra/dół z zawinięciem,
  przewinięcie 55 px na wiersz od czwartego, A – naprawa/ładowanie; po odświeżeniu indeks bez zmian, jak
  layoutWidgets), A bez narzędzia albo Y – wybór narzędzia/kamienia, B – zamknięcie. Okno wyboru narzędzia
  i kamienia na siatce ItemView (jak ItemSelectionDialog OpenMW; dotąd własna siatka bez liczników).
* ItemSelectionDialog (szybkie klawisze, zaklinanie, alchemia, naprawa, ładowanie): okno modalne na wierzchu
  (mCurrentModals.back()), ItemView aktywny przy otwarciu, A – wybór, B – anulowanie, R3.
* EffectEditorBase (SpellCreationDialog: X – kup, B – anuluj; EnchantingDialog: X – kup/stwórz, Y – sposób
  rzucania, L1 – przedmiot, R1 – dusza): kolumna dostępnych efektów (zaznaczenie, krzyżak z zawinięciem,
  przewinięcie od szóstej) i użytych (kolor odnośnika), lewo/prawo – kolumny (w prawo tylko z efektami; prawa
  kolumna chowa podpowiedź), A – dodanie/edycja. Po odświeżeniu efektów zaznaczenie po prawej znika, jak
  w OpenMW (updateEffectsView tworzy przyciski od nowa).
* EditEffectDialog: lista mButtons jak updateBoxes (zasięg, widoczne wartości, Delete przy edycji, OK, Cancel),
  góra/dół z regułami przeskoku OK/Cancel/Delete, lewo/prawo – zasięg, suwaki ±1 albo przejście między
  przyciskami, L1/R1 – minimum/maksimum suwaka, X – OK, B – Cancel; MyGUI::ScrollBar::setScrollPosition poza
  zakresem ustawia 0 (w prawo z końca suwaka – zawinięcie do początku, jak w OpenMW).
* Podpowiedzi pada: [GUI] controller tooltips (nowa opcja launchera, domyślnie wyłączona), R3 przełącza
  (ekwipunek, pojemnik, towarzysz, handel, magia, zakup zaklęć, alchemia, wybór przedmiotu, edytor efektów);
  przy ukrytym kursorze podpowiedź tylko w trybie podpowiedzi pada, w punkcie warpMouseToWidget kontrolki
  z fokusem (port nie przesuwa kursora systemowego); ruch myszy lub lewej gałki chowa podpowiedź, krzyżak ją
  przywraca (restoreControllerTooltips); po zamknięciu wszystkich okien – stan z ustawienia.
* Poprawki: kursor pada dozwolony w ReviewDialog, CreateClassDialog i oknach wyboru atrybutu/umiejętności
  (mDisableGamepadCursor tylko w InfoBoxDialog i GenerateClassResultDialog); zaznaczenie przycisku przywraca
  jego własne kolory (MW_ListLine).

Testy: test_controller_menus (111), nowy test_controller_craft (77). Recharge – ta sama obsługa co Repair, bez
osobnego testu automatycznego (brak zaklętego przedmiotu do ładowania w danych testowych).
Testy Godota z danymi testowymi (80 skryptów z tools/run_tests.sh, 6 równolegle; Xvfb nie był potrzebny – tryb
headless): 80/80, przy czym test_death_anim, test_player_weapon_anim, test_werewolf i test_sound_world (zależne od
tempa klatek) przeszły dopiero w powtórce pojedynczej; pytest konwertera – wszystkie.

### 7.21s Wilkołactwo i wampiryzm poza wyglądem (roadmapa 3.6)

* Odmowy aktywacji gracza-wilkołaka jak klasy OpenMW (FailedAction „sWerewolfRefusal” z losowym dźwiękiem
  Store<Sound>::searchRandom): NPC – WolfNPC*, stworzenie – WolfCreature* (sprawdzane przed śmiercią – wilkołak
  nie przeszukuje zwłok; dotąd port przeszukiwał i grał nieistniejący dźwięk „wolfnpc”), pojemnik –
  WolfContainer*, przedmiot (defaultItemActivate, tylko przy dozwolonym ekwipunku – isAllowed, nie forceHide)
  i książka – WolfItem*, aktywator – WolfActivator*; drzwi bez zmian. Skrypt z OnActivate dalej przejmuje
  aktywację (odmowa dopiero przy „Activate”).
* Npc::getName: NPC-wilkołak to „sWerewolfPopup” (podpowiedź, tytuł okna przeszukania); przy pełnej pomocy
  podpowiedź „sWerewolfPopup (imię)”.
* Npc::getEncumbrance: wilkołak – 0 (gracz i NPC); Npc::getMaxSpeed: bieg (bez skradania) bez dobytej broni ani
  czaru × fWereWolfRunMult – także pływanie biegiem i lewitacja; NPC – broń dobyta w walce.
* Npc::getSoundIdFromSndGen: biegnący wilkołak bez broni nie ma kroków (gra pętla WolfRun).
* HUD::unsetSelectedWeapon: ikona walki wręcz wilkołaka icons\k\tx_werewolf_hand.dds.
* ShowRestMenu z łóżkiem (obiekt skryptu albo jawne odwołanie) – MechanicsManager::sleepInBed: wilkołak
  (sWerewolfRefusal), wrogowie (sNotifyMessage2), cudze łóżko (isAllowedToUse: aktywator ze skryptem „Bed…”
  i nazwą; własność jak przy kradzieży) – przestępstwo OT_SleepingInOwnedBed (grzywna i reakcje jak wtargnięcie,
  bez okrzyku „intruder”), zgłoszone – sNotifyMessage64 i bez okna; WaitDialog::setPtr z łóżkiem – odpoczynek
  także w powietrzu i zawsze sen (także w komórce NoSleep). Dotąd ShowRestMenu otwierało zwykłe okno.
* NpcAnimation::setVampire: AddSpell/RemoveSpell zmieniające wampiryzm żywego NPC (nie wilkołaka) przebudowują
  jego wygląd (głowa wampira); stan zapamiętany przy złożeniu aktora.

Test: test_werewolf_rules (23). Rozmowy wilkołaka (brak rozmowy z NPC, filtry Werewolf/PcWerewolfKills),
przemiana, statystyki i wiedza świadków były już zgodne (test_mwscript_functions, test_werewolf).
Testy Godota z danymi testowymi (81 skryptów, 6 równolegle, headless): 81/81, przy czym test_death_anim,
test_knockdown, test_ai_cast, test_sound_world (tempo klatek) i test_werewolf_rules (stan pływania z poprzedniej
klatki – test poprawiony) przeszły w powtórce pojedynczej.

### 7.21t Zamknięcie etapu – porównanie AI z OpenMW na prawdziwych danych, zasięg przetwarzania aktorów (sekcja 4)

Strona portu porównania AI (`tools/ai_compare.gd`) działa teraz także jako scena `tools/ai_compare.tscn`
z argumentami z override.cfg ([mwgodot] cli/request, cli/out, cli/data, …) – uruchomiona przez MCP Godota na
RTX użytkownika (headless, bez okna) na danych z `MorrowindGoDot/base`, ten sam scenariusz co przebieg OpenMW 0.51
z 2026-11-30 (Seyda Neen, gracz −12500, −73500, 300; 3 s ustalenia, 30 s próbek co 1 s), porównanie
`openmw_mcp.aicmp` (tylko liczby; pliki tymczasowe usunięte).

Wynik przed poprawką: pakiety 26/27, ruch zgodny 15/27 – w OpenMW żaden aktor dalej niż ok. 7200 j. od gracza się
nie ruszył (25 aktorów), w porcie ruszało się 23 z 25. Przyczyna: Actors::update – AI tylko w [Game] actors
processing range (7168 j.), poza nim AiSequence::execute(outOfRange) wykonuje wyłącznie pakiety alwaysActive
(AiTravel); w części ruchu aktor poza zasięgiem (bez aktywnego AiTravel) jest nieaktywny (setActorActive(false) –
bez fizyki, CharacterController bez aktualizacji), a updateVisibility ukrywa go (maska węzła 0) i od 90 %
zasięgu wygasza (setVisibility). Port tego nie miał.

Poprawka: `mw_ai.update_actor` – zasięg z ustawień, poza nim AI zatrzymane poza AiTravel (bez powitań, kwestii
bezczynności i angażowania walki), aktor nieaktywny przez PROCESS_MODE_DISABLED (CollisionObject3D poza
symulacją, animacje stoją), model ukryty; w zasięgu – przezroczystość z odległości (od 90 % do 100 % zasięgu)
i z efektów jak CharacterController::setVisibility (Niewidzialność: NPC 0,05, gracz 0,25; Kameleon × clamp(1 −
k/100, 0,25, 0,75)) przez GeometryInstance3D.transparency, ze światłem niesionym przez aktora osłabionym tak samo
(setActorFade). Dotąd Niewidzialność i Kameleon nie zmieniały wyglądu.

| Przebieg (port) | Pakiety | Ruch zgodny | Aktorzy > 7168 j. w ruchu |
|---|---|---|---|
| przed poprawką, bez skryptów | 26/27 | 15/27 | 23 z 25 |
| po poprawce, bez skryptów | 26/27 | 26/27 | 0 z 19 |
| po poprawce, ze skryptami (jak OpenMW) | 29/29 | 28/29 | 0 z 24 |

Pozostałe różnice: bez skryptów „chargen dock guard” nie ma AiTravel nadawanego skryptem (ze skryptami zgodny);
ze skryptami Fargoth (wędrówka 512 j.) w porcie przez 30 s stał – losowy wybór bezczynności (w poprzednich
przebiegach portu szedł). Test: test_processing_range (12).

Przy pełnym przebiegu `tools/run_tests.sh` wyszło, że osiem nowych testów etapu (test_wander_start,
test_set_angle, test_los, test_script_settings, test_controller_menus, test_controller_craft, test_werewolf_rules,
test_processing_range) nie wypisywało wiersza RESULT, którego skrypt szuka przy `set -o pipefail` – przebieg
zatrzymywał się na pierwszym z nich mimo braku błędów. Dopisane.

**Pełny `tools/run_tests.sh` (chmura, headless; zrzuty w Xvfb + lavapipe):** wszystkie kroki zaliczone – pytest
konwertera, launcher Qt, konwersja danych syntetycznych, wszystkie testy Godota (104 skrypty) i testy z renderowaniem
(zrzuty, test_loading_render, render_first_person, render_sunglare, render_ripples, test_water_coplanar,
test_moons_render). Przebieg w dwóch częściach: pierwsza zatrzymała się na test_processing_range (sprawdzenie
zanikania liczyło oczekiwaną widoczność z odległości sprzed opadania gracza – test poprawiony: gracz bez grawitacji,
oczekiwanie z bieżącej odległości), druga – od tego testu do końca skryptu. Pominięte jak dotąd: walidator glTF
(brak node gltf-validator) i test_gdextension (biblioteka natywna niezbudowana w chmurze). Testy na RTX 5090 –
po stronie użytkownika.

### 7.21u Porównanie nokautu z OpenMW (roadmapa 1.2, sekcja 4)

Nowy scenariusz modułu MCP-openMW: `lua/scripts/rlf_knock` (skrypt globalny i aktora) z `openmw_mcp/knockcmp.py`,
uruchamiany bez restartu serwera MCP (żądanie `Raporty/mcp/knock/pending/request.json` + `openmw_record_compare_start`,
jak porównania AI i pływania); strona portu `godot/tools/knock_compare.gd` / `.tscn` (MCP Godota na RTX, headless).
Gracz w Seyda Neen (−12500, −73500, 300), po 3 s kondycja „indrele rathryon” ustawiona na −20 (CharacterController:
nokaut przy kondycji < 0), co 0,1 s przez 20 s: aktywna grupa dolnej części ciała i tułowia, kondycja.

| | OpenMW 0.51 | port |
|---|---|---|
| nokaut (grupa knockout) | tak, od 0,01 s | tak, od 0,11 s (pierwsza klatka po ustawieniu) |
| kondycja ≥ 0 | 6,16 s | 6,10 s |
| koniec grupy knockout (wstanie dograne) | 7,81 s | 7,77 s |
| czas nokautu | 7,80 s | 7,67 s |
| odnowa kondycji | 3,301 j./s | 3,299 j./s |

Zgodne. Po wstaniu OpenMW zgłasza grupę ruchu (idle/walkforward – wędrówka wraca), port – pustą: grupy podstawowe
(ruch, bezczynność) gra w porcie sam AnimationPlayer, poza warstwami `mw_anim_layers` – tego scenariusz portu nie
widzi. Dziennik OpenMW dzieli wiersze dłuższe niż ok. 4 KB, wstawiając znacznik czasu i gubiąc znak na granicy –
próbki wypisywane po 20 w wierszu (pierwszy przebieg odczytany po ręcznej poprawce, drugi już bez niej).
Testy modułu: test_knockcmp (3).

Punkty 3.2–3.6 nie mają porównania automatycznego: API Lua OpenMW 0.51 nie udostępnia wykrycia (GetLOS/
GetDetected), wykonania MWScript (SetAngle), przemiany w wilkołaka ani wejścia pada w menu; ustawienia skryptów
kamery są w OpenMW skryptami Lua – port je przeniósł, porównanie byłoby tylko obrazem.

### 7.21v Okno mapy: przeciąganie, przybliżanie, skala mapy świata (MapWindow)

Ostatnia znana różnica okna mapy wobec OpenMW 0.51 (pozostała po 3.5 – krzyżak nie miał czego przesuwać):
* MapWindow::onDragStart/onMouseDrag: lewym przyciskiem przesuwa się widok mapy okolicy (także znad znaczników)
  i mapy świata; MapWindow::shiftMap – krzyżak pada o 100 (w górę – widok wyżej), pasek „Move” zawsze, gdy
  przybliżanie wyłączone.
* LocalMapBase::setPlayerPos → centerView: przesunięcie znika, gdy gracz się poruszy; przycisk Center (Y) wraca
  na gracza także na mapie okolicy.
* resizeGlobalMap: mapa świata w skali obrazu × mGlobalMapZoom (domyślnie 1, 18 px na komórkę) – port dopasowywał
  ją do okna.
* [Map] allow zooming (nowa opcja launchera, domyślnie wyłączona jak w OpenMW): kółko × 1,08 wokół kursora
  (zoomOnCursor); mapa okolicy od max(18 × 4 / 512, widok / (512 × 3)) do 4 – poniżej przełącza na mapę świata
  ×4, mapa świata od dopasowania do 4 – powyżej przełącza na mapę okolicy. Dotąd kółko przybliżało mapę świata
  zawsze (×1,25 / ×0,8). Bez rozszerzania zasięgu mapy okolicy przy dalekim terenie (getLocalViewingDistance).

Test: test_map (31, nowe sprawdzenia przeciągania, centerView, przybliżania i skali).

### 7.21w Kręgi na wodzie bez shadera (roadmapa 2.2, reszta)

Woda bez shadera ([Water] shader = false) nie miała kręgów – RippleSimulation OpenMW 0.51 bez RipplesSurface
rysuje je cząsteczkami: `mw_ripple_particles.gd` – płaskie cząsteczki na wysokości wody, tekstura
textures/water/<Water_RippleTexture>NN.dds przełączana co 0,3 / Water_RippleFrameCount s (FlipController, czas
klatek), rozmiar 15 → 180 j. i alfa 0,7 → 0 przez Water_RippleLifetime, obrót Water_RippleRotSpeed z losowego
kąta, najwyżej Water_MaxNumberRipples (ponad – najstarsza użyta ponownie), bez zapisu głębi, oświetlenie
otoczenia i rozproszone (materiał ambient 1, diffuse = kolor cząsteczki). Emitery jak RippleSimulation::update:
aktor w wodzie i nie całkiem zanurzony albo chodzący po wodzie – krąg co 1,5 s albo po przesunięciu o ponad 10 j.
(poza wodą licznik się zeruje); trafienie pocisku w wodę – Water::emitRipple (tylko do 20 j. od wody), obie
odmiany wody przez `emit_water_ripple`. Przy zatrzymanym świecie kręgi stoją (Water::update(dt, paused)).

Test: test_ripples (30, nowe sprawdzenia cząsteczek i przełączenia na wodę bez shadera).

### 7.21x Optymalizacja – pomiary na RTX 5090 i pierwsze poprawki

Pomiar na danych użytkownika (Seyda Neen, 9 komórek, ~40 aktorów, skrypty włączone, 1920×1080, okno Wayland).
Narzędzia diagnostyczne (tylko z `--perf=1`, w zwykłej grze nieaktywne):

* `--perf-tree=1` – `mw_perf_probe.gd`: węzły-sondy wstawione w kolejności drzewa mierzą przebieg _process
  poddrzew (skrypty, miksery animacji, cząsteczki), a sygnały RenderingServer – fazy klatki poza nim
  (po przebiegu, rysowanie CPU, między klatkami: fizyka, wejście, synchronizacja); raport MWGODOT_PERF_TREE;
* MWGODOT_PERF_SCR – czas wykonania na skrypt MWScript; osobne części torches / water / sound / map.

Wniosek z pomiaru: `process_ms` z monitora Godota to **największa klatka w ostatniej sekundzie** (z rysowaniem
i synchronizacją), nie średnia – stąd pozorne „niezmierzone 12–15 ms”. Średnia klatka ≈ 14,5 ms: przebieg
węzłów ~10 ms (main._process ~7 ms), rysowanie CPU ~4 ms, reszta ~1,3 ms; GPU ~0,5 ms. Gra jest ograniczona
przez CPU (GDScript), miksery animacji kosztują łącznie ~0,25 ms.

Poprawki (bez zmiany zachowania):

* `MWAi.actor_nodes()` i nowe `actor_refs()` – lista aktorów zapamiętana i przeliczana tylko przy zmianie
  zestawu komórek lub liczby dzieci Refs (wcześniej każde z ~6 wywołań na klatkę – AI, dźwięk walki, odgłosy
  animacji, kręgi na wodzie, przestępstwa, magia – przeglądało tysiące odniesień); kolejność jak przy pełnym
  przeglądzie, Disable sprawdzane przy każdym wywołaniu;
* predictAndAvoidCollisions – najpierw tani test odległości, potem obrót wektora;
* AI aktora – jeden opis walczącego na klatkę (żywy, paraliż).

Wynik na RTX (ten sam punkt): przebieg węzłów 10,5 → 8,4 ms, main._process 7,3 → 5,8 ms
(sound.fighting 0,6 → 0,15, anim_sounds 0,3 → 0,07, magia – przegląd 0,3 → 0,1, unikanie zderzeń 0,85 → 0,45,
środowisko 0,6 → 0,4 ms); ~62 → ~70 FPS. Pozostałe największe koszty: AI ~1,9 ms, MWScript ~1,5 ms
(interpreter drzewa składni – kilkanaście µs na uruchomienie skryptu), magia ~1 ms, rysowanie CPU ~4 ms
(~5500 wywołań rysowania), eksperymentalny mod first-fish ~1,1 ms (poza zakresem – mody nie są testowane).

### 7.21y Optymalizacja – profiler funkcji i druga tura poprawek

Nowe narzędzie: `godot/tools/profile_server.gd` – minimalny serwer zdalnego debugera Godota. Gra uruchomiona
z `--remote-debug tcp://127.0.0.1:PORT` łączy się z nim, serwer włącza profiler „servers” i wypisuje czasy
funkcji GDScript (wywołania, czas własny i całkowity na klatkę); przerwania przy błędach skryptów wznawia od razu.
Profil na prawdziwych danych zrobiony lokalnie u użytkownika (Godot bez okna w maszynie Cowork – dane nie
opuszczają komputera). Uwaga: czas własny funkcji rekurencyjnych (`_eval`, `_exec` interpretera MWScript)
profiler zawyża – do interpretera służy pomiar `tests/bench_mwscript.gd` (µs na uruchomienie skryptu).

Poprawki (bez zmiany zachowania):

* `MWTerrain.height_at` – wysokości komórki dekodowane z base64 raz i zapamiętane (wcześniej ~190 µs na każde
  wywołanie); edycja terenu usuwa zapamiętaną kopię;
* `MWWorldDB.find_cell` – indeks klucz → wpis zamiast przeglądu listy wszystkich komórek;
* `main.base_ref` – indeks sid → referencja dla każdej wczytanej komórki;
* kamera (`_refresh_exclude`, co 0,5 s) – wykluczenia z listy aktorów AI zamiast `find_children` po całej
  scenie (~26 tys. węzłów; skoki do ~9 ms w widoku z trzeciej osoby);
* MWScript – rozpoznanie nazwy zmiennej (lokalna / globalna) zapamiętane dla pary skrypt–nazwa, rozbiór nazw
  funkcji statystyk (Get/Set/Mod…) i flaga „zmienia efekty” zapamiętane dla nazwy funkcji.

Wynik na RTX 5090 (Seyda Neen, ten sam punkt, okno aktywne): przebieg węzłów 8,4 → 6,3 ms, ~70 → ~90 FPS.
Teraz największa część klatki to rysowanie po stronie CPU (~4,5 ms, ~5500 wywołań rysowania razem z kaskadami
cieni), dalej AI ~1,5 ms, MWScript ~1,35 ms, magia ~1 ms.

### 7.21z Small feature culling i podział wywołań rysowania

Raport `--perf=1` ma teraz `render_info`: obiekty / wywołania rysowania / prymitywy osobno dla przebiegu
widocznego, cieni i odbicia wody. W Seyda Neen na RTX 5090: widoczny ~2800 obiektów / ~2000 wywołań, cienie
(4 kaskady przy „medium”) ~1550, odbicie wody ~1900 (512 px). Rysowanie CPU (~4,5 ms) to więc w ~⅓ odbicie.

Brakująca funkcja OpenMW: `[Camera] small feature culling` (domyślnie włączone, 2 px) – obiekt, którego sfera
otaczająca ma na ekranie promień poniżej progu, nie jest rysowany (osg::CullStack). `mw_small_feature_cull.gd`:
siatki statyczne odniesień komórek dostają `visibility_range_end = r · (H/2) / (P · tan(fovy/2))`, liczone dla
rogu ekranu (Godot mierzy odległość euklidesową, OSG głębokość – port nie ukrywa niczego, co OpenMW rysuje);
przeliczane przy zmianie rozdzielczości, pola widzenia i ustawień. Nowe ustawienia: `small_feature_culling`,
`small_feature_culling_pixel_size` (launcher). Na zewnątrz w Seyda Neen zysk jest znikomy (drobne przedmioty są
głównie we wnętrzach, a w mieście obiekty są blisko). Ograniczenie: OpenMW stosuje w odbiciu i załamaniu wody
osobny próg `[Water] small feature culling pixel size` (20 px przy 512 px – w odbiciu znika większość dalekich
obiektów); w Godot zasięg widoczności jest wspólny dla wszystkich kamer, więc odbicie używa progu kamery głównej
(rysuje więcej niż OpenMW). Dokładne odwzorowanie wymagałoby osobnego odrzucania dla kamery odbicia (np. w
rozszerzeniu natywnym).

### 7.22 Pozostałe punkty etapu (do wykonania)

Mody – zgodnie z poleceniem nie testowane (kolejność: najpierw klasyczne GUI).

## 8. Commity (lokalne, bez push)

* Etap 10 cz. 1: stos trybów GUI jak WindowManager OpenMW 0.51
* Etap 10 cz. 2: stworzenia wodne i latające jak MovementSolver OpenMW
* Etap 10 cz. 3: interfejs po angielsku (GMST → l10n → zapas angielski)
* Etap 10 cz. 4: launcher – pełne tłumaczenie PL/EN i zmiana języka bez restartu
* Etap 10 cz. 5: przejścia między komórkami jak OpenMW – zaciemnienie, gotowość pierwszej klatki
* Etap 10 cz. 6: stworzenia – kształt z „Bounding Box” i adjustPosition (weryfikacja na prawdziwych danych)
* Etap 10 cz. 7: okno ilości (CountDialog)
* Etap 10 cz. 8: szybkie klawisze i wybór magii
* Etap 10 cz. 9: podpowiedzi w układzie OpenMW (przedmioty, czary)
* Etap 10: naprawa – ruch po wczytaniu zapisu z menu i MenuMode skryptów
* Etap 10 cz. 10: podpowiedzi układów (Layout) i ikon efektów
* Etap 10 cz. 11: więzienie i towarzysz
* Etap 10 cz. 12: konsola (MWScript)
* Etap 10 cz. 13: notatki na mapie (EditNoteDialog, CustomMarker)
* Etap 10 cz. 14: okno opcji jak SettingsWindow, przypisania klawiszy, autozapis
* Etap 10 cz. 15: nawigacja klawiaturą w oknach (KeyboardNavigation)
* Etap 10 cz. 16: pad (ControllerManager)
* Etap 10 cz. 17: porównania nowych okien z OpenMW 720p/1440p/2160p i poprawki układów
* Etap 10 cz. 18: teksty silnika z GMST, zakładka Language, przełącznik pada w Controls
* Etap 10 cz. 19: dodatki (Tribunal, Bloodmoon) – znaczniki drzwi, skala mapy, MW_ScrollView, ClassChoiceDialog
* Etap 10 cz. 20: naprawa – samoczynny obrót kamery (pad tylko z kontrolera gry), diagnostyka źródeł obrotu
* Etap 10 P0: wczytywanie zapisu bez niekompletnych klatek (cz. 21)
* Etap 10 cz. 22: GUI 21:9 (3440 × 1440) – ramki okien, HUD 0.51, księgi, podpowiedź obiektu
* Etap 10 cz. 23: DragAndDrop jak OpenMW, przyciski AutoSizedButton, raport audytu
* Etap 10: raport – 3440 × 1440 dla awansu, alchemii, zaklinania, naprawy; pełny zestaw 68/68
* Etap 10 cz. 24: diagnostyka wczytania na sprzęcie użytkownika (--load-diag)
* Etap 10 cz. 25: ekran ładowania rysowany przez RenderingServer, towar kupca jak TradeWindow OpenMW
* Etap 10 cz. 26: akcje sterowania OpenMW 0.51 (AlwaysRun, AutoMove, Cycle, Screenshot, domyślne klawisze)
* Etap 10 cz. 27: konsola i ustawienia – kategorie, przełączniki, anizotropia, opcje wody; diagnostyka trybów okna
* Etap 10 cz. 28: listy poziomowane, przełączniki debugowe, BetaComment, TestCells/TestModels, światła, l10n 0.51
* Etap 10 cz. 29: ekran ładowania przy zmianie rozmiaru okna, diagnostyka wczytania w trakcie gry
* Etap 10: diagnostyka przejścia między komórkami (--diag-travel)
* Etap 10 cz. 30: okno od razu w trybie z ustawień (launcher: --fullscreen / --resolution)
* Etap 10: raport – przyczyna różnic listy kupca (listy poziomowane, cz. 31)
* Etap 10 cz. 31: przedmioty przywołane poza towarem kupca (Flag_Bound)
* Etap 10: raport – lista kupca, porównanie dwóch przebiegów OpenMW (losowanie list poziomowanych)
* Etap 10 cz. 32: stosy przedmiotów jak ItemStack OpenMW (skrypt, założony egzemplarz, stan z referencji)
* Etap 10 cz. 33: pasek zdrowia wroga, kursory gry, krawędzie okien, upuszczanie i podnoszenie w trybie GUI, kradzież kieszonkowa
* Etap 10: diagnostyka głosów NPC i paska wroga (--voice-diag)
* Etap 10 cz. 34: zasięg głosów i dźwięków 3D, głośność rekordów jak OpenMW
* Etap 10: diagnostyka sterowania po wczytaniu (--diag-move), test wczytania przez interfejs
* Etap 10 cz. 35: po wczytaniu z menu kursor przechwycony, bez pauzy (updateVisible)
* Etap 10: pliki .uid nowych skryptów
* Etap 10 cz. 36: napisy kwestii jak OpenMW (domyślnie wyłączone, messageBox)
* Etap 10 cz. 37: kamera trzeciej osoby, podgląd, vanity, zoom, postać gracza i kamera śmierci jak OpenMW 0.51
* Etap 10: pętle animacji ruchu loop start → loop stop, skok postaci tylko w powietrzu
* Etap 10 cz. 38: odbicia wody jak OpenMW (kamera odbicia, reflection detail, rtt size)
* Etap 10: migotanie kałuż – woda wygrywa test głębokości z terenem w tej samej płaszczyźnie
* Etap 10: OnDeath, czyszczenie czarów i licznik śmierci dopiero po końcu animacji śmierci (jak Actors::notifyDied)
* Etap 10 cz. 39: księżyce Masser i Secunda jak OpenMW (MoonModel, Moon, paintMoon), GetMasserPhase/GetSecundaPhase, TurnMoonRed/White
* Etap 10: MCP – autoryzacja XWayland dla silników, polecenia konsoli i ustawienia portu w ujęciach porównawczych
* Etap 10: chmury i księżyce w przestrzeni gamma (porównanie nieba nocnego z OpenMW)
* Etap 10: powalenie i nokaut z animacjami knockdown/knockout (refreshHitRecoilAnims)
* Etap 10: warstwy animacji aktorów jak MWRender::Animation (grupy kości, priorytety, klucze tekstowe) – roadmapa 1.3
* Konwerter: grupy animacji bez kluczy start/stop (broń, czary) zachowane; kf2anim-0.2.0
* Etap 10: animacje broni gracza jak updateWeaponState (dobycie, zamach, trafienie na kluczu, follow, schowanie) – roadmapa 1.4
* Etap 10: animacje broni NPC w walce (AiCombat startAttackIfReady/updateAttack), diagnostyka --weapon-diag
* Etap 10: model broni w dłoni (CarriedRight na Weapon Bone, showWeapons na equip attach / unequip detach)
* Etap 10: woda w świecie zewnętrznym na −1 j. jak MWWorld::Cell (koniec „kałuż” w terenie na wysokości 0)
* Etap 10 (roadmapa 1.5): rzucanie czarów z animacją spellcast (gracz i NPC), rzut na kluczu „<zasięg> release”
* Etap 10 (roadmapa 1.6): widok pierwszej osoby – ręce i broń (NpcAnimation VM_FirstPerson)
* Etap 10 (roadmapa 1.8): opady jak SkyManager – deszcz, efekty pogody
* Zrzut: stan opadów w MWGODOT_PRECIP (porównania MCP)
* Etap 10 (roadmapa 1.8): błyskawice i grzmoty burzy (Weather::calculateThunder)
* Etap 10 (roadmapa 1.7): efekty wizualne czarów (Casting/Hit/Area/Bolt Visual, VFX_Hands) i ich dźwięki
* Etap 10 (roadmapa 1.7): poświata zaklętych przedmiotów (addEnchantedGlow, addSpellCastGlow)
* Etap 10 (roadmapa 1.7): efekty przywołań, pułapki dusz i odbicia czaru
* Etap 10 (roadmapa 1.4): blok tarczą jak blockMeleeAttack (NPC, kąt, animacja shield)
* Etap 10 (roadmapa 1.4): odrzut po trafieniu (setHitRecovery, animacje hit1–hit5)
* Etap 10 (roadmapa 1.4): strzały NPC z animacją i ataki stworzeń (attackN)
* Etap 10 (roadmapa 1.4): stworzenia dwunożne – animacje xbase_anim, broń i tarcza, animacje broni jak NPC
* Etap 10 (roadmapa 1.4): tarcza i pochodnia ukryte przy broni dwuręcznej (showCarriedLeft)
* Etap 10 (roadmapa 1.5): Cast/ExplodeSpell aktorów jak AiCast (animacja, rzut skryptowy)
* Etap 10 (roadmapa 1.6): pierwsza osoba – osobne pole widzenia i ręce przed ścianami (DepthClear)
* MCP: porównanie pływania z OpenMW (swimcmp, rlf_swim, swim_compare.gd / --swim-compare)
* Etap 10 (roadmapa 1.1): pływanie i ruch jak CharacterController (obrót w miejscu, ruch w bok, ruch z animacji, skala rasy)
* Etap 10 (roadmapa 2.1): błysk i odblask słońca z zasłanianiem, tarcza słońca w rozmiarze i przezroczystości OpenMW
* Etap 10 (roadmapa 2.2): kręgi na wodzie (aktorzy, pociski, deszcz), opcja Rain Ripple Detail, dźwięki lądowania
* Etap 10 (roadmapa 2.3): odbicie wody bez cieni słońca i bez siatek całkiem pod wodą
* Wydajność: --perf z podziałem AI, magii i silnika; wyniki statystyk, mapy efektów i ekwipunku NPC zapamiętane z pełnym kluczem wejść; unieważnianie mapy efektów po funkcjach skryptu; dialogi wczytane przy starcie

Pełny zestaw tools/run_tests.sh: 79/79 po cz. 37 (nowy test_camera – kamera sterowana w teście stałym krokiem
1/60 s, bo pierwszy przebieg pod obciążeniem Xvfb dał wynik zależny od tempa klatek; test_settings – celownik ukryty
w trybie GUI jak Camera::update, oczekiwanie poprawione do zachowania OpenMW, test powtórzony osobno, potem
test_anim_sounds i test_loading_render; Xvfb + lavapipe); 78/78 po cz. 36 (nowe test_audio_ranges, test_load_ui; Xvfb + lavapipe); 76/76 po cz. 33 (nowe test_enemy_health, test_cursor_drop, test_pickpocket; Xvfb + lavapipe); 73/73 po cz. 32 (z nowym test_item_stacks; Xvfb + lavapipe); 72/72 po cz. 30 (Xvfb + lavapipe, pytest z test_game_command_window_args); 72/72 po cz. 28 (test_language wykrył polski komunikat błędu w nowym kodzie – poprawiony, testy od test_language powtórzone); 72/72 po cz. 27 (nowe test_player_controls i test_console_toggles; test_loading_render powtórzony osobno po zniknięciu serwera Xvfb w trakcie przebiegu – środowisko, nie test); 70/70 po cz. 25 (nowe test_trade_sources i test_loading_render; Xvfb + lavapipe); 68/68 po cz. 21–23 (z nowym test_load_reveal; test_count_dialog, test_trade, test_map_notes, test_load_reveal powtórzone na końcowym kodzie cz. 23); 67/67 po cz. 20; 66/66 po cz. 19 (38 w przebiegu, test_progress poprawiony i 28 kolejnych po poprawce); 66/66 po cz. 18; 66/66 po cz. 17; 66/66 po cz. 16; 65/65 po cz. 15; 64/64 po cz. 14; 64/64 po cz. 13; 63/63 po cz. 12; 62/62 po cz. 11; 61/61 po naprawie (po cz. 8: 59/59 (test_menu_mode poprawiony – upuszczenie stosu przez okno ilości)).

## 9. Zalecana kolejność dalszych prac

1. Potwierdzenie przez użytkownika z launchera: ekran ładowania, przejścia okno ↔ pełny ekran, wyśrodkowanie okna,
2. (zamknięte w cz. 31: różnice listy kupca u Arrille wynikają z losowania list poziomowanych w pojemnikach kupca).
Mody – dopiero po zamknięciu klasycznego GUI.

## 10. Stabilizacja, testy regresji i zgodność z OpenMW 0.51 (2026-12-08)

Punkt odniesienia: `9eb1091e8c` (GitHub). Bez nowych podsystemów; zmiany tylko tam, gdzie wykryto niezgodność
albo błąd testu. Commity lokalne (bez push): `Etap 10 (stabilizacja): narzędzia audytu testów…`,
`Etap 10: pociski trafiają kształt kolizji aktora; projectileHit i Npc::hit jak OpenMW`.

### 10.1 Audyt testów (`tools/run_tests.sh`, chmura: Xvfb + lavapipe)

Przebiegi pełnego zestawu (pytest konwertera, launcher Qt, import, 105 testów Godota z renderowaniem; pominięte
tylko walidator glTF – brak `gltf-validator` – i GDExtension – biblioteka niezbudowana w chmurze):

| Przebieg | Kod | Wynik |
|---|---|---|
| 1 | `add13ac` (= `9eb1091e8c`) + nieaktywna zmiana pomiaru | **zaliczony** – 105/105 Godot, pytest, launcher (2572 s testów Godota) |
| 2 | `add13ac` + `--keep-going` w run_tests.sh | **zaliczony** – 105/105 (2752 s) |
| 3 | jw. | **niezaliczony** – pytest `test_lock_prevents_parallel_runs` (błąd testu, niżej); dalsze kroki nie ruszyły (pytest przerywa przebieg) |
| 3b | jw. | **przerwany przeze mnie** przy `test_combat` (zakończyłem procesy Godota poleceniem obejmującym też ten przebieg) – bez wyniku, nie jest to niezaliczenie testu |
| F1, F2, F3 | końcowy kod (`dfe00d3`, bez zmian między przebiegami) | **wszystkie zaliczone** – po 105/105 testów Godota (3222 sprawdzenia w każdym), pytest, launcher; 2760 / 2669 / 2673 s testów Godota |

Żaden test nie przeszedł dopiero po ponowieniu; ponowień i zmian limitów czasu nie było. Błędy testów (nie silnika):

| Test | Przyczyna | Poprawka |
|---|---|---|
| `test_resilience::test_lock_prevents_parallel_runs` (1 z 3 przebiegów) | wyścig: test czytał `/proc/<pid>/cmdline` zaraz po `Popen`; w 71 z 300 prób cmdline był jeszcze pusty | czeka, aż cmdline zawiera `mwconv` (≤ 2 s) – nie dłuższy limit, tylko warunek gotowości |
| `probe_newgame` (dane gracza) – strażnik przy łodzi | odczyt chwilowej wartości zmiennej skryptu zależał od tempa klatek | sprawdzenie kolejności stanów 30 → 57 → −1 (jak skrypt) |
| `probe_newgame` z `--fixed-fps 60` | czas głosu (SayDone) płynie w czasie rzeczywistym, gra w stałym kroku – artefakt środowiska | sonda uruchamiana w czasie rzeczywistym (15/15) |
| stage8 „walka (Fight 100)” | NPC (Processus Vitellius) rzuca czary bez obrażeń – założenie testu nieaktualne od animacji czarów | atak = cios albo rzucenie czaru |
| stage7 „trafienie bronią” | umiejętność 5 wobec uniku NPC → szansa 0 (zgodnie z getHitChance) | umiejętność 100 na czas testu |
| stage9 | okno książki (karta statystyk) i pojemnik w MenuMode z etapu 10; cel „kill” liczył śmierć przed końcem animacji (OpenMW: Result_DeathAnimJustFinished) | obsługa okien, czekanie na koniec animacji |

Otwarte (P2): stage8 „napaść przy strażniku” – 1 z 4 przebiegów strażnik nie zaczął rozmowy w 25 s (pozostałe ~1,2 s);
dodane śledzenie co sekundę, w kolejnych przebiegach się nie powtórzyło – przyczyna nieznana.

### 10.2 Scenariusze na prawdziwych danych (RTX 5090 użytkownika, Godot przez `tools/probe_runner.tscn`)

| Scenariusz | Wynik | Log | Porównanie z OpenMW |
|---|---|---|---|
| Nowa gra, kreator, statek, urząd celny (`probe_newgame`) | 15/15 (148 s) | `.mwgodot-etap10-logi/runs` (lokalnie, poza repozytorium) | wcześniejsze etapy (zrzuty, Xvfb); w tym etapie nie |
| Kreator → Balmora, zapis; nowy proces: wczytanie → Caius, Gildia Wojowników, szczury (walka wręcz), odpoczynek (stage9 A+B) | zaliczone; dziennik A1_1 = 18, FG_RatHunt = 105 | jw. | nie |
| Szybki zapis/odczyt, rotacja quicksave, zapis zabroniony przy oknie, menu w grze (pauza, Return), Nowa gra z menu w trakcie gry, wczytanie po nowej grze, powrót do menu bez gry i wczytanie (sonda `probe_quicksave`) | 12/12 ×2 (Gildia Wojowników), 12/12 (dom Caiusa); pierwszy przebieg 11/12 – błąd sondy (liczyła kopię `.bak` zapisu atomowego jako slot) | jw. | nie (scenariusz zapisu nie ma odpowiednika MCP) |
| Seyda Neen (stage8): ruch NPC 38–42 aktorów, powitanie, napaść (grzywna 40, rozmowa strażnika ~1 s), Fight 100, zmiana komórki i powrót, zapis/odczyt | 4 przebiegi: 2 pełne, 1 błąd testu (walka), 1 flaky (napaść, 10.1) | jw. | **tak** – AI 30 s z przestępstwem (niżej) |
| Arrille's Tradehouse (stage8 `--cell`): kradzież na oczach właściciela (grzywna = wartość 1, alarm 90, świadkowie), powitanie 0,29 s, Fight 100 (atak po 0,88 s), zmiana komórki, zapis/odczyt | 7/7 | jw. | nie |
| Gildia Magów w Balmorze (stage7): usługi, zakup i rzucanie czarów, trening, handel, cios bronią, śmierć i łup, mikstura, awans, zapis/odczyt | zaliczone (po poprawce testu) | jw. | częściowo – mechanika (mechanics_compare, niżej) |
| Łuk, czar na cel, czar dotykowy (sonda `probe_ranged`, szczur postawiony PlaceAtPC w Seyda Neen) | przed poprawką: 0–1 z 3 strzał z obrażeniami; po: każda strzała w żywy cel trafia (2/2, szczur 23 PŻ ginie), fireball 5,9–6,2, Fire Bite 11,6–18,9 | jw. | nie – brak scenariusza MCP dla strzelania |
| Wilkołak (sonda na danych) | 9/10 – jedyna różnica to oczekiwanie sondy (FOV 150), dane mają General_Werewolf_FOV = 100 – silnik zgodny z danymi | jw. | nie (API Lua 0.51 nie daje przemiany) |
| Woda: pływanie, nurkowanie, wynurzenie, wyjście z wody (MCP swim, 13 faz) | 0 faz z różnicami | `Raporty/mcp/rekordy/2026-12-08-105838` | **tak** |
| Nokaut (MCP knock) | OpenMW 7,76 s ↔ port 7,65 s, odnowa kondycji 3,299 ↔ 3,3 j./s | `Raporty/mcp/rekordy/2026-12-08-105701` | **tak** |
| Mournhold (Tribunal) – wczytanie Wielkiego Bazaru, 20 aktorów (pomiar wydajności) | działa | `.mwgodot-etap10-logi/perf` | nie |
| Pogoda/czas: czyste niebo i godzina ustawiane w pomiarach; deszcz porównany wcześniej (roadmapa 1.8) | – | – | w tym etapie nie |

Nieprzetestowane w tym etapie na prawdziwych danych: ucieczka i otwieranie drzwi przez NPC (tylko test_combat_ai
i test_ai_mechanics na danych syntetycznych), zmiana pogody i opady, mechanika zadań Tribunalu i Bloodmoon poza
wilkołakiem, śmierć gracza i odrodzenie przez wczytanie (test_death_anim – syntetyczne).

### 10.3 Porównania z oficjalnym OpenMW 0.51 przez MCP (te same komórki, pozycje i dane)

| Obszar | Wynik | Klasyfikacja |
|---|---|---|
| AI Seyda Neen 30 s z przestępstwem, `--scripts=0` | 24 dopasowanych aktorów, w ruchu 21/24 (strażnik doku jedzie wg skryptu chargen – bez skryptów nie rusza) | zgodne poza świadomie wyłączonymi skryptami |
| AI jw., `--scripts=1` (`Raporty/mcp/ai/2026-12-08-105325`) | wynik „ok”: typy pakietów 25/25, zasięg wędrówki 22/22, w ruchu 24/25, przestępstwo zgodne (zauważenie, grzywna 40, pościg, walka ofiary) | **zgodne** |
| Mechanika (`mechanika/2026-12-08-110152`) | 98 przypadków, 156 wartości, 0 niezgodnych | **zgodne** |
| Rekordy i GMST (`rekordy/2026-12-08-110803`) | 2073 rekordy, 20 029 pól (17 typów + 300 GMST + 135 GLOB), 0 niezgodności | **zgodne** |
| Pływanie, nokaut | jak w 10.2 | **zgodne** |
| Walka dystansowa, cios krytyczny | poprawione wg kodu OpenMW (10.4), bez porównania w działaniu | nieprzetestowane z OpenMW |
| Wygląd świata (zrzuty) | w tym etapie bez nowych ujęć; wcześniejsze porównania okien i deszczu (cz. 17, roadmapa 1.8) | nieprzetestowane w tym etapie |
| Ograniczenia Godota | fizyka Jolt zamiast Bullet (GetCollidingPC/Actor), brak płaszczyzn obcinania StandardMaterial3D (odbicia), czas audio a stały krok (`--fixed-fps`) | ograniczenia silnika |

### 10.4 Naprawione błędy (wykrycie → przyczyna → naprawa → dowód)

| Błąd | Przyczyna | Naprawa | Dowód |
|---|---|---|---|
| Strzały znikały bez trafienia (dane: 2 z 3 strzał w szczura) | trafienie aktora liczone tylko z wymiarów modelu; promień świata zatrzymywał pocisk na prostopadłościanie kolizji aktora (Bounding Box) jak na ścianie | ProjectileConvexCallback: trafiony obiekt kolizji żywego aktora (nie strzelającego) jest celem – strzały, bełty, broń rzucana, pociski czarów, pociski NPC w gracza | test_combat „pocisk trafił kształt kolizji stworzenia nad modelem” – **bez poprawki niezaliczony** (10,0 → 10,0), z poprawką zaliczony; sonda na danych: przed 0–1/3, po 2/2 (cel ginie) |
| projectileHit niepełny | port pomijał kroki combat.cpp | chybienie zużywa łuk; resistNormalWeapon tylko przy isNormalWeapon; srebro × fWereWolfSilverWeaponDamageMult; nieświadomy/powalony cel × fCombatKODamageMult i dźwięk „critical damage”; zaklęcie pocisku i tarcze żywiołów przed obrażeniami; pocisk w ekwipunku ofiary (fProjectileThrownStoreChance) | test_combat_ai: ×1,5 dla nieświadomego celu, 25 % ± 8 % strzał w ekwipunku (200 prób), srebro ×2 |
| Brak trafienia krytycznego | Npc::hit: cios gracza w nieświadomy cel × fCombatCriticalStrikeMult nie był przeniesiony; srebro przeciw wilkołakowi wręcz też nie | dodane wg npc.cpp (komunikat sTargetCriticalStrike, dźwięk) | test_combat_ai: ×4 (skradanie z umiejętnością 1000 – nieświadomość bez losowania) |

Regresje: pełny zestaw 3 × na końcowym kodzie (10.1, F1–F3) – bez niezaliczonych.

### 10.5 Wydajność na RTX 5090 (Vulkan Forward+, okno bez fokusu `--no-focus`, `--perf`, 12–17 raportów)

Stała kamera trybu zrzutu (czas zatrzymany), poza walką. Ujęcia sprzed poprawki `--no-focus` (okno przejmowało
mysz i klawiaturę użytkownika) odrzucone.

| Scena | Rozdz. | FPS | klatka ms | p95 | p99 | GPU ms | wywołania rysowania | najdroższe (ms) |
|---|---|---|---|---|---|---|---|---|
| Seyda Neen (kamera -10549,-69400) | 3440×1440 | 119,3 (powtórzenia: 110,6; 81,1*) | 8,41 | 10,41 | 12,07 | 0,63 | 4422 | AI+przestępstwa 1,79, skrypty 1,23, magia 0,88 |
| jw. | 2560×1440 | 121,1 | 8,26 | 9,41 | 10,87 | 0,65 | 3946 | jw. |
| jw. | 1280×720 | 122,1 / 118,5 | 8,19 / 8,47 | 9,21 / 9,99 | 10,77 / 12,08 | 0,45 / 0,39 | 3876 / 3893 | jw. |
| jw. | 3440×1440 × skala 1,296 (≈ 3840×2160 pikseli) | 86,8 / 74,4* | 13,55 / 13,48 | 17,5 / 15,84 | 21,26 / 19,49 | 1,27 / 2,4 | 4432 | jw. |
| Wnętrze gęste: Mournhold, Wielki Bazar (20 aktorów) | 3440×1440 | 167,9 | 5,97 | – | 7,78 | – | – | skrypty 1,44, AI 1,2 |
| Walka: 5 najbliższych z Fight 100 (Seyda Neen) | 3440×1440 | 80,9 | 12,39 | 14,24 | 16,26 | – | – | AI+przestępstwa 3,32, magia 1,91 |
| Gęsta roślinność (13000,-58000) | 3440×1440 | 95,3 | 10,5 | – | 14,86 | – | 6326 | – |
| Woda z odbiciami | 3440×1440 | 139,9 | 7,15 | – | 9,15 | – | – | – |
| Daleki teren / obiekty (kamera 3000 j. w górze) | 3440×1440 | 106,1 | 9,44 | 10,94 | 12,64 | 0,72 | 4453 | – |

\* przebiegi z ogólnie wolniejszym CPU hosta (wszystkie części – AI, skrypty, render CPU – o ~35 % dłuższe, więcej
aktywnych aktorów); powtórzenie zaraz potem dało 119,3 FPS. Rozrzut między przebiegami ±15 % – porównywać tylko
serie wykonane razem.

Wniosek: ograniczenie po stronie CPU (GPU ≤ 2,4 ms). Największe koszty: AI z przestępstwami (1,8–3,3 ms), skrypty
(~1,2–1,6 ms), magia (0,9–1,9 ms). W tym etapie **bez nowych optymalizacji** – żaden pomiar nie pokazał regresji
ani pojedynczego wąskiego gardła wartego zmiany bez ryzyka zachowania; poprzednie tury (7.21x–z) mają pomiary
przed/po. Pociski (zmiana z 10.4) działają tylko przy lecącym pocisku – bez wpływu na pomiary bez walki dystansowej.

### 10.6 Dokumentacja

* `INWENTARYZACJA-OPENMW.md`: nagłówek (MCP działa od etapu 10 – dawna informacja o blokadzie X była nieaktualna),
  wilkołactwo (model/nakładka/pazury są – wpis mówił, że ich brak), nowe wpisy: pociski, cios krytyczny.
* `AUDYT-ETAP10.md` § 5: stan po stabilizacji; § 2 i § 3 oznaczone jako historyczne (blokada MCP usunięta,
  większość luk z § 3 zamknięta w roadmapie).
* `ROADMAPA.md`: punkt 0 i 4.

### 10.7 Wyniki końcowe i rekomendacja

**Testy:** końcowy kod – 3 kolejne pełne przebiegi zaliczone (3 × 105 testów Godota, 3222 sprawdzenia w każdym,
pytest, launcher); na kodzie wyjściowym 2 przebiegi zaliczone, 1 niezaliczony przez wyścig w teście (poprawiony),
1 przerwany przeze mnie. Zero testów zaliczonych dopiero po ponowieniu. Wyniki chmurowe (Xvfb + lavapipe) nie
zastępują RTX 5090 – na RTX uruchamiane były scenariusze i pomiary z 10.2 i 10.5, nie cały zestaw.

**Otwarte problemy:**

| Prio | Problem |
|---|---|
| P0 | brak |
| P1 | brak |
| P2 | walka dystansowa i cios krytyczny – zmienione wg kodu OpenMW, ale bez porównania w działaniu (potrzebny scenariusz MCP strzelania) |
| P2 | napaść przy strażniku: 1 z 4 przebiegów bez rozmowy strażnika w 25 s, przyczyna nieznana (śledzenie dodane, nie powtórzyło się) |
| P2 | brak scenariuszy na prawdziwych danych: NPC otwierający drzwi, ucieczka, zmiana pogody i opady, zadania Tribunalu i Bloodmoonu, śmierć gracza i wczytanie |
| P3 | wygląd świata – w tym etapie bez nowych ujęć porównawczych z OpenMW (kałuża, księżyce z AUDYT § 2 nadal bez zrzutu OpenMW) |
| P3 | `run_tests.sh --keep-going` obejmuje testy Godota, pytest i launcher nadal przerywają przebieg |
| P3 | wydajność: AI z przestępstwami do 3,3 ms w walce, ≈ 3840×2160 pikseli 74–87 FPS; rozrzut pomiarów hosta ±15 % |

**Rekomendacja:** etapu 10 **jeszcze nie zamykać**. Nie ma błędów P0/P1, zestaw testów jest stabilny (3/3 na
niezmienionym kodzie), a porównania z OpenMW w AI, mechanice, rekordach, pływaniu i nokaucie są zgodne. Jednak
właśnie poprawiona walka dystansowa nie ma porównania w działaniu z OpenMW, a kilka scenariuszy z zakresu etapu
(drzwi i ucieczka NPC, pogoda, dodatki) nie było uruchomionych na prawdziwych danych. Proponowana krótka iteracja:
scenariusz MCP strzelania (łuk, broń rzucana, czar na cel), scenariusze drzwi/ucieczki i pogody na danych,
ponowienie stage8 z napaścią kilka razy; po zgodnym wyniku – zamknięcie etapu 10.

## 11. Końcowa weryfikacja otwartych problemów P2 (2026-12-08, po `d6261e2346`)

Bez nowych podsystemów. Commity lokalne (bez push): `MCP: porównanie walki dystansowej z OpenMW 0.51…`,
`Etap 10: walka dystansowa, śmierć gracza, TGM i pościg strażnika jak OpenMW 0.51`,
`Scenariusze etapu 10: strażnik na poziomie gracza, diagnostyka napaści, cele konsoli i snu`,
`Śmierć gracza tylko dla zbudowanej postaci (maksimum zdrowia > 0)`,
`Wznowienie po śmierci przywraca zdrowie (CreatureStats::resurrect)`, dwa commity narzędzia zrzutów MCP
(`MCP: zrzuty bez fokusu…`, `MCP: fallbacki Morrowind.ini i szybkie przejście pogody…`) oraz ten raport.

### 11.1 Walka dystansowa – porównanie z działającym OpenMW 0.51 (MCP `rangedcmp`)

Nowy scenariusz: oficjalne OpenMW (skrypty Lua `rlf_ranged`: globalny, gracza – celowanie `yawChange/pitchChange`
i `controls.use`, ofiary – `I.Combat.addOnHitHandler`) i port (`godot/tools/ranged_compare.gd`) na tych samych
danych i w tym samym miejscu: Arena w Vivek (płaska podłoga, bez pogody; na zewnątrz w Seyda Neen ofiara po
teleporcie zsuwała się po stoku między trzema miejscami), guar bez AI, zdrowie odnawiane przed strzałem, gracz
z ustalonymi atrybutami. 100 strzałów w 14 seriach. Oddzielone: kolizja (kontakt wg wysokości celowania 10–220 j.),
szansa trafienia (Strzelectwo 40, 40 strzałów – odsetek z przedziałem ufności ~99 %, bez wymagania tej samej
sekwencji losowań), obrażenia przed pancerzem (onHit) i utrata zdrowia, stan broni, amunicja gracza i ofiary,
pociski w komórce po trafieniu/chybieniu. Wyniki: `Raporty/mcp/rekordy/2026-12-08-153731` (OpenMW),
`.mwgodot-etap10-logi/runs/ranged*.json` (port, lokalnie).

| Etap | Serie zgodne | Różnice |
|---|---|---|
| Przed poprawkami | 9/14 (po poprawce narzędzia: nowy łuk w każdej serii) | łuk nie tracił stanu przy strzale w świat (OpenMW −1); broń rzucana 2/8 kontaktów, 3 zamiast 6 PŻ, rzutka traciła stan, rozdzielała stos i po 2 rzutach znikała z ręki; kula ognia 0 zamiast ~11 PŻ |
| Po poprawkach, przebieg 1 | 14/14 | strzały w ekwipunku ofiary 20/67 (OpenMW) wobec 10/67 – zgodne statystycznie |
| Po poprawkach, przebieg 2 | 14/14 | 20/67 wobec 22/67 |

Wartości po poprawkach: kontakt do 160 j. wysokości celowania tak, od 190 j. nie (oba silniki); szansa 19/40
i 19/40; obrażenia łuku co do setnych (22,958 → 22,122 wraz ze stanem); zużycie łuku 2 przy trafieniu,
1 przy chybieniu (1,35 / strzał w serii szansy w obu); nieświadomy cel ×1,468 (fCombatKODamageMult) w obu;
kusza 22,49 / 22,71 (OpenMW: siła ataku kuszy z animacji 0,78, port 1,0 – część bełtu zależy od siły);
broń rzucana 6,0 PŻ bez stanu w obu; kula ognia 11,13 / 11,11 PŻ. Przy okazji: w 0.51 projectileHit nie ma
tarcz żywiołów (dodałem je w poprzedniej iteracji na podstawie gałęzi głównej OpenMW – cofnięte).

Przy uruchamianiu OpenMW na ekranie użytkownika okno gry pojawiało się na ok. 8 i 10 min (15:27, 15:37) –
mogło przejąć fokus i kursor; zgłoszone użytkownikowi.

### 11.2 Strażnik po napaści (P2 z § 10)

`tools/assault_diag.gd` – ten sam przebieg co krok stage8 (30 s zwykłej gry, gracz przed ofiarą, strażnik 6 m od
gracza, napaść z rzutem 99), próbki co 0,1 s: pakiety AI strażnika i ofiary, droga, linia wzroku w obie strony,
zasięg przetwarzania (7168 j., zawsze w zasięgu), walka, okno rozmowy, grzywna, czas gry, klatka; zdarzenia
zmian stosu pakietów i otwarcia rozmowy.

| Seria | Wynik | Obserwacja |
|---|---|---|
| 10 prób, kod `d6261e2346` | 10/10 rozmów (0,07–4,7 s) | w 4 próbach strażnik stał 1,4–2,5 m niżej niż gracz (scenariusz przenosił go po linii 3D od jego pozycji) i mimo to zagadywał – port nie sprawdzał różnicy wysokości jak AiPursue::execute (`abs(dz) < 100`); dwa razy linia wzroku blokowana ~3 s |
| 2 próby po poprawce AiPursue | 1/2 | strażnik umieszczony 3,9 m niżej, pod pomostem w wodzie – nie może dojść, czeka (tak samo OpenMW) – to odtworzony mechanizm „braku rozmowy” |
| 8 prób po poprawce i z ustawieniem strażnika na poziomie gracza | 8/8 (0,07–2,15 s) | – |

Wniosek: pierwotnego przebiegu z § 10 (rozmowa nie zaczęła się w 25 s) nie udało się odtworzyć dokładnie; ustalony
mechanizm, który daje ten objaw: ustawienie strażnika przez scenariusz w miejscu bez dojścia do gracza (błąd
scenariusza – poprawiony). Przy okazji poprawiona różnica silnika (warunek wysokości w AiPursue). Diagnostyka
zostaje w repozytorium (`tools/assault_diag.gd`).

### 11.3 Scenariusze pominięte wcześniej (prawdziwe dane, RTX 5090, Godot bez okna)

| Scenariusz | Wynik | Porównanie z OpenMW |
|---|---|---|
| Pogoda: ChangeWeather w Seyda Neen – deszcz, burza, popiół, zaraza, śnieg, czysto | 6/6; przejście = 1 / Transition_Delta s (66,7 / 33,3 / 28,6 / 25,0 / 66,7 / 66,7 s), deszcz 1286 cząstek/s, burza 2600/s i 3 błyski w 20 s, popiół/zaraza/śnieg – modele efektów, pętla dźwięku pogody | z kodem (updateWeatherTransitions); obrazu – nie (11.4) |
| Śmierć gracza i wczytanie ostatniego zapisu | **przed poprawką 1/2 – gracz nie umierał** (zdrowie 0, gra trwała); po: 3/3 (pytanie po 1,7 s, „Tak” → stan z zapisu: pozycja, zdrowie, godzina) | z kodem (Actors::killDeadActors, askLoadRecent) |
| Ucieczka i omijanie przeszkód: 3 NPC w Seyda Neen z Flee 100 | 3/3 uciekają (104 → 2608 / 4751 / 3851 j. w 15 s), omijanie przeszkody zarejestrowane, 0–6 s bez ruchu po dojściu daleko | nie |
| NPC otwierający drzwi w pakiecie AI (Ald-ruhn, Gildia Magów, AiTravel przez in_r_s_door_01) | 3/5 – drzwi otwarte i przejście (1,3 / 3,3 / 10,2 s); 1 przejście bez drzwi na drodze; 1 cel nieosiągnięty w 25 s (start 1091 j., inne piętro – przyczyna nieustalona) | nie |
| Tribunal: atak Mrocznego Bractwa (dbAttackScript), walka, łup, dziennik, teleport do Mournhold | zabójca przy śnie (GetPCSleep/WakeUpPC/PlaceAtPC), dwóch pokonanych, łup z ciała, TR_DBAttack 10 → 20 → 60, rozmowa z Asciene Rane („transport to Mournhold”) → Mournhold, Royal Palace: Reception Area. Ułatwienia scenariusza: TGM, poziom 30, miecz i Długie ostrze 100. Pierwsza próba: gracz zginął mimo TGM – efekty uszkadzające raniły w trybie boga (poprawione, test) | nie |
| Bloodmoon: Fort Frostmoth, rozmowa, drzwi, Solstheim, Raven Rock | rozmowa z Falxem Cariusem (BM_Smugglers 20), drzwi → General Quarters → zewnątrz Solstheimu (komórka −22, 17), COC Raven Rock, Bar; wyjście z baru nie prowadzi „na zewnątrz” wprost (inne drzwi) | nie |

Nie oznaczam dodatków jako zweryfikowanych – to fragmenty pokrywające konkretne mechaniki.

**Regresja scenariusza etapu 8 na końcowym kodzie (Seyda Neen):** krok „ruch NPC wg pakietów” niezaliczony 2 z 6
przebiegów (4 zaliczone, w tym 1 na kodzie sprzed zmian i 3 przy częściowym przywracaniu plików – zmiany tej
iteracji nie są przyczyną). Ślad (`teleri.gd`, 3 przebiegi, 1 z objawem): Teleri Helvi (AiWander, promień 1000 j.)
wybiera punkt 920 j. od startu, a droga z siatki nawigacji ma 57 punktów i prowadzi objazdem do 1875 j. od startu
(na północ od brzegu i z powrotem). Pozostałe kroki stage8 zaliczone (powitanie, napaść – rozmowa po 1,1 s,
Fight 100, zmiana komórki, zapis/odczyt). Hipoteza: siatka nawigacji portu omija płyciznę, którą OpenMW
(DetourNavigator z wodą) przechodzi – nieporównane z OpenMW, otwarte (P2).

### 11.4 Kontrola obrazu – zrzuty OpenMW 0.51 ↔ Godot (RTX 5090, bez przejmowania fokusu)

Za zgodą użytkownika (wariant „A”). Narzędzie MCP zmienione tak, by nie zabierać klawiatury i myszy: OpenMW
dostaje F12 wprost do swojego okna (`xdotool key --window`, bez `windowactivate`; zrzut silnika – metoda
`engine-F12-nofocus` we wszystkich 9 ujęciach), kursor nieprzechwytywany (`grab cursor = false`), Godot z
`--no-focus`. Okna obu silników nadal pojawiają się na ekranie na czas przebiegu (OpenMW ~2,5 min, Godot ~2 min).
Rozdzielczość 3440×1440 w obu (okno w trybie okienkowym ma 3440×1331 – pasek tytułu/panel; porównanie na tym
samym rozmiarze). Te same dane gracza, ta sama kamera (pionowe FOV 60°), godzina i pogoda.

Poprawki warunków porównania po pierwszych przebiegach (przebiegi z błędnymi warunkami odrzucone):
- kamera przy latarni stała 42 j. od ściany wieży, a postać testowa (OpenMW renderuje ją w trybie kamery
  statycznej) stała pod kamerą i wchodziła w kadr; do tego `--start=Balmora` stawiał postać na 6 s w środku
  komórki (zgłoszone przez użytkownika: „respi się w modelu”) → kamera z `openmw_view_suggest` (najbliższy obiekt
  436 j., bez zasłonięcia), postać 150 j. za kamerą (najbliższy obiekt 63 j.), teleport postaci od pierwszej
  klatki, ujęcie wnętrza z punktów siatki ścieżek parteru (poprzednie współrzędne trafiały poza pomieszczenie);
- profil odniesienia OpenMW miał tylko domyślne fallbacki OpenMW (bez Morrowind.ini): brak parametrów burzy
  popiołu (Transition_Delta = 0 – przejście nigdy się nie kończyło), księżyce 55/20 zamiast 94/40, inne tekstury
  nieba śniegu; port używa wartości z Morrowind.ini gracza (`world/fallbacks.json`) → te same 528 wartości dopisane
  do konfiguracji przebiegu OpenMW (bez zmiany profilu użytkownika);
- przejście pogody w OpenMW trwa 1 / Transition_Delta sekund rzeczywistych (do 67 s), a pogoda regionu bywa
  losowana na nowo → po ChangeWeather skrypt wywołuje `world.advanceTime(0.001)` (WeatherManager fast-forward,
  jak po czekaniu) i ponawia ustawienie co 1 s; stan pogody w logu (`RLF_CAPTURE WEATHER`): 7/9 ujęć bez przejścia,
  w 2 (burza, księżyce) losowanie regionu zaczęło nowe przejście < 1 s przed zrzutem (udział < 3 %);
- Godot: zasięg widzenia jak profil OpenMW (32768 j. = 468,2 m) i daleki teren z obiektami (wcześniej 1500 m bez
  dalekiego terenu – brak drzew na drugim brzegu).

Wyniki (`Raporty/mcp/zrzuty/2026-12-08-192339-porownanie`; metryki lokalnie w `.mwgodot-etap10-logi/p2`,
poza repozytorium; średnia różnica bezwzględna RGB 0–255):

| Ujęcie | Różnica | Obserwacje (obiektywne: obecność elementów, jasność) |
|---|---|---|
| Woda, południe, czysto | 23 / 27 / 39 | geometria, odbicia i drugi brzeg zgodne; woda w porcie wyraźnie bardziej niebieska i z mocnym odblaskiem słońca, w OpenMW ciemniejsza, zielonkawa przy brzegu; niebo w porcie bardziej nasycone (92/104/122 wobec 115/127/139), mniej mgły w oddali |
| Zmierzch 19:30 | 17 / 15 / 16 | barwa nieba i ziemi zgodna co do kierunku (pomarańcz); port jaśniejszy w cieniu (36/32/32 wobec 31/26/23) |
| Noc 23:00 ×2 (gwiazdy, księżyce) | 6–7 | księżyce poza kadrem w obu silnikach (data/godzina) – **księżyce nieporównane**; gwiazdy w porcie większe i jaśniejsze, w OpenMW drobne z czerwonawą mgławicą, której w porcie nie widać; port nieco jaśniejszy |
| Deszcz | 16 / 17 / 18 | krople i kręgi na wodzie w obu; niebo portu ciemniejsze (57 wobec 75) |
| Burza | 14 / 14 / 16 | jw.; błysk nie trafił w żadne ujęcie |
| Burza popiołu | 11 / 7 / 6 | barwa zgodna; w OpenMW znacznie gęstsza mgła i chmura pyłu, w porcie **brak widocznych cząstek popiołu** |
| Śnieg | 20 / 21 / 24 | w OpenMW gęste płatki; w porcie **brak widocznych płatków** (węzeł efektu pogody utworzony – `effect=WeatherEffect` w logu – ale cząstek nie ma na obrazie) |
| Wnętrze (Arrille, parter) | 8 / 5 / 3 | oświetlenie świec i ambient zgodne; drobne różnice w cieniach |

Nie porównano: broni w pierwszej osobie i efektów czarów – scenariusz zrzutów steruje tylko kamerą, nie ma trybu
z bronią w ręku ani rzucania czaru (wymaga rozszerzenia narzędzia). Nie zmieniałem obrazu portu – różnice
zapisane jako otwarte (§ 11.6).

### 11.5 Testy

Zmienione podsystemy (chmura, Xvfb + lavapipe): test_combat (38), test_combat_ai (22), test_crime (37),
test_magic (83), test_spell_vfx (41), test_npc_weapon_anim (23), test_player_weapon_anim (18),
test_player_controls (51), test_enchanting (73), test_item_stacks (22), test_trade (34), test_death_anim (12),
test_ripples (30), test_actors (43) – zaliczone; nowe sprawdzenia bez poprawek: 7 niezaliczonych (strzała
w świat, broń rzucana ×2, kula ognia, śmierć gracza, TGM, pościg 3 m niżej). Pytest MCP (z test_rangedcmp) –
zaliczone. Pełny zestaw na końcowym kodzie – 11.6.

Pełny zestaw (`tools/run_tests.sh --keep-going`) wykrył dwie regresje kontroli śmierci gracza dodanej w tej
iteracji – obie poprawione, z testem, który je wykazał:
- test uruchamiający prawdziwego Godota z launchera: postać z danych testowych ma wszystkie statystyki 0,
  więc „umierała” w pierwszej klatce i gra nie kończyła autotestu → śmierć tylko dla postaci z maksimum zdrowia > 0;
- test_camera („Resurrect: zaległa zmiana widoku”): `resume_after_death` przy zdrowiu 0 – gracz ginął ponownie
  w następnej klatce → wznowienie przywraca zdrowie do maksimum jak CreatureStats::resurrect (ścieżka OpResurrect
  robiła to już wcześniej).

Pełne przebiegi (chmura, Xvfb + lavapipe; pominięte jak w § 10 walidator glTF i GDExtension):

| Kod | Wynik |
|---|---|
| `Śmierć gracza tylko dla zbudowanej postaci…` (przed ostatnią poprawką) | niezaliczony 1 test: test_camera (Resurrect) – reszta 107 testów Godota, pytest, launcher zaliczone |
| końcowy (`Wznowienie po śmierci przywraca zdrowie…`) | **wszystkie zaliczone** – 108/108 testów Godota, pytest konwertera (23), launcher; 2793 s |

Na RTX 5090 po ostatniej poprawce: sonda śmierci i wczytania zapisu na prawdziwych danych 3/3 (pytanie po 2,2 s).

### 11.6 Podsumowanie i decyzja

**Co porównano z działającym OpenMW 0.51 (MCP, te same dane):** walka dystansowa – łuk, kusza, broń rzucana,
pocisk magiczny, cios w nieświadomy cel, kolizja wg wysokości celowania, szansa trafienia (statystycznie), obrażenia,
zużycie broni, amunicja i pociski po trafieniu/chybieniu (11.1); obraz – woda, oświetlenie dnia, zmierzchu i wnętrza,
niebo nocne z gwiazdami, deszcz, burza, burza popiołu, śnieg (11.4). Wcześniej w etapie 10: AI, mechanika, rekordy,
pływanie, nokaut (§ 10.3).

**Co sprawdzono tylko z kodem źródłowym 0.51 (bez uruchomienia OpenMW):** pościg strażnika (AiPursue – warunek
wysokości), śmierć gracza i pytanie o wczytanie zapisu, TGM wobec efektów uszkadzających, przejścia pogody i opady
(mechanika), ucieczka, otwieranie drzwi przez NPC, fragmenty zadań Tribunalu i Bloodmoon (11.2–11.3).

**Nieporównane wcale:** księżyce (poza kadrem w obu silnikach), broń w pierwszej osobie i efekty czarów na obrazie
(narzędzie zrzutów nie ma takiego trybu).

**Pozostałe niezgodności i ryzyka:**

| Klasa | Pozycja |
|---|---|
| Krytyczne | brak znanych |
| Blokujące zwykłą rozgrywkę | brak znanych (śmierć gracza bez końca gry – P1 – naprawiona w tej iteracji) |
| Do wyjaśnienia (P2) | śnieg i burza popiołu: na zrzucie portu brak cząstek efektu pogody (OpenMW: gęste płatki / pył), mniej mgły w burzy popiołu – sprawdzone tylko w trybie zrzutu (czas gry zatrzymany), w zwykłej grze nieustalone; NPC z AiWander (Teleri Helvi) idzie objazdem z siatki nawigacji ~1,9 × dalej niż promień wędrówki – nieporównane z OpenMW; NPC nie doszedł przez drzwi na inne piętro w 1 z 5 prób (Ald-ruhn) |
| Kosmetyczne / drobne | woda za dnia bardziej niebieska i z silniejszym odblaskiem słońca, niebo bardziej nasycone i mniej zamglone; gwiazdy większe, brak czerwonawej mgławicy; niebo w deszczu i burzy ciemniejsze; kusza – siła ataku 1,0 zamiast ~0,78 z animacji (1 % obrażeń bełtu); wyjście z baru w Raven Rock innymi drzwiami niż oczekiwał scenariusz (nie sprawdzono w OpenMW) |
| Ograniczenia Godota / środowiska | testy w chmurze na Xvfb + lavapipe nie są równoważne RTX 5090; okna OpenMW i Godota pojawiają się na ekranie użytkownika na czas zrzutów (bez przejmowania fokusu i kursora) |

**Decyzja:** etap 10 **pozostaje otwarty w wąskim zakresie**: (1) brak cząstek śniegu i popiołu na obrazie portu –
ustalić, czy dotyczy także zwykłej gry, i poprawić, jeśli tak; (2) porównanie broni w pierwszej osobie i efektów
czarów wymaga trybu zrzutu z bronią/czarem w narzędziu MCP. Pozostałe punkty zadania są rozstrzygnięte: P2 z § 10
zamknięte (walka dystansowa zgodna z OpenMW 14/14 serii; strażnik – mechanizm ustalony w scenariuszu, różnica
AiPursue poprawiona, pierwotny objaw „nie udało się odtworzyć”), scenariusze pominięte wykonane na prawdziwych danych,
pełny zestaw testów zaliczony na końcowym kodzie, brak znanych błędów P0/P1. Różnice kosmetyczne i P2 dotyczące AI
(wędrówka, drzwi) nie blokują przejścia do pełnej walidacji rozgrywki Morrowind + Tribunal + Bloodmoon.

## 12. Końcowe poprawki zgodności z OpenMW 0.51 (2026-12-08, po `6a9b305f60`)

Zakres: współrzędne testów, niebo nocne i księżyce, śnieg/popiół/mgła, narzędzie MCP dla broni i czarów
w pierwszej osobie, nawigacja NPC. Wszystkie przebiegi na RTX 5090 użytkownika bez przejmowania wejścia: OpenMW bez
`windowactivate` i z `grab cursor = false` (F12 wprost do okna), Godot z `--no-focus=1`; profil gry i zapisy
użytkownika bez zmian (każdy przebieg ma własny katalog konfiguracji i danych). Zrzuty i dzienniki zostają lokalnie
(`OpenMW RLF/Raporty/mcp/…`). Oznaczenia: **zweryfikowane** (porównane z działającym OpenMW), **zaimplementowane bez
porównania**, **częściowo zgodne**, **niezgodne**, **nieprzetestowane**.

### 12.1 Współrzędne testów – postać w modelu (zweryfikowane)

Przyczyny zgłoszonego „respienia się w modelu”:
- pozycje ujęć i scenariuszy wpisane ręcznie albo wyliczane jako środek komórki – bez sprawdzenia geometrii
  (kamera przy latarni 42 j. od ściany; stare współrzędne Arrille poza podłogą; postać testowa pod kamerą w kadrze);
- `--start=<komórka>` stawiał postać na ~6 s w środku komórki, zanim skrypt ją przeniósł;
- pozycje przestępstwa w scenariuszu AI liczone w czasie działania silnika (różne w OpenMW i porcie).

Naprawa (bez zmiany kolizji ani teleportu gry): moduł `placement.py` odtwarza kolizję OpenMW 0.51 dla punktu –
BulletNifLoader (RootCollisionNode / kształty widoczne, ukryte, AvoidNode, NiCollisionSwitch, NC/NCC, markery),
typy obiektów z kolizją (STAT, ACTI, DOOR, CONT, LIGH bez Carry), bryła aktora z węzła „Bounding Box”
(`base_anim.nif`) i World::adjustPosition (z ≥ teren + 20, opadanie bryłą). Odrzucenie przed startem testu z powodem:
bryła w geometrii (twarda albo „niepewna” – skryptowe etapy budowy Raven Rock), brak podłoża, pod terenem; kamera
osobno (sześcian ±8 j., pod terenem, wewnątrz zamkniętej siatki). Bramka działa przed uruchomieniem silników
(`gate_plans`, `_gated` dla ai/knock/ranged/swim/fp); test, którego przedmiotem jest sama pozycja (`placecmp`),
nie jest korygowany, tylko raportowany. Postać 150 j. za kamerą, teleport od pierwszej klatki.

Wyniki: katalog `catalog/pozycje-testowe.json` – 195 celów drzwi poprawnych, 9 odrzuconych; 23 punkty sprawdzone
w obu silnikach (przebieg `rekordy/2026-12-08-200331`): wolne 22/23 w każdym, ten sam stan 21/23, przewidywanie
walidatora zgodne z OpenMW 21/23 (różnice: skryptowe budynki Raven Rock – oznaczone jako niepewne); 20/20 punktów
„dobrych” wolnych w OpenMW (stopy ±1 j.), w porcie ±5 j. AI z jawnymi pozycjami przestępstwa (`2026-12-08-200813`):
27/27 aktorów dopasowanych, przestępstwo zgodne. Stare ujęcia i pozycje przestępstwa z czasu działania – odrzucane.

### 12.2 Niebo nocne i księżyce (zweryfikowane – położenie; częściowo zgodne – chmury)

Port rysował gwiazdy proceduralnie. Teraz jak SkyManager: kopuła `sky_night_02.nif` (inaczej `_01`), 7 kształtów
(gwiazdozbiory mage/warrior/thief, gwiazdy, 3 warstwy mgławicy), ModVertexAlphaVisitor::Stars (alfa wierzchołka 1
tylko przy czerwonym = 1), paintAtmosphereNight (tekstura × kolor przejścia × przezroczystość = mNightFade ×
mGlareView, tylko w nocy), obrót mAtmosphereNightRoll (timeScale × dt × 2π / (3600 × 96)), kolejność rysowania.
Kopuła wypiekana do trzech map sześciennych (warstwy przed/za bazą) i składana w shaderze nieba w gamma;
test `render_night_sky.gd` (7 sprawdzeń: konwencja ścian, wartości, odcięcie alfa, próbkowanie, kierunek obrotu).
Porównanie (`zrzuty/2026-12-08-201743`, ta sama data DaysPassed, godzina, pogoda, pozycja i kamera; obrót kopuły
z dziennika OpenMW przekazany do portu): gwiazdy, gwiazdozbiory, mgławica i oba księżyce (dzień 13 21:00, dzień 3
03:00) w tych samych miejscach kadru. Różnice: chmury – w porcie proceduralne zamiast `sky_clouds_01.nif`
(geometria i kamera zgodne, materiał inny); kropkowana „linia” zgłoszona jako gwiazdozbiór była dymem z komina
(12.3). Zmiana kolejności trzech warstw po porównaniu – bez ponownego zrzutu.

### 12.3 Śnieg, burza popiołu, dym, mgła

Problem dotyczył **zwykłej gry i trybu zrzutu** (te same modele i ten sam kod cząsteczek). Przyczyny:
1. **Wypieczone sceny (.scn) zawierały cząsteczki z parametrami z chwili wypiekania** – poprawki kodu nie działały
   na danych gracza. Teraz `MWModelCache` po wczytaniu sceny z CPUParticles3D ustawia parametry symulacji od nowa
   z `extras` (`MWControllers.refresh_particles`; materiał i tekstura VRAM zostają) – bez ponownej konwersji.
2. Wiatr NiGravity 62 × za silny (siła × SCALE × 100 zamiast GravityAffector: siła × 1,6 j./s²), wszystkie
   modyfikatory się sumują; czworokąt o połowę za mały (OSG: bok = 2 × rozmiar); czas życia L + V·los, prędkość
   speed ± var/2, prostopadłościan emisji ±wymiar/2 – jak ParticleShooter/BoxPlacer.
3. **Kierunek wiatru w układzie węzła cząsteczek** (GravityAffector::beginOperate – rotateLocalToWorld): port
   stosował go w układzie świata, więc chmury zamieci i pył (węzły obrócone o 90°) opadały na kamerę zamiast wiać
   poziomo. Nowy skrypt `MWParticleGravity` obraca siłę przy każdej zmianie położenia (obiekt, efekt pogody obracany
   w kierunku burzy).
4. Stan początkowy z NIF (handleParticleInitialState) – zastąpiony symulacją wstępną przez czas życia, krokami
   1/4 s (krokami 1/30 s śnieg – 2000 cząstek × 33 s – dawał długą klatkę przy zmianie pogody; wykryte w pełnym
   zestawie testów: test_camera, test_gamepad i test_player_weapon_anim niezaliczone tylko w zestawie, bisekcją
   wskazany commit cząsteczek, po poprawce zaliczone; obraz na RTX bez zmian – `zrzuty/2026-12-08-234838`).
5. Oświetlenie cząsteczek pogody: kolor wierzchołków ⇒ AMBIENT_AND_DIFFUSE, tylko słońce (simpleLighting) –
   port rysował pełną jasność; teraz ten sam mnożnik światła co deszcz + emissive materiału NIF (konwerter zapisuje
   `material` cząsteczek; starsze dane – emissive 0).

Wyniki (`zrzuty/2026-12-08-211128` wobec OpenMW `2026-12-08-203206`, mgła OpenMW przełączona na liniową jak
w porcie): dym z komina – zwarty słup jak w OpenMW zamiast „gejzeru” (zgłoszenie użytkownika), nieco wyższy
i bledszy (częściowo zgodne); śnieg – płatki widoczne w całym kadrze (wcześniej brak), rzadsze niż w OpenMW
(częściowo zgodne: OpenMW trzyma cząsteczki opadów wokół kamery – WrapAroundOperator i przestrzeń względna kamery,
port – w świecie); burza popiołu – obraz i barwa zgodne; zamieć – **niezgodna mgła**: w porcie gęstsza tuż przy
kamerze. Mgła: wzór FogManager::configure taki sam (start = zasięg × (1 − głębokość), Blizzard 2,8 ⇒ start ujemny),
ale Godot miesza mgłę w przestrzeni liniowej i przez smoothstep, OpenMW liniowo w gamma – przy dużej głębokości
mgły ciemne obiekty zanikają w porcie szybciej (P2, otwarte). Profil odniesienia OpenMW ma też mgłę wykładniczą,
radialną i mieszanie z niebem – port ich nie ma (P2; porównania prowadzone z mgłą liniową po obu stronach).
Testy: `test_controllers` (26: wiatr × 1,6, czas życia, bok 2 × rozmiar, odświeżenie wypieczonej sceny, obrót
wiatru z obiektem), `test_precip` (kolor cząsteczek pogody), konwerter `test_hard` (materiał cząsteczek).

### 12.4 Broń i czary w pierwszej osobie – nowe narzędzie MCP `fpcmp` (zweryfikowane czasy; częściowo zgodny obraz)

`fpcmp.py` + `lua/scripts/rlf_fp` (OpenMW) + `godot/tools/fp_compare.gd` (port): ta sama sprawdzona pozycja
(bramka 12.1), godzina, pogoda, kamera; sterowanie z kodu (Lua `self.controls`, w porcie stan ataku) – bez wejścia
użytkownika. Scenariusze: miecz jednoręczny, dwuręczny, łuk, kusza, broń rzucana, czar na siebie, dotyk i cel.
Zrzut w klatce klucza tekstowego przy zatrzymanym czasie symulacji (setSimulationTimeScale(0) / Engine.time_scale
= 0), dziennik kluczy (grupa, klucz, czas animacji) i stanu co 0,1 s (w porcie także położenie dłoni względem
kamery i widoczność broni). Raport: klucze tylko po jednej stronie, różnice czasu między kluczami, arkusze obrazów.

Wyniki końcowe (`rekordy/2026-12-08-210633`, 8 scenariuszy, 26 par zrzutów): czasy faz (dobycie, zamach,
trafienie/wypuszczenie, dalsza część ataku, schowanie, rzut czaru): 26 z 35 par kluczy zgodnych do 0,03 s,
28 do 0,055 s; wszystkie fazy broni (poza zdjęciem broni rzucanej po ostatnim nożu) do 0,05 s; 7 pozostałych –
gotowość i odłożenie magii (6) oraz broń rzucana (1), opisane niżej. Zrzuty: 26/26 par w obu silnikach; położenie
broni i rąk zgodne dla miecza, claymore, łuku, kuszy i broni rzucanej. Znalezione i naprawione:
- **łuk niewidoczny w 1. osobie (i u NPC)** – szkielet nie ma „Weapon Bone Left”, port nie dołączał modelu;
  OpenMW (NpcAnimation::updateParts) przechodzi na „Weapon Bone” – `attach_weapon_node`, `test_weapon_attach`;
- **przerwana animacja po strzale z kuszy/łuku** – zużycie broni zmieniało egzemplarz („#c:…”), podpis wyglądu
  gracza i przebudowę postaci (brak „shoot follow attach/stop”); podpis bez stanu egzemplarza – `equipment_key`;
- narzędzie: skok animacji o czas zapisu PNG po zrzucie (zawyżał tempo faz po zrzucie) – klatka buforowa.
Pozostałe różnice (P2): strzała nie jest nałożona na cięciwę w porcie (attachArrow); gotowość magii w 1. osobie
– OpenMW 0 s (klucze „equip start” = „equip stop”), port 0,2 s; odłożenie magii – inna kolejność kluczy
(OpenMW: „unequip start” zaraz po rzucie, port: po zmianie postawy); efekt rzucania (np. Fire Bite, Fireball) widoczny
w porcie jako słup ognia z prawej u dołu kadru (przy ciele postaci 3. osoby), w OpenMW tylko płomienie na rękach;
efekt na siebie (Hearth Heal) – podobny, w porcie jaśniejszy; broń rzucana – po ostatnim nożu brak „shoot follow
attach/stop” przed zdjęciem broni. Blok – nieprzetestowany (wymaga atakującego przeciwnika).

### 12.5 Nawigacja NPC

AiWander (Teleri Helvi): porównanie z działającym OpenMW (przebieg AI 2026-12-08) – maks. oddalenie od startu
918 j. w OpenMW i 830 j. w porcie przy promieniu 1000; Erene Llenim w OpenMW 526 j. przy promieniu 512.
Kod 0.51: promień ogranicza **wybór celu** (punkty siatki ścieżek / losowy punkt w promieniu), nie trasę – trasa
z navmesh (buildPathByNavMesh) może wyjść poza promień także w OpenMW. Różnica w kodzie: Wander w OpenMW używa
flag nawigacji tylko „walk” (bez pływania, siatki ścieżek i drzwi) i kosztów obszarów z prędkością chodu, a siatka
portu nie rozróżnia obszaru wody – objazd ~1,9 × promienia z wcześniejszego przebiegu (1 z 3) **nie został
odtworzony** w porównaniu, więc portu nie zmieniano (częściowo zgodne, P2).
Drzwi w Ald-ruhn (1 z 5 prób): **nieprzetestowane w tej iteracji** – porównanie siatki ścieżek, wyboru drzwi
i przejścia komórki z OpenMW wymaga scenariusza MCP z NPC w pakiecie AiTravel przez drzwi (brak w narzędziu);
pozostaje P2.

### 12.6 Testy

- Pełny `tools/run_tests.sh` w chmurze (Xvfb + lavapipe – nie równoważne RTX 5090) na końcowym kodzie
  (`Opady: symulacja wstępna…`): **118/118 zaliczonych** (wcześniej 116; nowe: `render_night_sky`,
  `test_weapon_attach`), w tym pytest konwertera i launchera. Przebieg pośredni wykrył 3 testy zależne od
  klatek niezaliczone tylko w zestawie (camera, gamepad, player_weapon_anim) – przyczyna w kodzie portu (długa
  klatka symulacji wstępnej opadów, 12.3), nie w testach; poprawione, testów nie zmieniano. `test_moons_render`
  dostosowany do nocnego nieba z map sześciennych (gwiazdy nie są już proceduralne).
- Testy MCP: `test_fpcmp` (4), `test_placement` (8).
- RTX 5090 (prawdziwe dane): porównania MCP 12.1–12.4 – pozycje (23 punkty), AI (27 aktorów), niebo (2 ujęcia
  nocne), pogoda i dym (4 ujęcia, ostatnio `zrzuty/2026-12-08-234838`), broń i czary (8 scenariuszy, 26 par
  zrzutów, `rekordy/2026-12-08-210633`). Zrzuty i dzienniki zostają lokalnie.

### 12.7 Klasyfikacja i otwarte problemy

| Obszar | Ocena |
|---|---|
| Pozycje testowe (bramka przed startem) | zweryfikowane |
| Niebo nocne: gwiazdy, gwiazdozbiory, mgławica, księżyce – położenie | zweryfikowane |
| Chmury nieba (sky_clouds_01.nif) | częściowo zgodne |
| Dym z kominów, burza popiołu | zweryfikowane (obraz) |
| Śnieg | częściowo zgodne (gęstość) |
| Mgła zamieci / mgła wykładnicza i radialna | niezgodne / niezaimplementowane |
| Broń w 1. osobie – czasy faz i położenie broni | zweryfikowane |
| Strzała na cięciwie, gotowość magii, efekt rzucania w 1. osobie | niezgodne (P2) |
| Blok w 1. osobie | nieprzetestowane |
| AiWander – zasięg trasy | częściowo zgodne (różnica nieodtworzona) |
| NPC przez drzwi (Ald-ruhn) | nieprzetestowane w tej iteracji |

P0 / P1: brak znanych. P2: mgła zamieci (mieszanie w przestrzeni liniowej) i brak trybów mgły z profilu
odniesienia; gęstość śniegu (opady wokół kamery – WrapAroundOperator); strzała na cięciwie (attachArrow); gotowość
i odłożenie magii w 1. osobie; efekt rzucania widoczny przy ciele postaci w 1. osobie; NPC przez drzwi na inne
piętro (Ald-ruhn) – brak scenariusza porównawczego. P3: chmury proceduralne; kolejność warstw nieba bez ponownego
zrzutu; wiatr punktowy NiGravity jak kierunkowy; broń rzucana po ostatnim nożu; jasność efektu na siebie.

### 12.8 Rekomendacja

Cele zadania zrealizowane poza dwoma punktami: przyczyna „respienia w modelu” usunięta i zabezpieczona bramką,
niebo nocne i księżyce zgodne, cząsteczki pogody i dymu poprawione w zwykłej grze, narzędzie MCP dla broni i czarów
działa i wykryło dwa błędy (naprawione), pełny zestaw testów zaliczony. Nie zamknięte: mgła zamieci (P2, wymaga
własnego mieszania mgły w gamma albo przybliżenia krzywej) i porównanie drzwi NPC w Ald-ruhn (P2, nowy scenariusz
MCP). Rekomendacja: **etap 10 można zamknąć z listą P2 powyżej jako znanymi różnicami**, jeśli mgła i drzwi NPC
nie są warunkiem wejścia do pełnej walidacji rozgrywki; jeśli mają być – jedna krótka iteracja na te dwa punkty.
Kolejny etap (mody) nie został rozpoczęty.

## 13. Rozwiązanie otwartych problemów z § 12.7 (2026-12-09, po `5fda3a0`)

Wszystkie porównania na RTX 5090 użytkownika z działającym OpenMW 0.51 (profil `official-ref`) przez MCP, okna bez
przejmowania fokusu; testy w chmurze na Xvfb + lavapipe (nie są równoważne RTX 5090). Zrzuty i dzienniki zostają
lokalnie (`Raporty/mcp/…`).

### 13.1 P2 – mgła zamieci i tryby mgły (rozwiązane)

Przyczyna: Godot mieszał mgłę liniowo, a OpenMW w przestrzeni gamma (fog.glsl, bez framebuffera sRGB); brakowało
też trybów z profilu odniesienia (mgła wykładnicza, odległość radialna, mieszanie z niebem). Poprawka: efekt
kompozytora `MWFogEffect` (RD compute, POST_SKY) liczy mgłę jak `fog.glsl` – liniowa/wykładnicza, osiowa/radialna,
sky blending (`fade = clamp((far − d)/(far − far·start))²`) – i miesza w przestrzeni wyświetlanej; nieprzezroczyste
materiały i teren bez mgły środowiska (`disable_fog`, `fog_disabled`), przezroczyste (drzewa) jak dotąd. Woda ma
mgłę we własnym shaderze, a próbka refrakcji jest „odmgławiana” (OpenMW renderuje refrakcję bez mgły – inaczej mgła
liczona dwa razy). Ustawienia `fog_exponential`, `fog_radial`, `fog_sky_blending`, `fog_sky_blending_start`.
Dowód: zrzuty `zrzuty/2026-12-09-014443` – zamieć (średnia różnica RGB 9,8 / 10,3 / 12,2), mgła, burza popiołu
(12,2 / 6,8 / 5,8) – bliskie obiekty widoczne jak w OpenMW, drzewa zamglone. Test `render_fog` (8 sprawdzeń).

### 13.2 P2 – gęstość śniegu (rozwiązane)

Śnieg jak WrapAroundOperator OpenMW: cząsteczki w prostopadłościanie 1024 × 1024 × 800 j. wokół kamery, przesuwane
o ruch kamery i zawijane (`mw_wrap_particles.gd`, MultiMesh), stan początkowy równomierny; inne efekty pogody
w układzie kamery (`local_coords`). Gęstość porównywalna (`zrzuty/2026-12-09-005152`, `…014443`).
`test_precip` – 18 sprawdzeń.

### 13.3 P2 – strzała na cięciwie (rozwiązane)

Dwie przyczyny: brak attachArrow oraz **nieodtwarzane kontrolery modelu broni**. Łuk i kusza mają własne
NiKeyframeController (cięciwa, „ArrowBone”), które OpenMW prowadzi czasem grupy broni (WeaponAnimationTime –
broń dystansowa od początku grupy, pozostałe – czas bezwzględny); w porcie animacja glTF modelu broni stała w pozie
spoczynkowej, więc strzała dołączona do „ArrowBone” leżała w łęczysku. Teraz: attachArrow/detachArrow na kluczach
„shoot attach” / „shoot release” (kusza – po dobyciu i po ataku), amunicja na „Bip01 Arrow”, a gdy szkieletu brak –
na „ArrowBone” modelu broni (jak NpcAnimation::getArrowBone), bez kolizji; kontrolery modelu broni ustawiane co
klatkę na czas grupy (`drive_weapon_controllers`). Regresja z pierwszej wersji (model strzały z kolizją pchał
gracza) znaleziona porównaniem i usunięta. Dowód: `rekordy/2026-12-09-012528` – strzała na naciągniętej cięciwie
w tym samym miejscu co w OpenMW; czasy kluczy łuku i kuszy zgodne (≤ 0,03 s).

### 13.4 P2 – efekt rzucania przy ciele postaci (rozwiązane) i P3 – jasność efektu na siebie (rozwiązane)

Przyczyna wspólna: efekty czarów mają animacje ruchu węzłów (np. `magic_cast_dst` – 27 kanałów, emitery krążące
wokół postaci), które MWVfx pomijał – emiter stał w jednym miejscu (pomiar: 26 j. w prawo, 40 j. przed kamerą,
nieruchomo), stąd „słup ognia z prawej”. Teraz animacje glTF efektu dostają czas efektu (jak
AssignControllerSourcesVisitor), a długość efektu obejmuje je (FindMaxControllerLengthVisitor). Drugi błąd:
w scenach wypieczonych cząsteczki nie miały znacznika overrideFx, więc efekt na dłoniach (VFX_Hands) rysował
gwiazdki zamiast tekstury efektu (ogień) – znacznik odtwarzany przy odświeżaniu cząsteczek. Narzędzie: skrypt
`rlf_fp` ustawia także nachylenie postaci (`controls.pitchChange`) – szyja modelu 1. osoby w OpenMW obraca się
z nachyleniem aktora, nie kamery; bez tego zrzuty OpenMW z kamerą w dół nie odpowiadały grze. Dowód:
`rekordy/2026-12-09-013856`, `…014132` (kamera 57° w dół: ręce i ogień wokół postaci w tym samym miejscu),
`…013444` (efekt na siebie Hearth Heal – podobna gęstość i jasność; poprzednio duża poświata).

### 13.5 P2 – gotowość magii w 1. osobie (bez zmiany kodu – różnica pomiaru)

Kod OpenMW 0.51 (updateWeaponState) i portu jest taki sam: grupa „spellcast” od „equip start” do „equip stop”.
Dane są te same (luźny `Xbase_anim.1st.kf` z instalacji, klucze 191,33 → 191,53 s = 0,2 s; w porcie 0,0 → 0,2 s),
a OpenMW w narzędziu loguje „equip stop” w tej samej klatce co „equip start” – prawdopodobnie efekt ścieżki Lua
(`setStance`) użytej w scenariuszu, nie zwykłego przygotowania czaru klawiszem. Portu nie zmieniałem (zakaz
dopasowywania do niepewnego pomiaru); różnica 0,2 s przesuwa dalsze klucze czaru o tyle samo. Pozostaje P3 do
potwierdzenia scenariuszem z klawiszem.

### 13.6 P2 – NPC przez drzwi w Ald-ruhn (zbadane – zgodne)

Nowe narzędzie MCP `travelcmp` (skrypt Lua `rlf_travel` + `tools/travel_compare.gd`, uruchamiane przez
`openmw_record_compare_start` z `Raporty/mcp/travel/pending`): NPC dostaje pakiet AiTravel, drzwi zamknięte,
3 próby po 40 s, zapis położenia i stanu drzwi co 0,25 s. Gildia Magów w Ald-ruhn, Erranil → punkt za drzwiami
(2568,6; 668; −384): w obu silnikach NPC dochodzi tą samą drogą do ~320 j. od celu i zatrzymuje się przed
zamkniętymi drzwiami, których żaden silnik nie otwiera (próby 2–3: najbliżej 318,9 j. OpenMW / 326,5 j. port,
trasa różni się o ≤ 30 j.). Próba 1 – gracz stał w miejscu startu NPC i blokował go w obu silnikach (artefakt
scenariusza). Różnicy do poprawienia nie wykazano (`rekordy/2026-12-09-010821`).

### 13.7 P3

- **Chmury z `sky_clouds_01.nif`** (rozwiązane): kopuła z modelu – pierścienie wierzchołków (alfa jak
  ModVertexAlphaVisitor::Clouds: 0 / 0,25098 / 1), UV liniowe z modelu (płaski rzut, dopasowanie najmniejszych
  kwadratów; inny model – chmury proceduralne), przesuw v o mCloudAnimationTimer (`Cloud_Speed / 400` na sekundę,
  zawijany przy 4), obrót w kierunku burzy, dwie warstwy (bieżąca × (1 − blend), następna × blend), kolor jak
  paintClouds. Dowód: `zrzuty/2026-12-09-014443` „chmury” – ten sam wzór chmur na niebie; test `test_cloud_dome` (9).
- **Niebo nocne po zmianie kolejności warstw** (zweryfikowane): ujęcie „noc” – gwiazdy, mgławica i chmury
  w tych samych miejscach (średnia różnica 5,9 / 6,2 / 7,2).
- **Punktowe NiGravity** (rozwiązane): GravityAffector Type_Point – przyciąganie do punktu (punkt w emiterze –
  przyspieszenie radialne, przesunięty – kierunek do punktu z zanikiem `exp(−decay × odległość)`), wiatr z zanikiem.
  Test w `test_controllers` (3 nowe sprawdzenia).
- **Broń rzucana po ostatnim nożu** (rozwiązane): zużycie ostatniego noża zmieniało ekwipunek i przebudowywało
  postać, co przerywało „shoot follow”. NpcAnimation::updateParts wymienia tylko części – teraz stan animacji
  broni przechodzi do warstw nowego modelu (`MWAnimLayers.adopt`). Dowód: `rekordy/2026-12-09-013444` – „shoot follow
  attach” 2,528 / 2,528 s, „shoot follow stop” 2,66 / 2,651 s. Pozostaje różnica końca chowania broni po rzucie
  („unequip stop” OpenMW 4,85 s, port 3,34 s) – nieprzeanalizowana.
- **Nowe spostrzeżenie** (P3): w ujęciu „chmury” port pokazuje słońce z poświatą (pomarańczowy odcień całego
  kadru), a OpenMW w tym kierunku słońca nie rysuje – do sprawdzenia położenie/widoczność słońca przy zachmurzeniu.

### 13.8 Testy

Pełny `tools/run_tests.sh` w chmurze (Xvfb + lavapipe) na końcowym kodzie: **120/120 zaliczonych** (wcześniej 118;
nowe `render_fog`, `test_cloud_dome`), w tym pytest konwertera i launchera; pytest MCP `test_fpcmp` + `test_placement` – 13. Nowe/rozszerzone: `render_fog`,
`test_cloud_dome`, `test_precip` (zawijanie), `test_weapon_anim` (przebudowa w trakcie follow, kontrolery broni),
`test_spell_vfx` (animacja węzłów efektu), `test_controllers` (punktowe NiGravity), `test_fpcmp` (parser travel).
Przebieg pośredni wykrył błąd w kodzie (nie w teście): bez modelu `sky_clouds_01` (dane syntetyczne) brakujący plik
liczył się jako błąd ładowania i gra kończyła się kodem 3 – teraz sprawdzanie istnienia pliku przed wczytaniem.

### 13.9 Klasyfikacja i rekomendacja

| Obszar | Ocena |
|---|---|
| Mgła zamieci, tryby mgły (wykładnicza, radialna, mieszanie z niebem) | zweryfikowane (obraz) |
| Gęstość śniegu | zweryfikowane (obraz) |
| Strzała na cięciwie (łuk), kontrolery modelu broni | zweryfikowane |
| Efekt rzucania i efekt na siebie w 1. osobie | zweryfikowane (obraz, cząsteczki losowe) |
| Gotowość magii w 1. osobie | niepotwierdzone (różnica pomiaru, kod zgodny) |
| NPC przez drzwi (Ald-ruhn) | zweryfikowane – zgodne zachowanie |
| Chmury z modelu kopuły, niebo nocne | zweryfikowane (obraz) |
| Punktowe NiGravity | zaimplementowane (test), bez porównania obrazu |
| Broń rzucana po ostatnim nożu | zweryfikowane (czasy kluczy follow) |

P0 / P1 / P2: brak znanych. P3: gotowość magii (scenariusz z klawiszem), koniec chowania broni po ostatnim nożu,
słońce przy zachmurzeniu (13.7). Wyniki z lavapipe nie są równoważne RTX 5090; porównania obrazu z RTX 5090 dotyczą
wymienionych ujęć, nie pełnej zgodności sprzętowej. Rekomendacja: otwarte problemy P2 z § 12.7 zamknięte; pozostałe
P3 mogą przejść do etapu walidacji rozgrywki. Kolejny etap nie został rozpoczęty.

## 14. Bezwarunkowe domknięcie wykrytych niezgodności (2026-12-09, po `8951043064`)

Zakres: cztery pozycje zlecenia (gotowość magii, broń rzucana, słońce, NPC i drzwi) oraz wszystkie problemy wykryte
przy ich badaniu. Porównania: OpenMW 0.51 (profil `official-ref`) ↔ port na RTX 5090, prawdziwe dane, bez przejmowania
fokusu, klawiatury i myszy; pozycje aktorów i kamery sprawdzone `openmw_position_check` przed testem. Wyniki i zrzuty
lokalnie w `Raporty/mcp/…` (bez kopiowania zasobów gry do repozytorium).

### 14.1 Gotowość magii w 1. osobie (rozwiązane – błąd narzędzia)

Przyczyna: klucze tekstowe z kilkoma liniami w jednym kluczu KF („SpellCast: Equip Stop\r\nIdleSpell: Start”) – OpenMW
wywołuje zdarzenia wszystkich linii, gdy przez klucz przechodzi inna grupa. Narzędzie `rlf_fp` brało „equip stop”
z innej grupy (0,507 s). Poprawka w narzędziu: czas klucza z `anim.getTextKeyTime`, zdarzenie spoza okna
[kt − 0,02; kt + 0,25] oznaczane jako obce (`foreign`), `fpcmp` je pomija; test `test_foreign_key_events_skipped`.
Mechaniki portu nie zmieniano. Wynik (`rekordy/2026-12-09-105239`): „spellcast: equip stop” 0,700 s OpenMW / 0,696 s
port; wszystkie 6 scenariuszy – klucze w ≤ 0,042 s. „start”/„loop start” tylko po stronie OpenMW to klucze grupy
bezczynności (port loguje tylko warstwę broni) – wyjaśnione.

### 14.2 Broń rzucana i amunicja (rozwiązane)

Sekwencja kluczy: po rzucie ostatnim nożem OpenMW kończy „shoot follow” i od razu przechodzi do walki wręcz
(`updateWeaponState`, „Skip Thrown->H2H idle transition”) – bez „unequip” noża i „equip” pięści; port chował broń.
Poprawka w `mw_weapon_anim.gd` (koniec ATTACK_END dla klasy Thrown i docelowo HandToHand → od razu walka wręcz);
testy w `test_weapon_anim` (rzut → pięści bez chowania, broń biała → przez chowanie). Wynik (`105239`): nóż i gwiazdka
– koniec gotowości pięści 4,843/4,839 s i 4,849/4,838 s; ostatnia strzała i ostatni bełt – te same klucze w obu
silnikach; po strzale łuk zostaje w ręku bez strzały w obu. Dodatkowo naprawiona awaria testu przy wyjściu (kod 134 –
domknięcie lambdy tworzyło cykl), commit osobny.

### 14.3 Słońce pod chmurami, wschód i zachód (rozwiązane)

Przyczyny (port): tarcza słońca rysowana w kierunku światła zamiast położenia `RenderingManager::setSunDirection`
(z = 400 − |x| – tarcza ok. 75° nad horyzontem, światło 47°), odblask i błysk mieszane w przestrzeni liniowej
(zbyt jasny, pomarańczowy kadr) i rozmazany czworokąt błysku. Poprawki: kierunek tarczy jak OpenMW, odblask
(addytywny, gamma) i błysk (alfa) w efekcie kompozytora w przestrzeni wyświetlanej. Zrzuty `zrzuty/2026-12-09-105716`,
`…110711`, `…111621`: pełne zachmurzenie w południe – słońca nie widać w żadnym silniku; częściowe i czyste niebo,
wschód – błysk w tym samym miejscu; zachód – w obu silnikach kadr zasłaniają mury (ujęcie bez słońca). Testy
`test_weather`, `test_sunglare`, `render_fog`.

### 14.4 Woda i światło – wykryte przy 14.3 (rozwiązane)

1. Profil `official-ref` ma `[Shaders] match sunlight to sun = true` – światło i odblaski wody z położenia tarczy.
   Port: ustawienie `match_sunlight_to_sun`. Narzędzia MCP przekazują teraz portowi ustawienia renderowania profilu
   odniesienia (`profiles.port_render_settings`: match sunlight to sun, mgła, cienie, załamanie, rozpraszanie,
   chwiejne brzegi, szczegół odbić) – wcześniej port w porównaniach miał cienie i wodę bez załamania, a OpenMW nie.
2. Shader wody: pierwsza warstwa fal z previousNormal (0, 0, 0) → 0/0 (NaN) we współrzędnych tekstury normalnych
   (water.frag: (0, 0, 1)); mapa normalnych bez mipmap (applyFilterSettings ją ma). Odblaski słońca na wodzie są
   teraz w obu silnikach (liczba zależy od fazy fal – losowa).
3. Odbicia otoczenia (IBL) z nieba na zwykłych modelach – OpenMW ich nie ma; dawały niebieskawą poświatę.
   Wyłączone (`reflected_light_source`).
Zrzuty: `zrzuty/2026-12-09-114549` (przed), `…115333`, `…132332`, `…132832` (po). Trawa na brzegu przed: 45/48/26
(OpenMW) vs 65/71/56, po: 61/65/35. Testy `test_weather` (light z tarczy, warstwa fal, mipmapy), `test_fpcmp`
(ustawienia profilu).

### 14.5 NPC i drzwi (rozwiązane w scenariuszach t1–t5)

Kod OpenMW: `AiPackage::openDoors` (nie dla AiWander; drzwi na odcinku do następnego punktu, w stożku ±60°,
w zasięgu iMaxActivateDist; bez zamka i pułapki albo z kluczem), drzwi w siatce nawigacji (scene.cpp: przeszkoda +
połączenie ±96 j., Flag_openDoor), `Door::activate`. Narzędzie `travelcmp` (pakiet AiTravel, 3–4 próby, zapis co
0,25 s) – Pelagiad, South Wall i granica komórek przy Pelagiad.

| Scenariusz | OpenMW | Port (po poprawkach) |
|---|---|---|
| t1 drzwi zamknięte (`rekordy/…-115655`) | otwiera 0,26–0,51 s, cel 1,26–1,51 s (4/4) | otwiera 0,5 s, cel 1,25–1,26 s (4/4) |
| t2 drzwi otwarte (`…-120219`) | bez aktywacji, cel 1,25–1,26 s | bez aktywacji, cel 1,25–1,26 s |
| t3 zamek bez klucza (`…-122106`) | stoi przed drzwiami x ≈ 412,9 (3/3) | stoi x ≈ 412,3 (3/3) |
| t4 zamek z kluczem (`…-124354`) | otwiera, cel 1,26–1,51 s (4/4) | otwiera 0,5 s, cel 1,26 s (4/4) |
| t5 granica komórek (`…-132022`) | objazd murów na NE i E, wraca SW | ta sama trasa (siatka: 61 punktów, ten sam objazd) |

Naprawione w porcie (każde z testem regresji):
- siatka nawigacji z drzwiami (przeszkoda + połączenie, warstwa drzwi) i obszarem wody (warstwa pływania), warstwy
  wg pakietu (`test_navmesh` 4–5);
- zwalnianie przed celem `Actors::updateMovementSpeed` (AiTravel/Escort/Follow/Wander: ruch × max(0,7; 0,2 + 0,8·d/512)
  w ostatnich 512 j.) – OpenMW 123,2 j./s = 0,7 × 176,1; port było 176 j./s, teraz 121 j./s średnio (`test_ai`);
- NPC z kluczem: `set_lock` przebudowuje węzeł drzwi, a AI aktywowała zwolniony węzeł – drzwi zostawały zamknięte;
  teraz drzwi z nowego węzła (`test_ai_mechanics`);
- gracz: aktywacja pojemnika/drzwi z pułapką przerywała się na zwolnionym węźle (czar pułapki nie działał) –
  `main.activate` bierze nowy węzeł (`test_interaction`);
- `Door/Container::activate`: zamknięte bez klucza – pułapka się nie uruchamia; klucz rozbraja pułapkę („Disarm
  Trap”); pułapka bez zamka – ActionTrap (czar, pułapka znika, obiekt się nie otwiera); NPC z kluczem – to samo
  (pułapka na NPC);
- zamki jak `CellRef`: otwarcie = poziom −poziom (podpowiedź „Unlocked”), `isLocked` osobno, `Lock` bez argumentu –
  poziom bieżący, drzwi obrotowe od razu zamknięte (OpLock), `Unlock` tylko zamkniętych (`test_mwscript_functions`,
  `test_crime`, `test_interaction`);
- promień agenta siatki z `[Game] default actor pathfind half extents` (41,4 j.; było 34,6 j. – port przechodził
  szczeliną przy murze w Pelagiad, której OpenMW nie uznaje);
- siatki komórek świata kończyły się ~100 j. przed krawędzią (ramka border_size wewnątrz komórki, teren sąsiada
  z zachodu i południa pomijany) – NPC nie przechodził granicy komórek; teraz ramka poza kwadratem i teren sąsiadów
  (`test_navmesh` 3a – droga przez granicę);
- gotowość regionu siatki: reguła „dwie iteracje mapy” czekała na zmianę, która mogła nie nadejść (AI w świecie bez
  siatki, prosto do celu przez mur) – teraz pierwsza iteracja zawierająca region (`test_navmesh`);
- narzędzie: otwieranie drzwi na start próby jak `activateDoor(d, stan)`, odświeżanie węzłów drzwi po zmianie zamka.

### 14.6 Testy

Regresje zmienionych podsystemów (Xvfb + lavapipe): `test_weather` 57, `test_sunglare` 24, `render_fog` 11,
`test_weapon_anim` 37, `test_navmesh` (wszystkie), `test_ai` 27, `test_ai_mechanics` 23, `test_interaction` 39,
`test_crime` 37, `test_mwscript_functions` 41, `test_tooltips` 50, `test_magic` 83, `test_water_game` 22; pytest MCP
(w tym `test_fpcmp`). Pełny `tools/run_tests.sh --keep-going`: wynik w § 14.8. `test_camera` był zależny od czasu
klatki (krótkie wciśnięcie „toggle_pov” pod obciążeniem pełnego przebiegu przekraczało switchLimit 0,25 s i stawało
się długim – podgląd); test spowalnia czas gry na czas wciśnięcia – naprawione w teście, kod bez zmian.

### 14.7 Otwarte (wykryte, nierozwiązane w tym przebiegu)

- **Synchronizacja mapy nawigacji świata trwa 25–100 s** po wczytaniu komórek (pomiar w `travelcmp`: iteracja mapy
  Godota co ~25 s przy 9–18 regionach). Do tego czasu AI w świecie używa siatki ścieżek (jak OpenMW przed
  wygenerowaniem kafelków, ale OpenMW robi to w kilka sekund). Wyłączenie łączenia krawędzi (edge connections)
  przyspiesza, ale rozłącza siatki komórek – potrzebna inna metoda (kafelki mniejsze niż komórka albo wspólna
  krawędź). Wpływ na grę: NPC w świecie przez pierwsze sekundy po wejściu chodzą po siatce ścieżek.
- **Jasność ścian w cieniu i nieba w ujęciach wody**: przy świetle z tarczy (75°) pionowe ściany w porcie jaśniejsze
  (33/35/35 vs 20/23/21), niebo ciemniejsze (111/148/209 vs 142/175/227) – `zrzuty/2026-12-09-132832`. Nieprzeanalizowane.
- **AiWander Teleri Helvi**: porównanie `rekordy/2026-12-09-133133` – OpenMW zapisał tylko 13 aktorów (bez mieszkańców
  Seyda Neen), port 44; porównanie trasy niemożliwe. Port: Teleri – maks. odsunięcie 1974 j. przy promieniu 1000
  (siatka ścieżek). Błąd narzędzia (lista aktorów po stronie OpenMW) do zbadania; objazd nadal niepotwierdzony.

### 14.8 Wynik pełnego przebiegu i rekomendacja

Pełny `tools/run_tests.sh --keep-going` (Xvfb + lavapipe, kod po commitach § 14): **119/120**; jedyny niezaliczony –
`test_camera` (czas klatki, opisany w § 14.6), po poprawce testu zaliczony w osobnych przebiegach (45/45). Wyniki
z lavapipe nie są równoważne RTX 5090; porównania z OpenMW 0.51 na RTX 5090 dotyczą wymienionych scenariuszy i ujęć.

| Obszar | Ocena |
|---|---|
| Gotowość magii w 1. osobie | rozwiązane (narzędzie), zweryfikowane |
| Broń rzucana, gwiazdki, strzały, bełty | rozwiązane, zweryfikowane |
| Słońce (zachmurzenie, wschód, zachód) | rozwiązane, zweryfikowane (obraz) |
| Woda i światło jak profil OpenMW | rozwiązane, zweryfikowane (obraz; odblaski losowe) |
| NPC i drzwi: otwarte, zamknięte, zamek, klucz, granica komórek | rozwiązane, zweryfikowane (t1–t5) |
| Zamki i pułapki (CellRef, Door/Container::activate) | rozwiązane (kod OpenMW + testy) |
| Synchronizacja mapy nawigacji świata (25–100 s) | **otwarte** |
| Jasność ścian/nieba w ujęciach wody | **otwarte** |
| AiWander Teleri Helvi | **niezweryfikowane** (narzędzie: niepełna lista aktorów OpenMW) |

Rekomendacja: **etapu 10 nie zamykać.** Wszystkie cztery pozycje zlecenia są rozwiązane i potwierdzone porównaniem,
ale w trakcie wykryto trzy kolejne niezgodności (§ 14.7), których w tym przebiegu nie usunięto. Kolejny etap nie
został rozpoczęty.

## 15. Kontynuacja: otwarte pozycje § 14.7 (2026-12-14/15, po `f68035d733`)

### 15.1 AiWander Teleri Helvi (rozwiązane – błąd narzędzia; zachowanie zgodne)

Przyczyna niepełnej listy aktorów po stronie OpenMW: dziennik OpenMW dzieli wiadomości dłuższe niż ~4 KB
(„[czas *] ”) i gubi przy tym znak – rekordy aktorów z 121 próbkami nie dawały się odczytać (13 z 42). Diagnostyka
(`rlf_ai`, wpis „skipped”): 43 aktywnych aktorów, żaden pominięty. Poprawka: długie rekordy w kawałkach `RLF_AIC`,
`aicmp.parse_log` je składa (test `test_parse_log_joins_chunks`). Dwie serie po 120 s (`rekordy/2026-12-14-235308`,
`…-235918`, wyniki `report_v2.json`): pakiety 28/28 i 26/26, promień wędrówki 25/25 i 23/23, ruch 28/28 i 26/26.
Teleri Helvi (promień 1000): OpenMW 1965 i 934 j., port 1632 i 1491 j. – wyjście poza promień występuje także w OpenMW
(trasa po siatce ścieżek), więc objazd jest zgodny z OpenMW; różnice pojedynczych prób są losowe.

### 15.2 Synchronizacja mapy nawigacji świata (rozwiązane)

Przyczyna (kod Godota `NavMapBuilder3D::_build_step_edge_connection_margin_connections`): każda wolna krawędź mapy
porównywana z każdą (O(n²)); w mapie świata wolne są wszystkie krawędzie wokół przeszkód. Poprawka: wielokąty przy
krawędzi komórki świata w regionach brzegowych (z łączeniem krawędzi), reszta w regionach wewnętrznych (bez);
regiony z jednego wypieku łączą się wspólnymi krawędziami. Pomiar `travelcmp` (granica komórek przy Pelagiad):
gotowość siatki komórki aktora i celu 0,9–4,2 s (było 33–100 s), iteracje mapy co 0,2–0,9 s; trasa jak OpenMW
(objazd murów na NE i E, port ok. 60 j. dalej od narożnika – inny podział wielokątów niż kafelki Recast w OpenMW).
Przy tym wykryte i naprawione: przejście przez drzwi, teleport i wczytanie gry nie usuwały siatek zwolnionych komórek
(9 regionów Balmory zostawało w mapie po przejściu do Pelagiad) – `navmesh.clear_cell` także tam; test
`test_transition` (bez poprawki 4 niezaliczone sprawdzenia).

### 15.3 Jasność ścian i nieba w ujęciach wody (zbadane – różnica modelu oświetlenia; decyzja)

Sonda `tests/probe_light.gd` (materiał modelu portu wobec wzoru `objects.frag`: tekstura × clamp(otoczenie + słońce ×
N·L) w przestrzeni gamma): przy dziennym otoczeniu (137/140/160) różnica ≤ 10 % (port bez obcięcia do 1 przy pełnym
świetle: 0,549 wobec 0,501); przy słabym otoczeniu (40/40/40) i świetle pod kątem 75–85° port jaśniejszy o 43–66 %
(0,297 wobec 0,207; 0,204 wobec 0,123). Przyczyna: Godot liczy oświetlenie liniowo (suma świateł w przestrzeni
liniowej), OpenMW w przestrzeni gamma; korekcja LUT zmienia tylko kodowanie wyjścia. Lambert zamiast Burleya zmienia
wynik o ≤ 6 %. Ściana z ujęcia `woda-plaska` (dzienne otoczenie) tym nie jest wyjaśniona – w ujęciu portu kamera
stoi nieco inaczej (paralaksa bliskich obiektów ~30 px), więc mierzony obszar obejmuje inną część muru; jasność nieba
(port ciemniejszy o ~30/255) – niewyjaśniona. Odwzorowanie oświetlenia w gamma wymaga własnego shadera dla wszystkich
modeli (zastąpienie StandardMaterial3D) – zmiana architektury renderowania, do decyzji użytkownika.


Uzupełnienie (2026-12-15, § 16.1): wniosek o paralaksie był błędny – różnica wynikała z przyciętego okna OpenMW
(powiększenie 1440/1331), a nie z położenia kamery.

## 16. Oświetlenie jak OpenMW 0.51, jasność nieba, scenariusz muru, `test_camera` (2026-12-15)

Zgoda użytkownika (2026-12-15) na własny model oświetlenia zgodny z OpenMW 0.51 – najpierw prototyp na modelach
reprezentatywnych, porównanie z działającym OpenMW, potem stopniowe wdrożenie z zachowaniem wariantów materiałów.
Wszystkie porównania: RTX 5090 użytkownika, OpenMW 0.51 (profil `official-ref`) i port w trybie zrzutu MCP bez
przejmowania fokusu, 3400×1300, pionowe FOV 60°, identyczne kamera, godzina, pogoda i ustawienia profilu.

### 16.1 Scenariusz porównania muru (rozwiązane)

Diagnostyka kamery portu (`MWGODOT_SHOT_CAMERA` przed zrzutem) pokazała położenie, kurs, pochylenie i FOV dokładnie
jak w żądaniu. Rejestracja obrazów (SIFT + RANSAC, przekształcenie podobieństwa): skala 0,9243 względem środka kadru,
przesunięcie ≈ 0 – jednorodne powiększenie, niezależne od głębi (nie paralaksa). OpenMW uruchamiany w oknie 3440×1440
dostawał od menedżera okien obszar 3440×1331 (panel KDE), a rzut liczył dla 1440 wierszy: zrzut obejmował pionowo
56,2° zamiast 60° (1331/1440 = 0,9243). Ściana z ujęcia to wieża `ex_common_tower_thatch` w Seyda Neen (komórka −2,−9).
Poprawka w narzędziu (`capture.geometry_check`): porównanie wymaga obrazów o żądanym rozmiarze (tolerancja 4 px), inaczej
`comparable: false` z opisem; plan zapisuje żądaną rozdzielczość; kolejka ujęć używa 3400×1300 (mieści się w obszarze
roboczym). Po poprawce: skala 1,0000, przesunięcie < 0,1 px, mediana błędu dopasowania 0,18 px – mierzone obszary
obejmują tę samą powierzchnię w obu silnikach. Test `test_geometry_check_clamped_window`.

### 16.2 Model oświetlenia MWLit

Odczytane ze źródeł OpenMW 0.51 (`objects.vert/frag`, `terrain.vert`, `groundcover.vert`, `lib/light/lighting.glsl`,
`lightutil.cpp`, `nifloader.cpp`): domyślnie oświetlenie na wierzchołek; `shaded = diffuse × Σ punktowe + ambient ×
otoczenie + emisja`, `lit = shaded + diffuse × słońce × max(N·L, 0)`, oba obcięte do [0, 1]; we fragmencie tekstura ×
mix(shaded, lit, cień), potem poświata i mgła – wszystko w przestrzeni gamma. Światło punktowe: tłumienie z
LightAttenuation (domyślnie liniowe 3/r), zanik od 0,75 promienia, promień = max(r, 16) × 1,75, odcięcie poza promieniem.
Kolory wierzchołków – AmbientAndDiffuse. Teren: kolory wierzchołków jako ambient i diffuse, mieszanie warstw w gamma.
Groundcover: lambert obustronny z przyciemnieniem pod kątem patrzenia, bez kolorów materiału.

Implementacja (`shaders/mw_lighting.gdshaderinc`, `mw_lit.gd`, `mw_lit_lights.gd`, `shaders/mw_terrain_lit.gdshader`):
ALBEDO = 0, EMISSION = część bez słońca podniesiona do 2,2 (potok portu: wartość liniowa L wyświetlana jako L^(1/2,2)),
udział słońca przez `light()` światła kierunkowego × ATTENUATION (cienie Godota działają). Światła punktowe (do 64
najbliższych kamerze) w teksturze globalnej. Odkryte przy tym: Godot importuje COLOR_0 z glTF bez konwersji, a
StandardMaterial3D i dotychczasowy shader terenu mnożyły liniowe albedo przez surowe kolory wierzchołków – port był
jaśniejszy na powierzchniach z kolorami wierzchołków. Warianty materiałów: alfa (nieprzezroczysty bez zapisu ALPHA –
zapis przenosił materiał do przebiegu przezroczystego rysowanego po wodzie, zanurzone skały były widoczne nad taflą;
test, mieszanie, addytywny) × strona × mgła, pierwsza osoba (fp_clip/fp_fov). Pozostają StandardMaterial3D: billboardy,
kontrolery materiału, NiUVController (animacja uv1_offset), nietypowe mieszanie, materiały bez cieniowania.
Test `render_lit` (18 sprawdzeń: wzór OpenMW przy kątach słońca 0–95° i otoczeniu 40/137, światło punktowe i poza
promieniem, warianty) dodany do `tools/run_tests.sh`.

### 16.3 Porównanie z OpenMW (zweryfikowane – obraz, RTX 5090)

Średnie RGB obszarów (0–255), OpenMW / port StandardMaterial3D / port MWLit (`zrzuty/2026-12-15-071115`, `…-071710`):

| Ujęcie | Mur | Teren | Kadłub | Żagiel |
|---|---|---|---|---|
| Południe | 23/27/25 · 36/38/38 · **23/26/25** | 34/32/15 · 43/41/25 · **35/32/16** | 26/26/24 · 30/31/29 · **25/26/24** | 77/78/70 · 81/82/74 · **76/77/69** |
| Świt (6:00) | 12/19/25 · 17/24/36 · **12/19/25** | 5/6/4 · 8/10/10 · **5/6/4** | 7/7/8 · 9/10/10 · **7/7/8** | 34/47/59 · 33/46/62 · **33/47/59** |
| Noc (23:00) | 5/7/7 · 10/11/11 · **5/6/6** | 6/7/6 · 9/12/13 · **6/7/6** | 8/10/12 · 10/12/16 · **7/9/11** | 17/19/18 · 21/23/22 · **17/19/18** |

Średnia różnica całego kadru: południe 11,4 → 7,6, świt 5,3 → 3,4, noc 6,3 → 4,5; wnętrze Census and Excise Office
(28 źródeł światła: świece, żyrandole, latarnie, ogień) 3,7 → 1,9 i 3,3 → 2,5 (dwa ujęcia). Powtarzalność OpenMW między
dwoma identycznymi ujęciami: 2,3. Pozostała część różnicy kadru to niebo, mgła na dalekich obiektach i woda (§ 16.8).

### 16.4 Zgodność z efektami i wydajność (RTX 5090)

Sprawdzone na obrazie: cienie słońca (ATTENUATION), odbicia wody, mgła (efekt kompozytora), alfa test roślinności,
światła punktowe we wnętrzu, pierwsza osoba (uniformy fp_clip/fp_fov), NiUVController (materiał bez zmian, test).
Pomiar w trybie zrzutu (`MWGODOT_SHOT_PERF`: druga połowa 240 klatek przed zrzutem, `zrzuty/2026-12-15-072450`):

| Ujęcie | GPU [ms] seria 1 / 2: StdMat → MWLit | Wywołania rysowania | Czas klatki p50 [ms] (seria 1) |
|---|---|---|---|
| Dzień | 0,99 / 0,91 → 0,98 / 1,07 | 5084 → 3701 | 10,4 → 10,4 |
| Dzień z cieniami | 1,05 / 1,26 → 0,97 / 1,32 | 5656 → 4138 | 10,6 → 9,7 |
| Wnętrze | 0,39 → 0,33 | 364 → 357 | 6,3 → 6,9 (seria 2: 2,8 → 2,4) |

Klatka ograniczona przez CPU (logika gry), GPU bez istotnej zmiany, wywołań rysowania o 27 % mniej. Wyniki z Xvfb/
lavapipe nie są równoważne RTX 5090; pomiar RTX dotyczy ujęć z trybu zrzutu.

### 16.5 Wdrożenie – etap 1

Domyślnie `lighting_model = "openmw"` dla kategorii porównanych z OpenMW (`MWLit.PHASE1`): teren i roślinność gruntowa,
`meshes/x/` i `meshes/i/` (budowle i wnętrza), `meshes/f/` (flora, skały), `meshes/l/` (światła), `meshes/m/`,
`meshes/o/` (przedmioty, pojemniki). Postacie, pancerze, ubrania, broń i stworzenia – nadal StandardMaterial3D do
porównania ujęciami postaci (etap 2). `"lighting_model": "godot"` przywraca poprzedni materiał, `"lighting_models"`
wybiera kategorie (pusta lista – wszystkie). Kontrola na RTX z ustawieniami domyślnymi (`zrzuty/2026-12-15-073140`):
mur 23/26/25 (OpenMW 23/27/25), teren 35/32/16 (34/32/15), noc 5/6/6 (5/7/7), bez błędów shaderów i skryptów.

### 16.6 Jasność nieba (~30/255) – przyczyna potwierdzona, poprawka w shaderze nieba

Przyczyna: port mieszał kolor nieba z kolorem mgły liniowo (`smoothstep(−0,02; 0,35)` od wysokości kierunku).
OpenMW rysuje walec `sky_atmosphere.nif` (promień ≈ 1587 j., pierścienie na 100 i 800 j., alfa wierzchołków 1 u góry
i 0 u dołu – ModVertexAlphaVisitor::Atmosphere) kolorem nieba nad kolorem czyszczenia = kolor mgły, w gamma. Przy 20,7°
nad horyzontem (górny pas kadru) alfa OpenMW = 0,72 – przewidywane niebo bez chmur 126/161/218, port dawał czysty
kolor nieba 95/135/203; różnica w kanale R ~30/255, zgodna z pomiarem. Modele (MWLit) nie mają z tym związku.
Poprawka: shader nieba liczy przecięcie kierunku z walcem odczytanym z modelu (`atmosphere_cylinder`, test w
`test_cloud_dome`). Po poprawce (`…-071710`, pasy po 130 wierszy od góry): OpenMW 113/134/165 i 112/129/152, port
112/133/164 i 114/130/154. W nocy zostaje różnica +7/255 (§ 16.8).

### 16.7 `test_camera` w pełnym przebiegu (rozwiązane)

Przyczyna: pytanie o wczytanie po śmierci (askLoadRecent) liczone timerem w czasie rzeczywistym; przy długich klatkach
okno pytania (tryb GUI) otwierało się w trakcie krótkiego wciśnięcia zmiany widoku. Odtworzone: `--frame-delay 900`
– przed poprawką FAIL (tryb podglądu, pusta kolejka, GUI aktywne po 113 s rzeczywistych), po poprawce 45/45. Poprawka
w grze: animacja śmierci w czasie gry (jak animacje); test spowalnia czas gry od śmierci do sprawdzenia kolejki.

### 16.8 Wykryte i otwarte (etap 10 pozostaje otwarty)

- Mgła na dalekich obiektach słabsza w porcie (drzewa na horyzoncie w dzień: 143/160/181 wobec 155/172/193 w OpenMW;
  w nocy odwrotnie – mgła jaśniejsza); dotyczy obu materiałów, więc nie MWLit.
- Niebo nocne jaśniejsze o ~7/255 po poprawce walca atmosfery.
- Kontrolery migotania i pulsowania świateł (flicker/pulse) nieodwzorowane w porcie.
- Konwerter nie zapisuje trybu oświetlenia materiału (lightmode Emissive) ani kolorów wierzchołków w trybie Emission –
  wymaga ponownej konwersji danych użytkownika (nie wykonano).
- MWLit etap 2: postacie, pancerze, ubrania, broń, stworzenia – porównanie ujęciami postaci przed włączeniem.

### 16.9 Testy

Po każdej poprawce testy regresji (render_lit, test_cloud_dome, render_night_sky, test_camera, test_distant_land,
pytest MCP 151). Pełny `tools/run_tests.sh --keep-going` (chmura, Xvfb + lavapipe) na końcowym kodzie: **121/121
zaliczonych** (120 + nowy `render_lit`), w tym `test_camera` i `test_start_game`. Przebieg pośredni przed poprawką
timera śmierci: 119/120 (`test_camera`). Wyniki z lavapipe nie są równoważne RTX 5090.

## 17. Domknięcie oświetlenia (2026-12-17, po migracji na Godot 4.8, od `fc38e76302`)

Wszystkie pozycje z § 16.8 rozwiązane; przy weryfikacji wykryte i naprawione dwa dalsze błędy (woda nocą, gra
bez danych). Porównania na RTX 5090 gracza przez MCP `openmw-rlf` (profil `openmwgodot` = Godot 4.8), te same
ujęcia co w § 16 (`zrzuty/2026-12-15-171302` – stan wyjściowy).

### 17.1 Mgła na dalekich obiektach (rozwiązane)

Przyczyna: efekt kompozytora (`MWFogEffect`) działa po niebie, przed obiektami przezroczystymi, więc liście drzew
(NiAlphaProperty z mieszaniem – `flora_bc_tree_*`: liście i mech BLEND, kora nieprzezroczysta) dostawały mgłę
środowiska Godota: liniową, w przestrzeni liniowej, bez wzoru wykładniczego. Kora (nieprzezroczysta) była
zamglona poprawnie – zgadzało się to z obrazem (ciemne liście na jasnym pniu). Poprawka: warianty `blend`/`add`
MWLit liczą mgłę fog.glsl w shaderze (`mw_apply_fog`: wykładnicza/radialna, mieszanie w gamma, ADDITIVE_BLENDING
– kolor × (1 − mgła)); parametry jako zmienne globalne shaderów (`mw_fog_*`, `MWEnvironment.set_fog`). Cień słońca
dochodzi w `light()`, a mgła jest nieliniowa: EMISSION = T(bez słońca), słońce = T(ze słońcem) − T(bez słońca) –
dokładnie przy pełnym słońcu i w pełnym cieniu. Obraz (`…-222509`): liście środkowego drzewa 158/176/197 (OpenMW)
wobec 160/178/199 (port; przed poprawką widocznie ciemniejsze). Test: `render_lit` (blend, add, ze słońcem i bez).

### 17.2 Niebo i mgła nocą +7/255 (rozwiązane)

Przyczyna: kolory gry (gamma, OpenMW wyświetla je bez zmian) trafiały do Godota jako kolory sRGB – dekodowane
krzywą sRGB, a port wyświetla wartość sceny jako L^(1/2,2). Przy czerni krzywe się rozchodzą: mgła nocy
Weather_Clear_Fog_Night_Color 9/10/11 wychodziła 17,4/18,4/19,4 (pomiar przy horyzoncie: 17/18/19, OpenMW
9/10/11) – jaśniejsze niebo i jaśniejsza mgła na obiektach. Poprawka: `MWEnvironment.gamma_color` (tło, mgła
środowiska), kolor mgły efektu i wody = wartość gry, shader nieba bez `source_color` (kolory nieba i mgły, chmury,
słońce, księżyce – wartości gamma; parametry jako Vector3/Vector4, bo kolor przypisany do uniformu bywa
dekodowany). Po poprawce (`…-223202`): horyzont nocą 9/10/11 = OpenMW, drzewa 9/11/11 = OpenMW. Test:
`render_fog` (tło 9/10/11), `test_moons_render`, `render_night_sky`.

### 17.3 Migotanie i pulsowanie świateł (rozwiązane)

`LightController` OpenMW 0.51: typ z flag LIGH (Flicker 0x08, FlickerSlow 0x40, Pulse 0x80, PulseSlow 0x100 –
ustawiane kolejno, wygrywa ostatni), jasność początkowa 0,675, faza 0,25 + los × 0,75, 15 tików/s wygładzone
(0,25/0,75), prędkość 0,1 albo 0,05, po dojściu do fazy: migotanie – nowa faza, pulsowanie – 1 ↔ 0,25; czas
symulacji (stoi w pauzie). Port: `MWCellBuilder.update_light_controller` co klatkę w `MWLitLights`; MWLit – kolor
× jasność, materiały Godota – energia × jasność^2,2. Przy okazji zgodność z OpenMW: zanikanie aktora (setActorFade)
działa tylko w gałęzi kontrolera (zwykłe światło LT_Normal zawsze w pełnym kolorze) oraz światła OffDefault
(Light::insertObjectRendering → insertModel bez światła, RemoveParticlesVisitor) – bez światła i płomienia (np.
`light_de_candle_06_off`). Dane: 58 świateł FlickerSlow, 2 PulseSlow, 1 Flicker, 23 zwykłe, 4 OffDefault w danych
profilu. Test: `test_light_controller` (23: typy, zakresy, okresy pulsowania, energia, zanikanie, OffDefault).

### 17.4 Tryby kolorów wierzchołków w konwerterze (rozwiązane)

Konwerter zapisuje NiVertexColorProperty jak applyMaterialProperties: `mw_color_mode` (off / amb_diff / emission
– kolory w trybie emisji są teraz zapisywane), `mw_light_emissive` (LightMode Emissive: diffuse i ambient 0),
`mw_vc_missing` (tryb wymagający kolorów bez kolorów – kolor domyślny 1). MWLit stosuje wszystkie trzy (vc_mode 2 –
emisja z kolorów), materiały Godota biorą kolory jako albedo tylko w trybie amb_diff. Skan danych gracza
(Morrowind, Tribunal, Bloodmoon BSA – 7320 NIF, odczyt bez zapisu): 553 × SrcIgnore (głowy itd. – bez zmian),
1 × SrcEmissive (`sky_clouds_01_no_tex.nif`, nieużywany), 0 × LightMode Emissive przy SrcAmbDif – dane
podstawowe po ponownej konwersji wyglądałyby tak samo; zmiana dotyczy modów. Konwersji danych gracza nie
uruchamiałem. Testy: `test_nif` (8 przypadków), `render_lit` (4 tryby wobec wzoru OpenMW).

### 17.5 MWLit etap 2 – postacie, ubrania, pancerze, broń, stworzenia (wdrożone)

Porównanie ujęciami postaci (OpenMW 0.51 ↔ port StandardMaterial3D ↔ port MWLit, ta sama klatka, aktor zamrożony):

| Ujęcie | Wynik |
|---|---|
| Wnętrze z migoczącymi świecami (Arrille's Tradehouse: Arrille, Raflod; `…-231120`) | MWLit wyraźnie bliżej: skóra i ubrania cieplejsze i jaśniejsze jak w OpenMW, StandardMaterial3D płaski i ciemniejszy |
| Dzień (Seyda Neen, 4 NPC; `…-230012`) | MWLit co najmniej tak samo blisko (Indrele: MAD środka 5,67 → 4,42; Eldafire: jasność 77,9 OpenMW, 75,2 → 77,5) |
| Noc (te same NPC; `…-231120`) | MWLit i StandardMaterial3D podobnie blisko OpenMW |
| Błotny krab – dzień z dwóch stron, noc (`…-232113`) | bez różnicy na niekorzyść |

Różnice pozy i położenia (aktor nad wodą, inny NPC w kadrze, drugi krab) wynikają z narzędzia/AI, nie z oświetlenia.
Domyślnie MWLit obejmuje teraz wszystkie modele poza `MWLit.EXCLUDED`: efektami zaklęć (`meshes/e/` – MWVfx
podmienia tekstury i włącza białe otoczenie na materiałach Godota) i modelami nieba (`meshes/sky_*` – wypiekane
własnym shaderem). Dostosowane: poświata zaklęć na materiale MWLit (tekstura, test alfa, strona, FOV pierwszej
osoby), wypiekanie nocnego nieba (`MWLit.albedo_texture`), przezroczystość aktora (`GeometryInstance3D.transparency`
działa z MWLit – sprawdzone). Pierwsza osoba (`rekordy/2026-12-17-233950`, fpcmp): wszystkie 10 ujęć, klucze
animacji w tych samych grupach co w OpenMW, bez błędów skryptów. Test: `test_glow` (+4).

### 17.6 Woda nocą (wykryte przy weryfikacji – rozwiązane)

Shader wody przeliczał scenę i kolory krzywą sRGB (`to_srgb`/`to_linear`), a port wyświetla L^(1/2,2): ciemne
wartości (kolor wody × otoczenie, dno) wychodziły jaśniejsze – nocą szara, matowa tafla bez odbić (16/255 wobec
7/255). Teraz potęga 2,2 jak reszta portu. Test: `render_water_gamma` (kolor wody 6/8/8 przy słabym otoczeniu –
przed poprawką 14/16/17).

### 17.7 Gra bez danych świata (wykryte przy weryfikacji – rozwiązane)

Uruchomienie bez danych (komunikat „No world data”) dawało błąd skryptu w każdej klatce (aktualizacja pochodni
bez środowiska). Poprawka w `main._update_torches`; test `test_no_data`. `run_tests.sh` uznaje teraz każdy
„SCRIPT ERROR” w logach testów za niezaliczenie (wcześniej test mógł przejść mimo błędu poza sprawdzanym miejscem;
pełny przebieg przed tą zmianą – 0 logów z błędami).

### 17.8 Obraz po wszystkich zmianach (RTX 5090, MAD wobec OpenMW 0.51)

| Ujęcie | 2026-12-15 (`…-171302`) | 2026-12-17 (`…-233405`, wnętrza `…-232629`) |
|---|---|---|
| Dzień | 4,46 | 3,66 |
| Świt | 3,22 | 1,23 |
| Noc | 4,43 | 0,92 |
| Deszcz | 5,86 | 5,81 |
| Chmury | 3,56 | 2,84 |
| Wnętrze 1 / 2 | 1,82 / 2,25 | 1,57 / 2,20 |

Deszcz: różnica w kroplach i kręgach (losowe). Bez błędów skryptów i shaderów w logach portu.

### 17.9 Zauważone, poza oświetleniem (otwarte)

Efekt rzucania ognia w 1. osobie przy kamerze poziomej (`rekordy/2026-12-17-233950/compare-target-start.jpg`) jest
w porcie większy i bliżej kamery niż w OpenMW; ten sam obraz w przebiegu z 2026-12-15 – nie jest to skutek zmian
oświetlenia (efekty zaklęć zostały przy materiałach Godota). § 13.4 sprawdzał kamerę skierowaną w dół. Do
zbadania jako następna pozycja etapu 10.

### 17.10 Testy

`tools/run_tests.sh --keep-going` (chmura, Xvfb + lavapipe) na końcowym kodzie (z poprawką wody): **126/126
zaliczonych**, bez błędów skryptów i ostrzeżeń puli Jolt; wcześniej na kodzie z MWLit etap 2 – 125/125. Przebieg
pośredni wykrył dwa testy niedostosowane do nowych typów uniformów (`test_sunglare`, `test_moons` – tarcza słońca
jako Vector4, kolor księżyca jako gamma) – poprawione testy, nie gra. Wyniki lavapipe nie są równoważne RTX 5090;
obraz na RTX – § 17.8.

## 18. Efekty rzucania w 1. osobie, bufor gamma, nocne niebo (2026-12-18, od `782f9e3ae1`)

Zlecenie: rozmiar i położenie efektu rzucania w 1. osobie, efekty przy różnym nachyleniu kamery i w ruchu, nocne
niebo (gwiazdy, księżyce), weryfikacja testów tarczy słońca i koloru księżyca, przegląd otwartych pozycji, pełna
regresja i porównania na RTX 5090 z analizą lokalnych różnic.

### 18.1 Efekt rzucania – przyczyny (wszystkie potwierdzone pomiarem na RTX 5090)

| # | Przyczyna | Skutek w porcie | Poprawka |
|---|---|---|---|
| 1 | Kamera 1. osoby tylko na wysokości węzła „Camera”, korzeń Bip01 z przesunięciem poziomym animacji | kamera 2,2 j. obok miejsca z OpenMW | kamera w węźle „Camera” we wszystkich osiach, ResetAccumRoot dla Bip01 (`cam_rel` 0,89/−0,96/124,71 wobec OpenMW 0,9/−0,96/124,71) |
| 2 | Cząsteczki NiBSParticleNode z flagą 0x80 w układzie świata | ślad zamiast obłoku przy emiterach krążących wokół postaci | układ lokalny węzła systemu, emisja w bieżącym punkcie emitera |
| 3 | Mieszanie w buforze liniowym (port) zamiast na wartościach gamma (OpenMW) | kule pomarańczowe i rozmyte zamiast nasyconych, żółtych | bufor w wartościach gamma – § 18.2 |
| 4 | Billboard cząsteczek bez zachowania skali | GrowFadeAffector bez skutku – każda cząsteczka cały czas w pełnym rozmiarze (kule ~2× za duże, szerokie smugi) | `billboard_keep_scale` w materiale cząsteczek (także w scenach wypieczonych) |
| 5 | Krzywa GrowFade z ułamkami obciętymi do 0,5 i gładkimi stycznymi | przy fade = czas życia (hand01) pełny rozmiar przez pół życia | iloczyn ramp jak GrowFadeAffector, liniowo |
| 6 | Losowość czasu życia wpisana w `randomness` (losowość chwili emisji) | wszystkie cząsteczki żyły L + V | `lifetime_randomness` |

Przebiegi fpcmp (`Raporty/mcp/rekordy/`): `2026-12-18-010818` (po buforze gamma: kolory jak w OpenMW, kule nadal za
duże), `…-011745` (po #4: rozmiar i smugi jak w OpenMW, kule trwały za długo), `…-012837` (po #5, #6: przebieg w
czasie zgodny – w 0,25 s obłok się rozpada, w 0,4 s zostają iskry jak w OpenMW). Czas animacji w chwili ujęcia:
port 0,054 s po „target start”, OpenMW 0,055 s.

### 18.2 Bufor sceny w wartościach gamma (`mw_gamma.gd`)

OpenMW nie używa bufora sRGB: tekstury, kolory i światło są wartościami gamma i na nich odbywa się mieszanie. Port
trzymał w buforze g^2,2 i pokazywał L^(1/2,2) – pojedyncza powierzchnia wychodziła tak samo, mieszanie nie
(0,3 + 0,3: OpenMW 0,6, port 0,41; 50 % bieli nad czernią: OpenMW 0,5, port 0,73). Teraz w trybie oświetlenia
„openmw” bufor zawiera wartości gamma, tablica korekcji wyjścia daje tożsamość. Shadery portu przełącza zmienna
globalna `mw_gamma`; materiały Godota (dekodują sRGB) są zastępowane MWLit – nowy wariant bez cieniowania,
billboardy (enabled/fixed Y/cząsteczki, ze skalą), wszystkie tryby mieszania, kontrolery materiału przepięte na
parametry (alfa i diffuse → `mat_diffuse`, emisja, tekstura, przesuw UV). Tryb „godot” i renderer Compatibility –
dotychczasowy bufor liniowy (bez zmian zachowania). Test `render_gamma` (15 sprawdzeń: kolor, mieszanie addytywne
i alfa, tekstura × kolor wierzchołka, billboard ze skalą, cząsteczki, kontroler alfa, bufor liniowy bez zmian);
`render_lit`, `render_fog`, `render_water_gamma`, `render_ripples`, `test_moons_render`, `render_night_sky`,
`render_sunglare` przechodzą w obu przestrzeniach bufora.

Obraz całej sceny po zmianie (RTX 5090, MAD wobec OpenMW 0.51, `zrzuty/2026-12-18-015502`):

| Ujęcie | § 17.8 | teraz | p95 kafli 32×32 | maks. kafel |
|---|---|---|---|---|
| Dzień | 3,66 | 3,03 | 9,9 | 61,4 |
| Świt | 1,23 | 1,18 | 3,4 | 14,3 |
| Noc | 0,92 | 0,88 | 2,8 | 10,3 |
| Deszcz | 5,81 | 5,54 | 22,3 | 39,9 |
| Chmury | 2,84 | 2,76 | 10,5 | 33,7 |
| Wnętrze 1 / 2 | 1,57 / 2,20 | 1,48 / 1,89 | 2,7 / 6,2 | 48,2 / 78,9 |

Maksymalne kafle: wnętrza – płomień w kominku (animacja), dzień – kępa trawy przy krawędzi, deszcz – krople.

### 18.3 Podgląd postaci (wykryte – rozwiązane)

Od fazy 2 MWLit modele w podglądzie (ekwipunek, kreator) brały słońce, otoczenie, światła punktowe i mgłę świata
gry. Teraz światło CharacterPreview (Inventory_Directional*, bez cieni i mgły) w kopiach materiałów podglądu.
Pierwsza wersja na parametrach instancji przepełniała globalny bufor instancji w świecie gry na RTX 5090
(18 907 błędów „Too many instances…”, niewidoczne ręce) – zastąpiona parametrami materiału. Test `render_lit` +1.

### 18.4 Kamera w górę, w dół i w ruchu

Nachylenie −0,5 (w górę) i ruch do przodu (`zrzuty`/`rekordy/2026-12-18-013306`, `…-014023`): efekty ognia, leczenia
i mrozu w tych samych miejscach ekranu co w OpenMW, ruch w obu silnikach o tę samą drogę (położenie aktora
−9284,8/−70815,1 wobec −9282,1/−70815,0). Scenariusz ruchu: `move` w żądaniu fpcmp (OpenMW: `controls.movement`
w onFrame – wcześniej playercontrols nadpisywał ruch i postać stała w obu silnikach). Szyja 1. osoby przy celowaniu:
współczynnik 1 jak w OpenMW, dłonie po obrocie szyi w tym samym miejscu względem kamery co przy kamerze poziomej
(−20,8/−21,5/−20,3 wobec −18,4/−20,1/−20,6). Poprawione przy okazji: chowanie broni nie jest celowaniem
(Unequipping < WeaponEquipped).

### 18.5 Nocne niebo

* Gwiazdy: przyczyna rozmycia była w rendererze (mapa sześcienna 1024 dla tekstury 512² oglądanej na ekranie
  1300 px) – rozmiar mapy z wysokości ekranu i FOV. Na RTX: jasność najjaśniejszej gwiazdy 132 wobec 171 w OpenMW
  (wcześniej 69 wobec 134); wykrytych gwiazd o ~15–35 % mniej (zależnie od zachmurzenia ujęcia). Dane źródłowe
  te same (tx_stars z instalacji gracza); pozostała różnica – podwójne próbkowanie (kopuła → mapa sześcienna →
  ekran) zamiast bezpośredniego z filtrowaniem anizotropowym. **Otwarte.**
* Księżyce przy tej samej dacie (`daysPassed` w kolejce ujęć – bez niego OpenMW i port miały różne dni i port
  pokazywał księżyc, którego w OpenMW nie było): położenie i faza zgodne. Rozmiar w porcie ~1,6× większy – profil
  referencyjny OpenMW nie ma zaimportowanego Morrowind.ini i używa domyślnych `Moons_Masser_Size` 55 /
  `Moons_Secunda_Size` 20, port – wartości z Morrowind.ini gracza 94 / 40 (jedyne różnice wartości fallbacków
  dotyczące obrazu). To różnica konfiguracji odniesienia, nie renderera; porównanie rozmiaru wymaga profilu
  referencyjnego z importem Morrowind.ini (decyzja użytkownika).
* Migotanie: przy stałej klatce nie zaobserwowane; nie mierzone sekwencją klatek.

### 18.6 Testy tarczy słońca i koloru księżyca

Sprawdzone z `sky.frag` OpenMW 0.51: `paintSun` używa tylko tekstury, kolor tarczy wchodzi wyłącznie do alfy;
`moonBlend = moonColor × shadowBlend`, `atmosphereFade` = (kolor nieba, przezroczystość), wartości gamma. Zmienione
testy opisują zachowanie OpenMW; błędem było mnożenie rgb tarczy przez kolor w porcie (poprawione).

### 18.7 Otwarte pozycje etapu 10

* Ręce 1. osoby w ujęciu 0,05 s po „target start” niżej niż w OpenMW o ~95 px (1080p) przy tym samym czasie
  animacji (0,054 / 0,055 s) i tych samych danych .kf (klucze liniowe); w 0,6 s zgodne. Przyczyna nieustalona.
* Kule rzucania w 0,05–0,15 s nieco mniejsze i ciemniejsze niż w OpenMW.
* Gwiazdy – § 18.5.
* Z wcześniejszych raportów bez zmian: chowanie broni po ostatnim rzuconym nożu (OpenMW 4,85 s, port 3,34 s),
  blok w 1. osobie bez porównania, gotowość magii (P3), NiGravity punktowe bez porównania obrazem.

### 18.8 Testy

`tools/run_tests.sh --keep-going` (chmura, Xvfb + lavapipe): **135/135 zaliczonych**, bez błędów skryptów.
Wyniki lavapipe nie są równoważne RTX 5090; obraz na RTX – § 18.1, § 18.2, § 18.4, § 18.5.

## 19. Domknięcie etapu 10: konfiguracja odniesienia, ręce i efekty 1. osoby, gwiazdy, blok, renderer Compatibility, długa sesja (2026-12-18, od `f7fd5e97a1`)

Zlecenie: profil OpenMW z importem Morrowind.ini i ujednolicenie konfiguracji, różnica położenia rąk 1. osoby
(~95 px), cząsteczki w pierwszych 0,15 s rzucania, gwiazdy (z analizą migotania), księżyce, chowanie broni po
ostatnim nożu, blok, gotowość magii, regresja bufora gamma (także tryb „godot” i renderer Compatibility), dłuższa
sesja na RTX 5090, przegląd raportów etapu 10, pełna regresja. Wszystkie pomiary obrazu – RTX 5090 (MCP
`openmw-rlf`: `fpcmp`, `capture`), testy – chmura (Xvfb + lavapipe).

### 19.1 Profil odniesienia z Morrowind.ini (pkt 1, 5)

* Nowy profil `official-ref-ini` (`OpenMW RLF/OpenMW/config/openmw-ref-ini/`): openmw.cfg profilu `official-ref`
  + 563 wpisy `fallback=` z Morrowind.ini gracza, pozostałe pliki (settings.cfg, input, shaders) bez zmian, osobny
  katalog danych użytkownika. Import jak `openmw-iniimporter`: `tools/MCP-openMW/scripts/ini_fallbacks.py`
  (lista kluczy z `importer.cpp`, cp1252, sekcje, komentarze, wartości wielokrotne). Morrowind.ini i konfiguracja
  gracza tylko czytane.
* Porównanie z `world/fallbacks.json` portu: 36 kluczy, których port nie ma (LightAttenuation_*, Map_Travel_*,
  PixelWater_*, Fonts_*, Blood_*) – żaden nie wpływa na obraz porównań; 7 tekstów Level_Up różni się spacją
  na końcu. Księżyce: Masser 94, Secunda 40 (domyślne OpenMW 55/20).
* **Ograniczenie:** serwer MCP `openmw-rlf` czyta profile przy starcie – nowy profil będzie widoczny po jego
  restarcie (prośba do użytkownika wysłana dwukrotnie). Do tego czasu pomiar rozmiaru księżyców z profilem
  `official-ref-ini` (pkt 5) **nie został wykonany**; pozostałe porównania mają ujednolicone dane, czas
  (`daysPassed`, godzina), pogodę, FOV i rozdzielczość (kolejka ujęć, żądanie fpcmp).
* Ustawienie odniesienia ważne dla animacji: `openmw-ref/settings.cfg` ma `[Game] smooth animation transitions =
  true` (domyślnie w OpenMW `false`) – § 19.2.

### 19.2 Ręce 1. osoby (pkt 2) – trzy przyczyny

| # | Przyczyna | Skutek | Poprawka |
|---|---|---|---|
| 1 | Brak płynnych przejść animacji (`AnimBlendController`, reguły `animations/animation-config.yaml`), włączonych w profilu odniesienia | przy „target start” ręce od razu w pozie rzucania – w OpenMW 0,25 s przejścia (sineOut) | `mw_anim_layers.gd`: przejścia przy zmianie aktywnego stanu (grupa, klucz startu) w grupie kości, reguły OpenMW 0.51 (szukane od końca, `*` na początku/końcu, `$`), 14 wygładzeń, modyfikator szkieletu przed obrotem szyi 1. osoby; ustawienie `smooth_animation_transitions` (domyślnie wyłączone jak w OpenMW; fpcmp i zrzuty MCP – jak profil odniesienia) |
| 2 | Podstawa animacji (AnimationPlayer) zawsze z Priority_Movement | stan z dołem WeaponLowerBody (blok, rzucanie) nie ruszał korzeniem i kręgosłupem stojącej postaci – kamera 1. osoby (węzeł „Camera”) przy bloku 1,3 j. zamiast 17 j. niżej | priorytet podstawy wg grupy jak `getIdlePriority` (bezczynność Default, idlesneak – dół SneakIdleLowerBody, idleswim – SwimIdle, skok – Jump, ruch – Movement) |
| 3 | Stan początkowy cząsteczek kuli dłoni (§ 19.3) liczony w pozie bez obrotu szyi | kula ~3 j. (≈ 100 px) nad dłonią zamiast za dłonią | § 19.3 |

Wynik (`rekordy/2026-12-18-080251`, znaczniki emiterów – `…-064342`, `…-064750`): w chwili „target start” dłonie
na tej samej wysokości i kula za dłonią jak w OpenMW; rzucanie na siebie – obraz praktycznie identyczny; blok –
kamera 120,1/107,95/114,39 wobec OpenMW 119,65/107,54/115,26 (0,1/0,32/0,83 s po „block start”). Czas animacji
w chwili ujęcia: port 0,026–0,036 s, OpenMW 0,029–0,055 s (zrzut OpenMW potrafi się spóźnić o klatkę – porównania
wg czasu animacji, nie nazwy ujęcia).

### 19.3 Cząsteczki w pierwszych 0,15 s rzucania (pkt 3)

* Przyczyna: OpenMW tworzy przy wczytaniu modelu cząsteczki zapisane w NIF (`handleParticleInitialState`; w
  układzie świata ustawiane w pierwszym przejściu aktualizacji – `InitWorldSpaceParticlesCallback`) – kula dłoni
  `hand01` ma od razu 46–47 cząsteczek w wieku 0–0,72 s. Port startował od pustego systemu.
* Konwerter: odczyt `NiParticleInfo` (wiek, czas życia, kod wierzchołka), `mw_particles.initial` (liczba, maks.
  i średni wiek – filtr jak OpenMW: `num_active`, czas życia > 0, kod < liczby wierzchołków); `VFX_CONVERTER`
  0.1.5. Port: `preprocess` = maks. wiek; restart systemu w chwili 0 efektu (także przed oknem emisji), dla efektu
  na kości – po aktualizacji szkieletu (`skeleton_updated`, po modyfikatorach). Przy pierwszej wersji (stan
  początkowy w _ready) kula zostawała ~100 px nad dłonią – znaleziona znacznikami emiterów na zrzutach.
* **Dane gracza:** za zgodą – ponownie przekonwertowane tylko `meshes/e/*.glb` (55 plików; kopia poprzednich
  w `MorrowindGoDot/base/.mwconv/kopia-meshes-e-2026-12-18`). Nowe GLB mają też pola konwertera etapu 10
  (materiał cząsteczek, `accel` grawitacji, `mw_color_mode`), które port już obsługiwał. Sceny wypieczone (.scn)
  tych modeli są starsze od GLB – gra wczytuje GLB (wypiekanie przy następnej konwersji). Modele spoza
  `meshes/e/` dostaną stan początkowy przy kolejnej konwersji (wersja VFX obejmuje też pociski).
* Pomiar (piksele kuli w dolnej połowie ekranu, ten sam czas animacji): przed – port 5,7 tys. wobec 8,8 tys.
  (OpenMW) przy 0 s; po – kula w tym samym miejscu i podobnej wielkości (rzucanie na siebie: 8,4 tys. / 6,6 tys.,
  21,0 tys. / 22,0 tys.); dla „target” liczba zależy od zasłonięcia przez dłoń i dokładnej klatki.

### 19.4 Gwiazdy i migotanie (pkt 4)

* Hipoteza podwójnego próbkowania potwierdzona: kopuła nocy → mapa sześcienna → ekran rozmywała gwiazdy.
  Teraz mapy sześcienne zawierają tylko współrzędne UV kopuły (dwie mapy RGBAH), a tekstura gwiazd jest próbkowana
  bezpośrednio (`textureGrad` z pochodnymi UV z zawijaniem, mipmapy, filtrowanie anizotropowe, przestrzeń gamma
  jak reszta nieba); rozdzielczość map pośrednich nie ogranicza już ostrości.
* Wykrywanie gwiazd (maksima lokalne ponad tło, `stars.py`): przed (`zrzuty/2026-12-18-020308`) port
  1552/454 gwiazd (kontrast > 12/> 30) wobec 2076/706 w OpenMW, po (`…-070156`) 2049/806 wobec 2109/734
  i 2928/1093 wobec 3245/1044; średni kontrast 34 / 32.
* Migotanie: sekwencja 6 klatek w jednym procesie z obrotem kamery o 0,0005 rad na klatkę (`--shot-sequence`,
  `port_settings.shot_sequence`): liczba gwiazd stała (1335 → 1331), 68–85 % gwiazd zachowuje kontrast > 30,
  zmienność kontrastu (mediana / p90) 0,21 / 0,41 przy przesunięciu o ułamek piksela – bez skoków liczby.
  **Ograniczenie:** OpenMW w narzędziu MCP robi jedno ujęcie na uruchomienie, a kopuła nocy ma inny obrót przy
  każdym starcie – sekwencji odniesienia z OpenMW nie da się zebrać bez nowego scenariusza.

### 19.5 Chowanie broni, blok, gotowość magii (pkt 6)

* Wpisy § 18.7 o nożu i gotowości magii były nieaktualne (rozwiązane w § 14). Ponowna weryfikacja
  (`rekordy/2026-12-18-073209`): nóż – „unequip stop” pięści 4,850 s (OpenMW 4,844), gwiazdka 4,848 (4,841),
  koniec gotowości magii 4,942 (4,945).
* Blok: nowy scenariusz fpcmp (`shield`, `block`) – udany blok po 0,2 s gotowości; OpenMW przez
  `playBlendedAnimation('shield', …)` z priorytetami `refreshHitRecoilAnims`. Błąd scenariusza: tarcza nie trafiała
  do ekwipunku OpenMW (`ipairs` kończył listę na braku amunicji) – poprawione. Błąd portu – § 19.2 #2.
  Po poprawce kamera i tarcza zgodne (§ 19.2).

### 19.6 Bufor gamma – regresja (pkt 7)

Tryb „openmw”, RTX (`zrzuty/2026-12-18-071843`, MAD / p95 kafli): dzień 3,05 / 10,0, świt 1,18 / 3,4, noc
0,87 / 2,9, deszcz 5,46 / 22,1, chmury 2,76 / 10,5, wnętrza 1,41 / 2,8 i 1,80 / 6,0 – jak w § 18 (bez regresji;
przezroczystość, addytywne, woda, pogoda, światła dynamiczne we wnętrzach w tych ujęciach).

* Tryb „godot” (`lighting_model`): dzień 13,2, wnętrze 3,4 – zgodnie z założeniem trybu (oświetlenie Godota,
  nie OpenMW), bez błędów.
* Renderer Compatibility – wykryte i naprawione: teren bez emisji i ze światłem otoczenia/odbiciami Godota
  (`ambient_light_disabled` wyłącza tam też EMISSION) i brak mgły (efekt kompozytora niedostępny, mgła środowiska
  nie liczy jak fog.glsl) – dzień MAD 22,1. Teraz w Compatibility bufor gamma (bez tablicy LUT), słońce w emisji,
  mgła fog.glsl w shaderach MWLit i terenu (`CURRENT_RENDERER`), bez światła otoczenia i odbić: dzień 4,91, wnętrze
  5,58, noc 6,43. Noc ciemniejsza: renderer Compatibility zaniża wartości poniżej ~0,1 (0,05 → 0,028) – cecha
  renderera (pomiar § 18), w Forward+ nie występuje. Zrzuty z innym rendererem: `port_settings.rendering_method`.
* Okno zrzutu 1152×648 zamiast 1920×1080 (powtarzalne): rozmiar ustawiany przez DisplayServer nie zmieniał rozmiaru
  węzła Window – obszar widoku zostawał 1152×648. Teraz przez węzeł Window (min/max/rozmiar).

### 19.7 Dłuższa sesja na RTX 5090 (pkt 8)

Nowe narzędzie `godot/tools/soak_session.tscn` (uruchamiane przez MCP Godota, okno bez fokusu, profil i zapisy
w `user://soak`): 12 min, 16 odwiedzin 8 miast i 5 wnętrz, marsz z obrotem, wiersz co 5 s.

* Błędy skryptów i shaderów: 0; pauz (okna) 0; kod wyjścia 0.
* Pamięć statyczna: 1091 MB na starcie, 2051 MB maks. po pierwszym przejściu wszystkich miejsc, przy ponownych
  odwiedzinach Seyda Neen i Balmory 2032–2033 MB (bez dalszego wzrostu – pamięć podręczna modeli); VRAM 402 → 660 MB.
* FPS: średnio 106, typowo 50–90 w miastach; spadki do 1–7 FPS w klatkach wczytywania komórek po podróży.
* Ostrzeżenia: „owner inconsistent” przy odświeżaniu cząsteczek scen wypieczonych – naprawione; nawigacja Godota
  (zaokrąglenie wymiarów agenta, krawędzie siatki) – ostrzeżenia silnika; przy wyjściu niezwolnione RID nawigacji
  (tylko zamknięcie procesu).

### 19.8 Przegląd raportów etapu 10 (pkt 9)

Pozycje oznaczone wcześniej jako rozwiązane, sprawdzone ponownie: nóż i gotowość magii (§ 14, potwierdzone
§ 19.5), okno zrzutu (§ 18, wróciło – naprawione u źródła § 19.6), obraz całej sceny (§ 18.2 – bez regresji),
efekty rzucania (§ 18.1 – zgodne, pozostała różnica wyjaśniona w § 19.2/§ 19.3), gwiazdy (§ 18.5 – zamknięte),
woda, pogoda, wnętrza (MAD jak w § 17–18). § 18.7 – wszystkie pozycje rozwiązane poza porównaniem rozmiaru
księżyców (§ 19.1, wymaga restartu serwera MCP).

### 19.9 Testy

`tools/run_tests.sh --keep-going` (chmura, Xvfb + lavapipe): **136/136 zaliczonych**, bez błędów skryptów; nowe
sprawdzenia: stan początkowy cząsteczek (konwerter, `test_controllers`, `test_spell_vfx` – także efekt na kości),
priorytet podstawy, reguły i wygładzenia przejść, płynne przejście na szkielecie (`test_anim_layers`), efekty
1. osoby z własną głębią (`test_first_person`), UV gwiazd (`render_night_sky`), `render_gamma` w Compatibility.
Wyniki lavapipe nie są równoważne RTX 5090 – obraz i animacje na RTX: § 19.2–19.7.

### 19.10 Otwarte

* Pomiar rozmiaru księżyców z profilem `official-ref-ini` – po restarcie serwera MCP `openmw-rlf` (użytkownik).
* Renderer Compatibility: ciemne wartości poniżej ~0,1 zaniżone przez renderer (noc MAD 6,4).

## 20. Domknięcie etapu 10: księżyce, sceny wypieczone, gwiazdy, renderer Compatibility, wydajność wczytywania, zgodność konfiguracji (2026-12-18, od `bb2b108789`)

Zakres (polecenie z 2026-12-18 09:39): rozmiar księżyców z profilem `official-ref-ini`, ponowne wypieczenie 55 modeli
efektów z porównaniem scen, różnica liczby gwiazd i ich stabilność, ciemne wartości w rendererze Compatibility,
spadki do 1–7 FPS przy podróży i wczytywaniu, zgodność konfiguracji obu silników w testach i porównaniach, audyt
końcowy, pełna regresja i RTX 5090. Wszystkie pomiary obrazu i wydajności – RTX 5090 użytkownika (okno bez fokusu,
`--no-focus`, profil i zapisy gry w `user://soak` / tymczasowych profilach MCP); testy automatyczne – chmura
(Xvfb + lavapipe, nie są równoważne RTX).

### 20.1 Rozmiar księżyców (pkt 1) – zgodny

Ujęcia `zrzuty/2026-12-18-094016` (`official-ref-ini` ↔ port, dzień 1, 23:00, kamera na niebo): średnica Massera
367 px w OpenMW, 372 px w porcie (+1,4 %), położenie to samo, korelacja tekstury 0,79 (różnice: chmury i cieniowanie
fazy). Dawna różnica ~1,6× wynikała z wartości zastępczych 55/20 zamiast 94/40 z Morrowind.ini (§ 19.1).

### 20.2 Sceny wypieczone 55 modeli efektów (pkt 2) – zgodne z GLB

* Logika wypiekania wydzielona do `scripts/mw/mw_baker.gd` (wspólna dla `tools/bake_models.gd` i nowego
  `tools/bake_session.tscn`, uruchamianego przez MCP Godota z `res://tools/bake_config.json`, bez argumentów CLI).
* `bake_session` po wypieczeniu porównuje każdą scenę `.scn` z modelem GLB wczytanym przez `MWModelCache`: drzewo
  węzłów, przekształcenia, siatki, materiały, parametry CPUParticles3D, metadane.
* Wynik na RTX: 55 modeli, 0 błędów, 329 tekstur użytych ponownie, **0 różnic struktury i parametrów**.
  Kopie poprzednich scen: `MorrowindGoDot/base/.mwconv/kopia-meshes-e-2026-12-18/baked/` (poza repozytorium).
* Obraz: fpcmp `rekordy/2026-12-18-094842` (sceny) ↔ `…-080251` (GLB) – liczby pikseli poświaty w tym samym zakresie;
  różnice MAD do ~7 wynikają z losowości cząsteczek i chwili ujęcia, nie z wypiekania.

### 20.3 Gwiazdy (pkt 3) – różnica liczby wyjaśniona, migotania brak

* Dopasowanie gwiazd przy tym samym obrocie kopuły (`starmatch2.py`, ujęcia § 20.1, `--star-roll` z OpenMW):
  położenia identyczne (przesunięcie 0), 63–73 % gwiazd sparowanych, stosunek kontrastu sparowanych 1,0–1,19
  (mediana). Gwiazdy niesparowane to w obu silnikach głównie najsłabsze (kontrast 12–20 – próg detekcji), a gwiazdy
  tylko w porcie leżą tam, gdzie w OpenMW jest gęstsza chmura (tło 20–22 wobec 15–16). Chmury są inne przy każdym
  uruchomieniu – **różnica liczby wynika z chmur i progu, nie z renderowania gwiazd**.
* Sekwencja 30 klatek w jednym procesie (`m-seq30`, `zrzuty/2026-12-18-112344`, obrót 0,0002 rad/klatkę, nowy
  `flicker3.py` – dopasowanie gwiazd między kolejnymi klatkami): gwiazd o kontraście > 30: 1260–1307 (±2 %),
  > 12: 3069–3139; **99,2 % gwiazd (min. 98,8 %) obecnych w następnej klatce**, stosunek kontrastu p10/p50/p90
  0,74 / 0,98 / 1,27. Bez skoków liczby ani znikania gwiazd.
* Bez dopasowanego obrotu (ujęcie `m-seq30`): OpenMW 2751, port 3139 gwiazd (> 12) – zgodnie z powyższym.

### 20.4 Renderer Compatibility (pkt 4) – przyczyna znaleziona i naprawiona

* **Przyczyna:** w `drivers/gles3/shaders/scene.glsl` Godot zamienia ALBEDO/EMISSION przybliżeniem
  `srgb_to_linear` (wielomian 3. stopnia), a na końcu stosuje inne przybliżenie `linear_to_srgb`
  (`1,055·c^0,4167 − 0,055`); to samo w `sky.glsl`. Te dwa przybliżenia nie są wzajemnie odwrotne przy małych
  wartościach: 0,05 → 0,0275, 0,02 → 0. Nie jest to ograniczenie technologiczne, tylko para niezgodnych wzorów.
* **Poprawka:** `shaders/mw_compat.gdshaderinc` – `mw_display()` odwraca oba przybliżenia (dokładna odwrotność
  `linear_to_srgb`, potem 3 kroki Newtona na wielomianie); w Forward+ funkcja nic nie zmienia. Użyta w MWLit
  (EMISSION/ALBEDO), terenie, niebie, wodzie i wodzie prostej. Pomiar: 0,01 → 0,0078, 0,05 → 0,051 (wcześniej 0,0275).
  W Compatibility mgła MWLit liczona w shaderze (bez kompozytora) – `fog_effect` ignorowany.
* RTX (`zrzuty/2026-12-18-112344`, port Compatibility ↔ OpenMW): noc MAD **0,96** (było 6,43), ciemne piksele
  8,76 wobec 9,16 w OpenMW (Forward+ 9,02); wnętrze 1,65 (było 5,58); dzień 2,47 wobec ujęcia dziennego OpenMW
  (było 4,91). Ujęcie OpenMW „m-dzien-compat” różniło się od „m-dzien” (te same ustawienia) o MAD 8,0 – na jednym
  brak statku (zmienność OpenMW między uruchomieniami), dlatego porównanie dnia z ujęciem „m-dzien”.
* Testy: `render_lit.gd --gamma` w Compatibility w `run_tests.sh`; `render_gamma`, `render_night_sky` w obu rendererach.

### 20.5 Wydajność podróży i wczytywania (pkt 5)

Narzędzie: `scripts/mw/mw_load_prof.gd` (`--load-prof=1`, `--load-prof-out`): części wczytania komórek (budowa,
referencje wg typu, NPC z podziałem na szkielet/części/animacje, modele: odczyt sceny, materiały, instancje, teren,
nawigacja, flora, daleki ląd) i 30 klatek po wczytaniu (czas klatki, GPU, procesor renderowania, kompilacje potoków,
proces, fizyka, nawigacja, daleki ląd, części `--perf` > 2 ms). `soak_session` zapisuje `cellprof.jsonl`,
`perf.jsonl`, `soak.jsonl` w `godot/tools/soak_out*/` (ignorowane przez git).

**Wykryte wąskie gardła i poprawki** (każda zmierzona na RTX przed i po):

| # | Przyczyna | Pomiar przed | Poprawka | Po |
|---|---|---|---|---|
| 1 | `build_npc_rec` czytał i parsował `.anim.json` (xbase_anim 6,0 MB, animkna 7,2 MB, 1st 3,3 MB) przy **każdym** NPC, choć biblioteka animacji była już w pamięci | 8,4 s na 13 NPC w pierwszej serii | dokumenty czytane tylko przy budowie biblioteki (także wilkołak i stworzenia dwunożne); test `anim_doc_reads` | 4,5 s (zostaje budowa bibliotek) |
| 2 | budowa biblioteki animacji z dokumentów (setki klipów) 1–3 s na budowę w każdej sesji | `npc.anim_library` 2,9–5,4 s | pamięć podręczna bibliotek na dysku `user://anim_cache` (klucz: pliki źródłowe + czasy modyfikacji + źródło kodu budującego), zapis atomowy, `--anim-cache=0` wyłącza; test zgodności biblioteki z dysku | 0,1–0,3 s |
| 3 | kawałek dalekich obiektów budowany w całości w jednej klatce | do 500 ms klatki, ~134 ms na kawałek | `MWObjectPaging.prepare_step` – dane komórek i modele kawałka z limitem czasu klatki, dokończenie w kolejnych | maks. 22–50 ms |
| 4 | nawigacja: nowa komórka wypiekana z niepełnymi sąsiadami, potem sąsiedzi ponownie po każdej kolejnej | do kilkunastu odczytów geometrii na serię 9 komórek | `begin_batch/end_batch` – każda komórka raz po serii; test | 0,11–0,33 s na serię |
| 5 | (liczba rdzeni − 1) wypieków nawigacji naraz zajmowało pulę wątków (Jolt czekał) | 15–40 FPS przez ~15 s po wejściu do wnętrza, krok fizyki 9 ms | 1 wypiek naraz jak `[Navigator] async nav mesh updater threads = 1` (`--nav-threads`) | bez okna spadku |
| 6 | **spirala kroków fizyki:** Godot wykonuje do 8 kroków na klatkę; po długiej klatce wczytywania gra zostawała na 133 ms (7,5 FPS) na stałe – właściwe źródło „1–7 FPS po podróży” | Vivec: 7,5 FPS przez kilkadziesiąt s (2 z 2 przebiegów) | kroki na klatkę jak `PhysicsTaskScheduler::calculateStepConfig` (2; 1 gdy krok ≥ 0,95 czasu kroku; ceil(1/koszt) ≤ 10 gdy < 0,5; koszt – średnia krocząca); test | Vivec 33–70 FPS bez spirali |
| 7 | skrypty (5,5 MB) i dialogi (24 MB) JSON parsowane przy pierwszym użyciu – pierwsza klatka po wczytaniu i pierwsze najechanie na NPC (podpowiedź z imieniem) | skrypty 554 ms w 30 klatkach po pierwszym wczytaniu | wczytywanie w tle (WorkerThreadPool) od startu gry; test | 282 ms (zostaje praca skryptów) |
| 8 | `MWModelCache` dopisywał błąd „brak pliku” przy każdej scenie wczytanej z `baked/` | lista błędów rosła z każdym modelem | warunek `elif ps == null`; test | 0 fałszywych błędów |
| 9 | przy wyjściu niezwolnione regiony i mapy nawigacji (RID leaked) | 1 region, 4 mapy | `clear_all` obejmuje wszystkie słowniki regionów, `_exit_tree` | – |

Wczytywanie w tle (jak CellPreloader): pierścień komórek za siatką wczytanych i komórki za drzwiami w promieniu
1000 j. (`[Cells] preload doors`) – dane komórki (JSON) po jednej na klatkę, modele przez ResourceLoader w wątkach
(najwyżej 2 żądania naraz, `prefetch_concurrency`, kolejka; `--preload-models=0` wyłącza). Spadek Vivec do 6–7 FPS
przypisałem najpierw wczytywaniu w tle – przebieg z wyłączonym wczytywaniem modeli też wpadł w 7,5 FPS, przebieg
z limitem 2 kroków fizyki nie; po poprawce #6 wczytywanie modeli w tle nie zmienia FPS w Vivec (49–69 FPS,
`soak_out_vivec_prefetch_adaptive`), a skraca wczytanie Balmory z 2,15 do ~1,0 s, więc zostaje włączone.

**Wyniki na RTX** (`godot/tools/soak_out_run2` – przed, `soak_out_run13_final` – kod końcowy; 6 min, 8 miejsc
i 5 wnętrz; czas hosta zmienny ±30 % między przebiegami):

| Wczytanie | przed | po |
|---|---|---|
| pierwsza seria zewnętrzna (9 komórek, Seyda Neen) | 11,8 s | 2,24 s |
| Balmora (9 komórek) | 13,0 s | 1,08 s |
| Vivec (9 komórek) | 4,5 s | 0,69 s |
| Ald-ruhn (9 komórek) | 3,0 s | 0,78 s |
| wnętrza | 0,26–6,1 s (Gildia Magów 6,1 s) | 0,05–0,21 s |
| klatki > 50 ms w 30 klatkach po serii zewnętrznej | 20–29 | 2–5 |
| FPS sesji: najniższa próbka 5 s / średnia | 2 / 104 | 24 / 144 |
| błędy przy wyjściu (RID nawigacji) | 2 | 0 |

Klatki samego wczytania (0,6–2,8 s) są pod ekranem wczytywania, jak w OpenMW (`Scene::changeCellGrid`). Stały koszt
Vivec (~20 ms, 220 aktywnych mikserów animacji): test A/B (`--perf-ab=anim`) nie pokazał zależności od animacji;
główne składniki – skrypty 2,9 ms, AI 1,4 ms, magia 1 ms, reszta silnika. Pamięć: 1075 → 1838 MB maks., druga
połowa sesji +256 MB przy odwiedzaniu nowych miejsc (pamięć podręczna modeli), bez wzrostu przy powtórkach.

### 20.6 Zgodność konfiguracji obu silników (pkt 6)

Wykryte niezgodności (porównania używały stałych narzędzia zamiast ustawień profilu OpenMW):

* zrzuty: zasięg trawy portu 90 m wobec 4000 j. (57,15 m) w profilu; fpcmp – sztywny zasięg widzenia; ustawienia
  portu zawsze z `official-ref`, nawet przy porównaniu z `official-ref-ini`;
* porównania AI i podróży: port bez ustawień (np. płynne przejścia animacji wyłączone, gdy profil ma włączone).

Poprawki (`profiles.py`, `capture.py`, `fpcmp.py`, `aicmp.py`, `travelcmp.py`, `fp_compare.gd`): ustawienia portu
zawsze z profilu OpenMW przebiegu (`ref_profile` = profil planu), nowe klucze: płynne przejścia, daleki teren,
zasięg widzenia i trawy (j. → m), small feature culling, Groundcover (włączenie, gęstość, zasięg), anizotropia,
woda (shader, rtt size, rain ripple detail), trudność, zasięg przetwarzania aktorów. Sprawdzone po restarcie serwera
MCP: `settings-m-dzien.json` przebiegu `…-112344` ma `grass_distance` 57,15, `view_distance` 468,173,
`distant_terrain`, `difficulty` 0, `actors_processing_range` 7168. Testy pytest: 4 nowe (85 zaliczonych).

**Błąd portu ujawniony przez zgodną konfigurację:** przy zasięgu trawy 57 m port nie rysował trawy na brzegu w ujęciu
dziennym. Przyczyna: zasięg widoczności był ustawiony na cały MultiMesh komórki (odległość do środka komórki), a OpenMW
odcina każdą kępę osobno (`groundcover.vert`: `length(gl_ModelViewMatrix * position) > groundcoverFadeEnd`).
Poprawka: odcięcie na kępę w shaderze MWLit (`groundcover_fade_end`), w trybie bez MWLit – zanikanie obiektu na
instancję; MultiMesh ukrywany dopiero dalej niż zasięg + 0,75 komórki. Po poprawce trawa na brzegu jak w OpenMW
(`zrzuty/2026-12-18-113717`); test `test_flora`.

### 20.7 Obraz – regresja końcowa (RTX, `zrzuty/2026-12-18-112344` i `…-113717`, MAD wobec OpenMW)

dzień 3,66, świt 1,24, noc 0,83, deszcz 5,67, chmury 2,80, wnętrza 1,60 / 2,01, Compatibility: dzień 4,04 (2,47
wobec „m-dzien”), noc 0,96, wnętrze 1,65; tryb „godot”: dzień 7,8, wnętrze 3,6 (założenie trybu). Wartości jak
w § 19.6 lub lepsze; bez błędów skryptów i shaderów.

### 20.8 Audyt końcowy etapu 10 (pkt 7)

Przejrzane pozycje otwarte § 18.7, § 19.10 i listy z poleceń etapu: księżyce (§ 20.1), Compatibility (§ 20.4),
gwiazdy (§ 20.3), sceny wypieczone (§ 20.2), spadki FPS (§ 20.5), konfiguracja porównań (§ 20.6) – zamknięte.
Nowe błędy wykryte w tej części (fałszywe błędy modeli, wyciek RID nawigacji, spirala fizyki, zasięg trawy)
naprawione w tym samym etapie. Ograniczenia, które zostają (nie są błędami portu):

* OpenMW w narzędziu MCP robi jedno ujęcie na uruchomienie; chmury i obrót kopuły różnią się między uruchomieniami,
  więc sekwencji gwiazd z OpenMW nie ma (porównanie liczby – przy dopasowanym obrocie, § 20.3).
* Wyniki lavapipe nie są równoważne RTX 5090; pełna zgodność sprzętowa potwierdzona tylko w zakresie ujęć i sesji
  opisanych w § 20.4–20.7.
* Pamięć podręczna bibliotek animacji (`user://anim_cache`) nie jest automatycznie czyszczona – nowe pliki powstają
  tylko po zmianie kodu budującego bibliotekę lub danych animacji.

### 20.9 Testy

`tools/run_tests.sh --keep-going` (chmura): **137/137 zaliczonych** na kodzie końcowym; pytest MCP 85/85. Nowe
sprawdzenia: wspólna biblioteka bez ponownego odczytu dokumentów i rekordy w tle (`test_npc_weapon_anim`), pamięć
podręczna bibliotek (`test_anim_loop`), sceny wypieczone bez fałszywych błędów i kolejka wczytywania w tle
(`test_bake`), przygotowanie kawałka po kawałku (`test_object_paging`), seria wypieków i jeden wypiek naraz
(`test_navmesh`), komórka za drzwiami i kroki fizyki (`test_transition`), zasięg trawy na kępę (`test_flora`),
`render_lit --gamma` w Compatibility, ustawienia z profilu OpenMW (`test_aicmp`, `test_fpcmp`).
