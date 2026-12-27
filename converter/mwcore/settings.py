"""Ustawienia: konfiguracja launchera (globalna) i ustawienia gry (per profil) ze schematem.

W schemacie są wyłącznie opcje, które Runtime faktycznie obsługuje (scripts/main.gd → _apply_settings).
Część opcji (dźwięk, napisy, mysz, pole widzenia, grafika) można też zmienić w grze (Esc → Ustawienia) – gra zapisuje
je do ingame_settings.json, a launcher scala je z profilem przy następnym uruchomieniu (launch.merge_ingame).
"""

from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

from .jsonio import read_json, write_json


@dataclass
class Opt:
    key: str
    section: str
    kind: str              # bool | int | float | choice | str
    default: Any
    label_pl: str
    label_en: str
    choices: tuple = ()
    lo: float | None = None
    hi: float | None = None


GAME_SCHEMA: list[Opt] = [
    Opt("window_mode", "graphics", "choice", "windowed", "Tryb okna", "Window mode",
        ("windowed", "fullscreen", "exclusive")),
    Opt("resolution", "graphics", "choice", "1280x720", "Rozdzielczość (okno)", "Resolution (window)",
        ("1280x720", "1600x900", "1920x1080", "2560x1080", "2560x1440", "3440x1440", "3840x1600", "3840x2160",
         "5120x1440")),
    Opt("scale_3d", "graphics", "float", 1.0, "Skala renderowania 3D", "3D render scale", lo=0.5, hi=1.0),
    Opt("vsync", "graphics", "bool", True, "Synchronizacja pionowa", "V-Sync"),
    Opt("vsync_adaptive", "graphics", "bool", False, "Synchronizacja adaptacyjna", "Adaptive V-Sync"),
    # rysowanie w osobnym wątku (launcher: --render-thread separate, launch.render_thread_args) – działa od następnego
    # uruchomienia gry
    Opt("render_thread", "graphics", "bool", True, "Rysowanie w osobnym wątku (płynniejsza gra)",
        "Separate render thread (smoother gameplay)"),
    Opt("window_border", "graphics", "bool", True, "Ramka okna", "Window border"),
    Opt("max_fps", "graphics", "int", 0, "Limit FPS (0 = brak)", "FPS limit (0 = none)", lo=0, hi=360),
    Opt("shadows", "graphics", "choice", "medium", "Jakość cieni", "Shadow quality", ("off", "low", "medium", "high")),
    Opt("load_radius", "graphics", "int", 1, "Komórki wokół gracza", "Cells around player", lo=1, hi=3),
    Opt("view_distance", "graphics", "int", 1500, "Odległość widzenia [m]", "View distance [m]", lo=200, hi=6000),
    # [Terrain] distant terrain (OpenMW: domyślnie wyłączony) – teren poza wczytanymi komórkami do odległości widzenia
    Opt("distant_terrain", "graphics", "bool", False, "Daleki teren (poza wczytanymi komórkami)", "Distant land"),
    Opt("lod_factor", "graphics", "float", 1.0, "Daleki teren: współczynnik LOD", "Distant land: LOD factor",
        lo=0.25, hi=4.0),
    # [Terrain] object paging / object paging min size – obiekty na horyzoncie (z dalekim terenem)
    Opt("object_paging", "graphics", "bool", True, "Daleki teren: obiekty na horyzoncie", "Distant land: objects"),
    Opt("object_paging_min_size", "graphics", "float", 0.01, "Daleki teren: najmniejszy rozmiar obiektów",
        "Distant land: object min size", lo=0.001, hi=0.1),
    Opt("water", "graphics", "bool", True, "Woda", "Water"),
    Opt("rain_ripple_detail", "graphics", "int", 1, "Kręgi deszczu na wodzie (0 – proste, 1 – rzadkie, 2 – gęste)",
        "Rain ripple detail (0 simple, 1 sparse, 2 dense)", lo=0, hi=2),
    Opt("water_shader", "graphics", "bool", True, "Woda z falami i załamaniem (shader OpenMW)",
        "Shader water (OpenMW waves, refraction)"),
    Opt("fog", "graphics", "bool", True, "Mgła i pogoda (postprocessing)", "Fog and weather"),
    # [Post Processing] enabled – shadery .omwfx z panelu F2 (Mody → pliki Shaders/)
    Opt("post_processing", "graphics", "bool", False, "Efekty obrazu .omwfx (panel F2 w grze)", "Post processing (.omwfx, F2 panel in game)"),
    # roślinność wyliczona przez konwerter (Ustawienia → Świat): rysowanie w grze
    Opt("grass", "graphics", "bool", True, "Roślinność (trawa)", "Groundcover (grass)"),
    Opt("grass_distance", "graphics", "int", 90, "Zasięg roślinności [m]", "Groundcover distance [m]", lo=20, hi=400),
    Opt("grass_density", "graphics", "float", 1.0, "Gęstość roślinności w grze", "Groundcover density in game",
        lo=0.1, hi=1.0),
    # dźwięk (etap 10) – domyślne jak OpenMW [Sound]
    Opt("master_volume", "audio", "float", 1.0, "Głośność ogólna", "Master volume", lo=0.0, hi=1.0),
    Opt("music_volume", "audio", "float", 0.5, "Muzyka", "Music volume", lo=0.0, hi=1.0),
    Opt("voice_volume", "audio", "float", 0.8, "Głosy", "Voice volume", lo=0.0, hi=1.0),
    Opt("sfx_volume", "audio", "float", 1.0, "Efekty", "Effects volume", lo=0.0, hi=1.0),
    Opt("footsteps_volume", "audio", "float", 0.2, "Kroki", "Footsteps volume", lo=0.0, hi=1.0),
    Opt("subtitles", "audio", "bool", False, "Napisy kwestii", "Subtitles"),   # OpenMW [GUI] subtitles = false
    # OpenMW [GUI] werewolf overlay = true (tylko w pliku ustawień)
    Opt("werewolf_overlay", "graphics", "bool", True, "Nakładka ekranu wilkołaka (pierwsza osoba)",
        "Werewolf overlay (first person)"),
    # [Camera] small feature culling (OpenMW: obiekty mniejsze na ekranie niż N pikseli nie są rysowane)
    Opt("small_feature_culling", "graphics", "bool", True, "Pomijanie drobnych obiektów (small feature culling)",
        "Small feature culling"),
    Opt("small_feature_culling_pixel_size", "graphics", "float", 2.0, "Próg pomijania drobnych obiektów [px]",
        "Small feature culling pixel size [px]", lo=0.0, hi=50.0),
    Opt("fov", "controls", "int", 60, "Pole widzenia (pionowe) [°]", "Field of view (vertical) [°]", lo=40, hi=110),
    # [Camera] first person field of view (OpenMW: osobne pole widzenia rąk i broni, clamp 1–179)
    Opt("first_person_fov", "controls", "int", 60, "Pole widzenia rąk i broni (pierwsza osoba) [°]",
        "First person field of view [°]", lo=1, hi=179),
    Opt("mouse_sensitivity", "controls", "float", 0.0025, "Czułość myszy", "Mouse sensitivity", lo=0.0005, hi=0.0125),
    Opt("invert_x", "controls", "bool", False, "Odwróć oś X", "Invert X axis"),
    Opt("invert_y", "controls", "bool", False, "Odwróć oś Y", "Invert Y axis"),
    Opt("enable_controller", "controls", "bool", True, "Pad", "Enable controller"),
    # [GUI] controller menus / controller trigger press / release / controller tooltips (OpenMW 0.51)
    Opt("controller_menus", "controls", "bool", False, "Menu sterowane padem", "Controller menus"),
    Opt("controller_trigger_press", "controls", "int", 30720, "Pad: próg wciśnięcia spustu w menu",
        "Controller trigger press threshold", lo=1, hi=32767),
    Opt("controller_trigger_release", "controls", "int", 26624, "Pad: próg zwolnienia spustu w menu",
        "Controller trigger release threshold", lo=0, hi=32767),
    Opt("controller_tooltips", "controls", "bool", False, "Podpowiedzi w menu pada bez R3", "Controller tooltips"),
    # okno opcji w grze (zakładka Prefs) – domyślne jak OpenMW settings-default.cfg
    Opt("menu_transparency", "game", "float", 0.84, "Przezroczystość menu", "Menu transparency", lo=0.0, hi=1.0),
    Opt("tooltip_delay", "game", "float", 0.0, "Opóźnienie podpowiedzi [s]", "Menu help delay [s]", lo=0.0, hi=1.0),
    Opt("difficulty", "game", "int", 0, "Poziom trudności", "Difficulty", lo=-100, hi=100),
    Opt("allow_zooming", "game", "bool", False, "Przybliżanie map kółkiem myszy", "Allow map zooming"),   # [Map]
    Opt("actors_processing_range", "game", "int", 7168, "Zasięg przetwarzania aktorów", "Actors processing range",
        lo=3584, hi=7168),
    Opt("use_additional_anim_sources", "game", "bool", False, "Dodatkowe źródła animacji (animations/)",
        "Use additional animation sources"),   # [Game] use additional anim sources (OpenMW, domyślnie wyłączone)
    Opt("autosave", "game", "bool", True, "Autozapis przed odpoczynkiem", "Auto-save on resting"),
    Opt("best_attack", "game", "bool", False, "Zawsze najlepszy atak", "Always use best attack"),
    Opt("crosshair", "game", "bool", True, "Celownik", "Crosshair"),
    # --- ustawienia OpenMW 0.52 obsługiwane od stabilizacji (domyślne jak settings-default.cfg) ---
    Opt("antialiasing", "graphics", "choice", "off", "Wygładzanie krawędzi", "Antialiasing", ("off", "fxaa", "smaa")),
    Opt("screen_contrast", "graphics", "float", 1.0, "Kontrast ekranu", "Screen contrast", lo=0.5, hi=2.0),
    Opt("screen_gamma", "graphics", "float", 1.0, "Gamma ekranu", "Screen gamma", lo=0.1, hi=3.0),
    Opt("screen", "graphics", "int", -1, "Numer ekranu (-1 = bieżący)", "Screen number (-1 = current)", lo=-1, hi=7),
    Opt("minimize_on_focus_loss", "graphics", "bool", False, "Minimalizuj po utracie fokusu (pełny ekran na wyłączność)",
        "Minimize on focus loss (exclusive fullscreen)"),
    Opt("soft_particles", "graphics", "bool", False, "Miękkie cząsteczki", "Soft particles"),
    Opt("stomp_mode", "graphics", "int", 2, "Rozchylanie traw (0 – brak, 1 – zwykłe, 2 – zależne od wysokości)",
        "Groundcover stomp mode (0 off, 1 on, 2 height sensitive)", lo=0, hi=2),
    Opt("stomp_intensity", "graphics", "int", 1, "Siła rozchylania traw", "Groundcover stomp intensity", lo=0, hi=2),
    Opt("use_distant_fog", "graphics", "bool", False, "Mgła dalekiego terenu (osobne zakresy)", "Use distant fog"),
    Opt("distant_land_fog_start", "graphics", "float", 16384.0, "Daleka mgła: początek (teren)", "Distant land fog start",
        lo=-1000000, hi=1000000),
    Opt("distant_land_fog_end", "graphics", "float", 40960.0, "Daleka mgła: koniec (teren)", "Distant land fog end",
        lo=0, hi=1000000),
    Opt("distant_underwater_fog_start", "graphics", "float", -4096.0, "Daleka mgła: początek (pod wodą)",
        "Distant underwater fog start", lo=-1000000, hi=1000000),
    Opt("distant_underwater_fog_end", "graphics", "float", 2457.6, "Daleka mgła: koniec (pod wodą)",
        "Distant underwater fog end", lo=0, hi=1000000),
    Opt("distant_interior_fog_start", "graphics", "float", 0.0, "Daleka mgła: początek (wnętrza)",
        "Distant interior fog start", lo=-1000000, hi=1000000),
    Opt("distant_interior_fog_end", "graphics", "float", 16384.0, "Daleka mgła: koniec (wnętrza)",
        "Distant interior fog end", lo=0, hi=1000000),
    Opt("sound_device", "audio", "str", "", "Urządzenie dźwięku (puste = domyślne)", "Sound device (empty = default)"),
    Opt("camera_listener", "audio", "bool", False, "Słuchacz w kamerze (trzecia osoba)", "Camera listener (third person)"),
    Opt("camera_y_multiplier", "controls", "float", 1.0, "Mnożnik osi Y kamery", "Camera Y multiplier", lo=0.1, hi=5.0),
    Opt("show_owned", "game", "int", 0, "Oznaczanie cudzych rzeczy (0 – brak, 1 – opis, 2 – celownik, 3 – oba)",
        "Show owned (0 none, 1 tooltip, 2 crosshair, 3 both)", lo=0, hi=3),
    Opt("show_projectile_damage", "game", "bool", False, "Obrażenia amunicji w opisie", "Show projectile damage"),
    Opt("show_melee_info", "game", "bool", False, "Zasięg i szybkość broni w opisie", "Show melee info"),
    Opt("show_effect_duration", "game", "bool", False, "Czas efektów przy ikonach", "Show effect duration"),
    Opt("hud_map_fog_of_war", "game", "bool", False, "Mgła na minimapie", "Local map HUD fog of war"),
    Opt("rebalance_soul_gem_values", "game", "bool", False, "Inne ceny klejnotów dusz", "Rebalance soul gem values"),
    Opt("barter_disposition_permanent", "game", "bool", False, "Trwała zmiana nastawienia po handlu",
        "Permanent barter disposition changes"),
    Opt("trainers_base_skill", "game", "bool", False, "Nauczyciele: według podstawowych umiejętności",
        "Trainers choose skills by base value"),
    Opt("strength_influences_hand_to_hand", "game", "int", 0, "Siła a walka wręcz (0 – nie, 1 – tak, 2 – bez wilkołaków)",
        "Strength influences hand to hand (0 off, 1 on, 2 except werewolves)", lo=0, hi=2),
    Opt("only_appropriate_ammo", "game", "bool", False, "Tylko właściwa amunicja omija odporność",
        "Only appropriate ammunition bypasses resistance"),
    Opt("enchanted_weapons_magical", "game", "bool", True, "Zaklęta broń omija odporność na zwykłą",
        "Enchanted weapons are magical"),
    Opt("uncapped_damage_fatigue", "game", "bool", False, "Kondycja poniżej zera od zaklęć", "Uncapped damage fatigue"),
    Opt("classic_reflected_absorb", "game", "bool", True, "Klasyczne odbicie zaklęć Pochłaniania",
        "Classic reflected Absorb spells"),
    Opt("classic_calm", "game", "bool", True, "Klasyczne Uspokojenie (działa cały czas)", "Classic Calm spells"),
    Opt("npcs_avoid_collisions", "game", "bool", False, "Postacie omijają się nawzajem", "NPCs avoid collisions"),
    Opt("npcs_give_way", "game", "bool", True, "Stojące postacie ustępują drogi", "NPCs give way"),
    Opt("follow_over_water", "game", "bool", True, "Towarzysze idą za graczem po wodzie", "Followers walk over water"),
    Opt("followers_attack_on_sight", "game", "bool", False, "Towarzysze atakują od razu", "Followers attack on sight"),
    Opt("loot_during_death", "game", "bool", True, "Przeszukiwanie w trakcie animacji śmierci",
        "Can loot during death animation"),
    Opt("steal_from_knocked_out", "game", "bool", False, "Okradanie ogłuszonych zawsze możliwe",
        "Always allow stealing from knocked out actors"),
    Opt("swim_upward_correction", "game", "bool", False, "Pływanie: korekta w górę (trzecia osoba)",
        "Swim upward correction"),
    Opt("swim_upward_coef", "game", "float", 0.2, "Pływanie: siła korekty", "Swim upward coefficient", lo=-1.0, hi=1.0),
    # lokalizacja runtime (fork OpenMW RLF): „auto” = język launchera, „original” = bez tłumaczenia,
    # albo kod/lista kodów („pl” lub „pl,en”) – tłumaczenia z world/localization, bez ponownej konwersji
    Opt("game_language", "language", "str", "auto", "Język gry", "Game language"),
    # [General] preferred locales i gmst overrides l10n (OpenMW) – zakładka Language okna opcji w grze; teksty
    # silnika (l10n) niezależne od tłumaczeń danych gry
    Opt("preferred_locales", "language", "str", "en", "Języki tekstów silnika (l10n)", "Engine text languages (l10n)"),
    Opt("gmst_overrides_l10n", "language", "bool", True, "Teksty z plików ESM mają pierwszeństwo",
        "Strings from ESM files have priority"),
    Opt("qa_source", "language", "str", "", "QA: wyróżnij tłumaczenia z modułu (np. MojMod)",
        "QA: highlight translations from module"),
]

