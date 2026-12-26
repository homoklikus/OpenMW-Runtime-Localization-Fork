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
Około 80 modeli (cząstki, billboardy) konwerter odświeży przy następnej konwersji z programu startowego. Gra działa też
bez tego.

### Czego nie ma
* `NiPlanarCollider` – używa go tylko model iskier `light_sotha_sparks`.
* Miękkie cząstki, `clustered lighting` i inne ustawienia z grup C–E spisu, które zależą od silnika OSG.

### Sprawdzenie
Pełna regresja: 238 kroków; 237 zaliczonych za pierwszym razem. `test_weather` oczekiwał wnętrz bez cieni, a w 0.52
domyślnie rzucają tam cień aktorzy i gracz; po uwzględnieniu tego test przechodzi. Objazd 9 komórek na RTX 5090: 0 błędów
i wycieków. Balmora na RTX 5090, 1920×1080 z modem testowym Lua: najlepszy wynik 15,2 ms
na klatkę, przed etapem C 14,7 ms. Komputer był wtedy zajęty innymi programami, a rozrzut między przebiegami sięgał
kilku ms, więc pomiar nie rozstrzyga, czy różnica jest prawdziwa.
