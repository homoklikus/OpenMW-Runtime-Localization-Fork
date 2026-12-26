# Dostosowanie portu do OpenMW 0.52

## Etap A – API Lua i wbudowane skrypty (2026-12-26)

Rdzeń Lua (`gdextension_lua`) jest zbudowany z plików OpenMW 0.52.0 (tag `openmw-0.52.0`, commit przypięty w
`tools/build_mw_lua.sh`), a gra używa wbudowanych skryptów z tego wydania. Rozgrywka bez modów Lua nadal działa na
mechanikach GDScript, w większości według OpenMW 0.51 – to zakres etapu B.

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
* `core.API_REVISION` = 129 (OpenMW 0.52: 167). Numer wzrośnie razem z mechanikami etapu B. Mod, który wymaga wyższego
  numeru, wyłączy się albo użyje starszej gałęzi.
* `openmw.content`: nie można dodać nowego atrybutu ani umiejętności; próba kończy się jawnym błędem.
* Rzut składnika, czary, efekty i AI w części C++ (`mwmechanics`) – według 0.51 do czasu etapu B.

## Dalej
* **Etap B** – walka, AI, pociski, magia (`mwmechanics`), z porównaniami na danych gry; potem `API_REVISION`.
* **Etap C** – obraz i ustawienia.
