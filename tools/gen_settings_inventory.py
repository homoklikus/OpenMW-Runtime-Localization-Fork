#!/usr/bin/env python3
"""Inwentaryzacja ustawień OpenMW (files/settings-default.cfg) względem portu → docs/USTAWIENIA-OPENMW.md.

Użycie: gen_settings_inventory.py ŚCIEŻKA/settings-default.cfg [--out docs/USTAWIENIA-OPENMW.md]
Kategoria A jest sprawdzana w kodzie (klucz ustawienia musi występować w godot/scripts); pozostałe są opisane ręcznie
w tabelach niżej, a ustawienie bez opisu kończy program błędem – nowa wersja OpenMW nie przejdzie niezauważona.
"""
import argparse, collections, glob, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
# ustawienie OpenMW → klucz portu, gdy nazwy się różnią
ALIAS = {
    "Camera/viewing distance": "view_distance", "Camera/field of view": "fov", "Camera/first person field of view": "first_person_fov",
    "Cells/preload enabled": "preload", "Fog/radial fog": "fog_radial", "Fog/exponential fog": "fog_exponential",
    "Fog/sky blending": "fog_sky_blending", "Fog/sky blending start": "fog_sky_blending_start", "GUI/scaling factor": "gui_scaling_factor",
    "Input/camera sensitivity": "mouse_sensitivity", "Input/invert x axis": "invert_x", "Input/invert y axis": "invert_y",
    "Video/resolution x": "resolution", "Video/resolution y": "resolution", "Video/vsync mode": "vsync", "Video/framerate limit": "max_fps",
    "Water/shader": "water_shader", "Water/refraction": "water_refraction", "Water/rtt size": "water_rtt_size", "Water/reflection detail": "water_reflection_detail",
    "Shadows/enable shadows": "shadows", "Shadows/actor shadows": "shadow_actors", "Shadows/player shadows": "shadow_player",
    "Shadows/terrain shadows": "shadow_terrain", "Shadows/object shadows": "shadow_objects", "Shadows/enable indoor shadows": "indoor_shadows",
    "Shadows/shadow map resolution": "shadow_map_resolution", "Shadows/maximum shadow map distance": "shadow_distance",
    "HUD/mouse emulation cursor": "mouse_emulation_cursor", "Groundcover/enabled": "grass", "Groundcover/density": "grass_density",
    "Groundcover/rendering distance": "grass_distance", "Shaders/classic falloff": "lighting_model",
    "Post Processing/enabled": "post_processing", "Saves/character": "saves_character", }
# B – port robi to samo własnym mechanizmem albo stale, wartości nie da się zmienić bez zmiany kodu
B = {
    "Cells/preload num threads": "wątki WorkerThreadPool Godota", "Cells/preload exterior grid": "zawsze (MWCellAhead, MWModelCache)",
    "Cells/preload doors": "modele komórki za drzwiami wczytywane z wyprzedzeniem", "Cells/preload distance": "stała odległość w MWCellAhead",
    "Cells/preload instances": "węzły komórki budowane poza drzewem sceny", "Cells/prediction time": "MWCellAhead liczy najbliższą granicę",
    "Cells/target framerate": "stały budżet czasu na klatkę", "Fog/sky rtt resolution": "kolor nieba liczony w shaderze mgły",
    "Terrain/composite map level": "warstwy terenu w jednym shaderze", "Terrain/composite map resolution": "jw.",
    "Terrain/max composite geometry size": "jw.", "Terrain/object paging active grid": "komórki aktywne z łączeniem siatek (MWStaticMerge)",
    "Terrain/object paging merge factor": "stały próg łączenia", "Terrain/object paging min size merge factor": "jw.",
    "Terrain/object paging min size cost multiplier": "jw.", "Terrain/water culling": "odrzucanie zasłoniętych przez Godota",
    "Input/joystick dead zone": "stała 0,1 (wartość domyślna)", "Input/grab cursor": "mysz przechwycona w grze, zwalniana w oknach i po utracie fokusu",
    "Input/gamepad cursor speed": "stała prędkość domyślna", "GUI/keyboard navigation": "zawsze włączona",
    "Shadows/number of shadow maps": "podział PSSM Godota",
    "Shadows/shadow fade start": "Godot", "Shadows/split point uniform logarithmic ratio": "Godot", "Shadows/split point bias": "Godot",
    "Shadows/minimum lispsm near far ratio": "Godot nie używa LiSPSM",
    "Shadows/polygon offset factor": "shadow_bias Godota", "Shadows/polygon offset units": "shadow_bias Godota",
    "Shadows/normal offset distance": "shadow_normal_bias Godota", "Shadows/use front face culling": "Godot", "Shadows/compute scene bounds": "Godot",
    "Lua/instruction limit per call": "stały limit równy domyślnemu", "Lua/memory limit": "stały limit równy domyślnemu",
    "Lua/small alloc max size": "stała równa domyślnej", "Lua/gc steps per frame": "stała równa domyślnej",
    "Lua/lua profiler": "pomiar czasu skryptów przez --perf=1", "Lua/lua num threads": "skrypty w wątku gry (wynik jak przy 0)",
    "Sound/buffer cache min": "bufory dźwięku Godota", "Sound/buffer cache max": "bufory dźwięku Godota",
    "General/log buffer size": "dziennik Godota", "General/console history buffer size": "historia konsoli bez limitu bajtów",
    "Shaders/apply lighting to environment maps": "stała wartość domyślna", "Shaders/max lights": "wszystkie światła bez limitu (MWLit)",
    "Shaders/clustered lighting": "wynik jak przy włączonym: bez limitu świateł na obiekt", "Sound/head cache size": "całe pliki dźwięku w pamięci (MWAudio)",
    "Sound/warm sounds": "dźwięk wczytywany przy pierwszym użyciu, potem w pamięci", "Shaders/force per pixel lighting": "oświetlenie zawsze na piksel",
    "Shaders/clamp lighting": "stała wartość domyślna", "Map/global map cell size": "stała 18 pikseli", "Map/local map resolution": "stała wartość domyślna",
    "Map/local map widget size": "stała wartość domyślna", "Map/max local viewing distance": "stała wartość domyślna",
    "Camera/near clip": "stała bliska płaszczyzna", "Camera/reverse z": "Godot zawsze używa odwróconej głębi",
    "Game/default actor pathfind half extents": "stały agent nawigacji o tych wymiarach",
}
# C – działa zachowanie z wartości DOMYŚLNEJ OpenMW, przełącznika brak
C_GAME = ["show owned", "show projectile damage", "show melee info", "classic reflected absorb spells behavior",
    "classic calm spells behavior", "show effect duration", "prevent merchant equipping", "enchanted weapons are magical", "followers attack on sight",
    "can loot during death animation", "rebalance soul gem values", "barter disposition change is permanent", "strength influences hand to hand",
    "weapon sheathing", "shield sheathing", "only appropriate ammunition bypasses resistance", "use magic item animations", "uncapped damage fatigue",
    "turn to movement direction", "smooth movement player turning delay", "NPCs avoid collisions", "NPCs give way", "swim upward correction",
    "swim upward coef", "trainers training skills based on base skill", "always allow stealing from knocked out actors",
    "allow actors to follow over water surface"]
