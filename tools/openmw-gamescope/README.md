# Porównania z OpenMW na komputerze z kartą graficzną, bez ekranu użytkownika (gamescope)

`Xvfb` – zamiennik polecenia Xvfb: `gamescope --backend headless` z własnym Xwayland, widocznym jako ekran `:N`.
OpenMW i port renderują na karcie (np. RTX 5090), a wejście (XTest), fokus i okna zostają w środku, więc sesja
użytkownika nie jest dotykana. Narzędzia `tools/openmw-xvfb` i `tools/lua_compare.py` działają bez zmian, gdy ten
katalog jest pierwszy w PATH.

```
export PATH="$PWD/tools/openmw-gamescope:$PATH" OMW_NATIVE=1 OMW=<katalog z openmw-0.51.0-Linux-64Bit, cfg, pylib>
export DATA=<konwersja> GODOT=<binarka Godota>
tools/openmw-gamescope/cases.sh WYNIKI 5 tools/openmw-xvfb/mwscript_cases/*.json   # 5 – liczba równoległych
```

`cfg/openmw` – kopia konfiguracji z `data=` wskazującym „Data Files” gracza (tylko odczyt). Zrzuty i wyniki zostają
lokalnie. Pod gamescope okna są przekierowane, dlatego zrzut robi się z okna, nie z ekranu głównego.