LAUNCHER_DEFAULTS: dict[str, Any] = {
    "version": 1,
    "language": "pl",               # język interfejsu launchera
    "install": None,                # {"kind": "morrowind|openmw_cfg|data", "path": ...}
    "converted_dir": None,          # katalog przekonwertowanych danych (domyślnie XDG data/converted)
    "conversion_scope": "full",     # full | balmora
    "active_profile": "default",
    "godot_path": "",               # puste = wykrywanie (MWGODOT_GODOT, PATH, obok aplikacji)
    "python_path": "",              # puste = interpreter launchera
    "project_dir": "",              # projekt Godota (puste = wykrywanie)
    "minimize_on_play": True,
    "bake": True,                   # wypiekanie scen z teksturami VRAM po konwersji
    "launch_args": "",              # dodatkowe parametry Godota (dzielone bezpiecznie, bez powłoki)
    "godot_version": "",            # zapamiętana wersja (sprawdzana tylko na żądanie lub po grze – nie przy starcie)
    "wizard_done": False,
    # roślinność (odpowiednik world.cfg forka OpenMW RLF: [flora] i [Groundcover]) – wpływa na konwersję
    "flora": {"enabled": True, "source": "automatic", "density": 1.0, "exclusion_distance": 3.0,
              "groundcover_enabled": False, "groundcover_density": 1.0},
    "wizard_step": 0,
}