C = {f"Game/{k}": "zmienia rozgrywkę albo opisy" for k in C_GAME}
C |= {f"GUI/{k}": "kolory i wygląd okien" for k in ["stretch menu background", "color background owned", "color crosshair owned", "color topic enable",
    "color topic specific", "color topic specific over", "color topic specific pressed", "color topic exhausted", "color topic exhausted over",
    "color topic exhausted pressed"]}
C |= {"Map/global": "okno mapy otwiera się na mapie lokalnej", "GUI/font size": "stały rozmiar 16", "Video/screen": "okno na ekranie głównym",
    "Post Processing/chain": "łańcuch .omwfx ustawiają tylko mody Lua (openmw.postprocessing), nie zapisana lista",
    "Sound/device": "domyślne urządzenie systemu",
    "Map/local map hud fog of war": "mgła mapy na HUD", "Cells/preload fast travel": "celów podróży nie wczytuje się z wyprzedzeniem",
    "Input/camera y multiplier": "mnożnik osi Y", "Video/minimize on focus loss": "okno nie jest minimalizowane", "Video/antialiasing": "bez MSAA (0)",
    "Video/contrast": "kontrast ekranu", "Video/gamma": "gamma ekranu",
    "Groundcover/stomp mode": "deptanie roślin", "Groundcover/stomp intensity": "siła deptania", "Groundcover/point lighting": "światła punktowe na roślinach",
    "General/texture mag filter": "filtrowanie liniowe", "General/texture min filter": "filtrowanie liniowe", "General/texture mipmap": "wybór mipmap",
    "Shaders/antialias alpha test": "wygładzanie krawędzi alfa", "Shaders/adjust coverage for alpha test": "jw.",
    "Terrain/vertex lod mod": "gęstość siatki dalekiego terenu", "Sound/doppler factor": "efekt Dopplera", "Sound/camera listener": "słuchacz w głowie postaci",
    "Lua/lua debug": "dodatkowe sprawdzanie skryptów", "Lua/log memory usage": "dziennik pamięci Lua"}
# D – brak funkcji (w OpenMW domyślnie wyłączona)
D = {f"Fog/{k}": "mgła dalekiego terenu z osobnymi zakresami" for k in ["use distant fog", "distant land fog start", "distant land fog end",
    "distant underwater fog start", "distant underwater fog end", "distant interior fog start", "distant interior fog end"]}
D |= {f"Shaders/{k}": "mapy normalnych i połysku z modów (część remastera graficznego)" for k in ["auto use object normal maps",
    "auto use object specular maps", "auto use terrain normal maps", "auto use terrain specular maps", "normal map pattern", "normal height map pattern",
    "specular map pattern", "terrain specular map pattern"]}
D |= {"Shaders/soft particles": "miękkie cząsteczki", "Shaders/weather particle occlusion": "zasłanianie opadów",
    "Shaders/weather particle occlusion small feature culling pixel size": "jw.", "Sound/hrtf enable": "HRTF – Godot nie ma tej funkcji", "Sound/hrtf": "jw.",
    "Post Processing/auto exposure speed": "shadery .omwfx – automatyczna ekspozycja", "Post Processing/transparent postpass": "shadery .omwfx – głębia obiektów przezroczystych"}
D |= {f"Input/{k}": "sterowanie żyroskopem" for k in ["enable gyroscope", "gyro horizontal axis", "gyro vertical axis", "gyro input threshold",
    "gyro horizontal sensitivity", "gyro vertical sensitivity"]}
# E – parametr wewnętrzny silnika OpenMW bez odpowiednika
E_SEC = {"Stereo": "tryb VR", "Stereo View": "tryb VR", "Physics": "wątki Bullet", "Models": "ścieżki modeli wbudowanych (port: stałe domyślne)"}
E = {"Cells/preload cell cache min": "pamięć podręczna OSG", "Cells/preload cell cache max": "jw.", "Cells/preload cell expiry delay": "jw.",
    "Cells/cache expiry delay": "jw.", "Cells/pointers cache size": "jw.", "Terrain/debug chunks": "diagnostyka OSG",
    "Shadows/enable debug hud": "diagnostyka OSG", "Shadows/enable debug overlay": "diagnostyka OSG"}
NAV_B = {"enable", "async nav mesh updater threads", "min update interval ms", "wait until min distance to player"}
NAMES = {"A": "obsługiwane", "B": "ten sam skutek innym mechanizmem albo stała równa domyślnej", "C": "działa tylko wartość domyślna OpenMW (brak przełącznika)",
    "D": "brak funkcji", "E": "wewnętrzny parametr silnika OpenMW, nie dotyczy portu"}


def classify(sec, key, src):
    k = f"{sec}/{key}"
    port = ALIAS.get(k, key.lower().replace(" ", "_"))
    for cat, tab in (("B", B), ("C", C), ("D", D), ("E", E)):
        if k in tab:
            return cat, tab[k]
    if sec in E_SEC:
        return "E", E_SEC[sec]
    if sec == "Navigator":
        return ("B", "nawigacja Godota (MWNavmesh), wątki w tle") if key in NAV_B else ("E", "parametr Recast/Detour; port: stałe w MWNavmesh")
    if sec == "Windows":
        return "A", "położenie i rozmiar okien"
    if k == "Camera/first person field of view" and "first_person_fov" in src:
        return "A", "`first_person_fov`"
    if re.search(rf'(settings|_opt|opt)\b[^\n]*"{port}"', src):
        return "A", f"`{port}`"
    return None, port


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cfg")
    ap.add_argument("--out", default=str(ROOT / "docs/USTAWIENIA-OPENMW.md"))
    a = ap.parse_args()
    src = "\n".join(Path(f).read_text(errors="replace") for f in glob.glob(str(ROOT / "godot/scripts/**/*.gd"), recursive=True))
    rows, sec, bad = [], None, []
    for line in open(a.cfg, encoding="utf-8"):
        line = line.rstrip()
        if m := re.match(r"\[(.+)\]", line):
            sec = m[1]
        elif m := re.match(r"([^#=]+?)\s*=\s*(.*)", line):
            cat, note = classify(sec, m[1], src)
            if cat is None:
                bad.append(f"{sec}/{m[1]}")
            rows.append((sec, m[1], m[2], cat, note))
    if bad:
        sys.exit("bez opisu: " + "; ".join(bad))
    cnt = collections.Counter(r[3] for r in rows)
    out = ["# Ustawienia OpenMW 0.52.0 a port", "",
           "Plik generowany: `python3 tools/gen_settings_inventory.py ŚCIEŻKA/settings-default.cfg`. Źródło: `files/settings-default.cfg` "
           f"z OpenMW 0.52.0 ({len(rows)} ustawień).", "", "| Kategoria | Znaczenie | Liczba |", "|---|---|---|"]
    out += [f"| {c} | {NAMES[c]} | {cnt[c]} |" for c in "ABCDE"]
    out += ["", "Kategorie C i D to ustawienia nieobsługiwane: zmiana ich w `settings.cfg` OpenMW nie ma w porcie odpowiednika.", ""]
    for c in "CDBAE":
        out += [f"## {c} – {NAMES[c]}", "", "| Sekcja | Ustawienie | Domyślnie | Uwagi |", "|---|---|---|---|"]
        seen = collections.OrderedDict()
        for s, k, v, cc, n in rows:
            if cc == c and s not in ("Windows", "Stereo View", "Models", "Navigator"):
                out.append(f"| {s} | {k} | {v.replace('|', '/') or '–'} | {n} |")
            elif cc == c:
                seen[(s, n)] = seen.get((s, n), 0) + 1
        out += [f"| {s} | {q} ustawień | – | {n} |" for (s, n), q in seen.items()] + [""]
    Path(a.out).write_text("\n".join(out), encoding="utf-8")
    print(dict(cnt), len(rows))


if __name__ == "__main__":
    main()