def normalize_resolution(v) -> str | None:
    """„SZERxWYS” w rozsądnych granicach (640×360 … 15360×8640) albo None."""
    import re
    m = re.fullmatch(r"\s*(\d{3,5})\s*[x×]\s*(\d{3,5})\s*", str(v))
    if not m:
        return None
    w, h = int(m.group(1)), int(m.group(2))
    return f"{w}x{h}" if 640 <= w <= 15360 and 360 <= h <= 8640 else None


def resolution_choices(screens: list[tuple[int, int]] = (), current: str = "") -> list[str]:
    """Lista dla launchera: standardowe + natywne rozdzielczości podłączonych ekranów + bieżąca, posortowane."""
    opt = next(o for o in GAME_SCHEMA if o.key == "resolution")
    vals = set(opt.choices) | {f"{w}x{h}" for w, h in screens if normalize_resolution(f"{w}x{h}")}
    if normalize_resolution(current):
        vals.add(normalize_resolution(current))
    return sorted(vals, key=lambda r: tuple(int(x) for x in r.split("x")))


def validate_game(values: dict) -> dict:
    """Uzupełnia brakujące wartości domyślnymi i odrzuca niepoprawne (bez wyjątków)."""
    out = {}
    for o in GAME_SCHEMA:
        v = values.get(o.key, o.default)
        try:
            if o.kind == "bool":
                v = bool(v)
            elif o.kind == "int":
                v = int(v)
                v = int(max(o.lo, min(o.hi, v))) if o.lo is not None else v
            elif o.kind == "float":
                v = float(v)
                v = max(o.lo, min(o.hi, v)) if o.lo is not None else v
            elif o.key == "resolution":
                v = normalize_resolution(v) or o.default   # także rozdzielczość wykryta z ekranu (spoza listy)
            elif o.kind == "choice":
                v = v if v in o.choices else o.default
            else:
                v = str(v)
        except (TypeError, ValueError):
            v = o.default
        out[o.key] = v
    return out


def game_defaults() -> dict:
    return {o.key: o.default for o in GAME_SCHEMA}


@dataclass
class LauncherConfig:
    path: Path
    values: dict = field(default_factory=dict)

    @classmethod
    def load(cls, path: Path) -> "LauncherConfig":
        v = dict(LAUNCHER_DEFAULTS)
        v.update(read_json(path, {}) or {})
        return cls(Path(path), v)

    def save(self) -> None:
        write_json(self.path, self.values)

    def __getitem__(self, k):
        return self.values.get(k, LAUNCHER_DEFAULTS.get(k))

    def __setitem__(self, k, v):
        self.values[k] = v
