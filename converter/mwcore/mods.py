"""Mody: instalacja z archiwów jako osobne warstwy danych, kolejność, zależności ESM/ESP, konflikty.

Każdy mod leży w <data>/mods/<id>/ (rozpakowane archiwum + mod.json). Mody nigdy nie są kopiowane do
katalogu gry ani do konwersji – profil składa listę warstw: instalacja bazowa → mody w kolejności
profilu (późniejszy wygrywa). Z tej listy powstaje konfiguracja konwertera (InstallConfig).
"""

from __future__ import annotations

import hashlib
import re
import shutil
import time
import uuid
from dataclasses import dataclass, field
import os
import json
from pathlib import Path

from mwconv.esm.header import read_header
from mwconv.install import InstallConfig

from .archive import ArchiveError, Limits, extract
from .jsonio import read_json, write_json
from .paths import AppPaths
from .i18n import N_, tr

DATA_DIRS = {"meshes", "textures", "icons", "bookart", "sound", "music", "fonts", "splash", "video", "distantland", "localization",
             "animations", "l10n", "scripts", "shaders", "mwse", "mge xe"}
# pliki zawartości TES3 (OpenMW: .omwgame/.omwaddon to ten sam format; .esm i .omwgame – pliki gry)
PLUGIN_EXT = (".esm", ".esp", ".omwaddon", ".omwgame")
MASTER_EXT = (".esm", ".omwgame")


def detect_features(root: Path) -> dict:
    """Części moda, których port nie wykonuje (etap 11, § 5 raportu): skrypty Lua OpenMW (.omwscripts, scripts/,
    l10n/), MWSE (MWSE/), MGE XE (MGE XE/, shadery XE), post-processing OpenMW (shaders/*.omwfx), czcionki OpenMW
    (fonts/*.omwfont). Dodatkowe źródła animacji (animations/) port obsługuje – też wypisywane."""
    f: dict = {}
    for p in root.rglob("*"):
        rel = p.relative_to(root).as_posix().lower()
        top = rel.split("/", 1)[0]
        if p.is_file() and rel.endswith(".omwscripts"):
            f.setdefault("openmw_lua", []).append(p.relative_to(root).as_posix())
        elif top == "scripts" and p.is_file() and rel.endswith(".lua"):
            f["openmw_lua_files"] = f.get("openmw_lua_files", 0) + 1
        elif top == "mwse" and p.is_file():
            f["mwse_files"] = f.get("mwse_files", 0) + 1
        elif top == "mge xe" or (top == "shaders" and "xeshaders" in rel):
            if p.is_file():
                f["mge_xe_files"] = f.get("mge_xe_files", 0) + 1
        elif top == "shaders" and rel.endswith(".omwfx"):
            f["openmw_postprocess"] = f.get("openmw_postprocess", 0) + 1
        elif top == "fonts" and rel.endswith(".omwfont"):
            f["openmw_fonts"] = f.get("openmw_fonts", 0) + 1
        elif top == "animations" and rel.endswith(".kf"):
            f["additional_animations"] = f.get("additional_animations", 0) + 1
    return f


class ModError(Exception):
    pass


@dataclass
class ModInfo:
    id: str
    name: str
    data_root: str                       # względem katalogu moda
    plugins: list = field(default_factory=list)   # [{"file", "masters", "is_master"}]
    archives: list = field(default_factory=list)  # pliki BSA moda
    files: int = 0
    archive_name: str = ""
    archive_sha256: str = ""
    installed: float = 0.0
    version: int = 1
    features: dict = field(default_factory=dict)  # etap 11: detect_features (Lua OpenMW, MWSE, MGE XE…)
    # etap 11: mody wielofolderowe (układ „00 Core”, „01 Opcja …” – w OpenMW każdy folder to osobny wpis data=).
    # alt_roots: [{"root", "plugins", "archives", "features"}] – pozostałe foldery danych archiwum;
    # extra_roots: wybrane z nich (w kolejności ładowania, za data_root)
    alt_roots: list = field(default_factory=list)
    extra_roots: list = field(default_factory=list)
    # etap 11: zgoda użytkownika na włączenie moda mimo mechanizmów, których port nie wykonuje (BLOCKING) –
    # domyślnie brak: taki mod jest blokowany (nie trafia do konfiguracji gry ani konwersji)
    allow_unsupported: bool = False

    def to_dict(self) -> dict:
        return dict(self.__dict__)


def _sha256(p: Path) -> str:
    h = hashlib.sha256()
    with open(p, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def _is_groundcover(path) -> bool:
    try:
        from mwconv.flora import is_groundcover_plugin
        return is_groundcover_plugin(path)
    except Exception:  # noqa: BLE001
        return False


def _looks_like_data(d: Path) -> bool:
    names = {e.name.lower() for e in d.iterdir()}
    return (d.name.lower() == "data files" or bool(names & DATA_DIRS)
            or any(n.endswith(PLUGIN_EXT + (".bsa", ".omwscripts")) for n in names))


def find_data_roots(root: Path) -> list[Path]:
    """Foldery danych archiwum. Najpłytszy katalog wyglądający na „Data Files” (podkatalogi danych, ESP/ESM/BSA,
    .omwscripts); jeżeli obok niego (ten sam katalog nadrzędny) leżą inne takie katalogi – mod wielofolderowy
    (np. „00 Core”, „01 Opcja (10)”), zwracane są wszystkie, alfabetycznie. Pierwszy jest folderem głównym."""
    for d in [root, *sorted((p for p in root.rglob("*") if p.is_dir()), key=lambda x: (len(x.parts), x.as_posix().lower()))]:
        if _looks_like_data(d):
            if d == root or d.name.lower() == "data files":
                return [d]
            sib = sorted((s for s in d.parent.iterdir() if s.is_dir() and _looks_like_data(s)),
                         key=lambda x: x.name.lower())
            return sib
    raise ModError(tr('archiwum nie zawiera danych gry (brak meshes/textures/…, ESP/ESM ani BSA)'))


def _features(root: Path, plugins: list) -> dict:
    f = detect_features(root)
    n = sum(p.get("lua_records", 0) for p in plugins)
    if n:
        f["openmw_lua_records"] = n
    return f


def _lual_count(path: Path) -> int:
    """Liczba rekordów LUAL (skrypty Lua OpenMW dołączone w pliku zawartości)."""
    try:
        from mwconv.esm.header import iter_records
        return sum(1 for r in iter_records(path.read_bytes(), str(path)) if r.type == "LUAL")
    except Exception:  # noqa: BLE001
        return 0


def find_data_root(root: Path) -> Path:
    return find_data_roots(root)[0]


def _root_contents(root: Path) -> tuple[list, list]:
    plugins = []
    for f in sorted(root.iterdir()):
        if f.is_file() and f.suffix.lower() in PLUGIN_EXT:
            try:
                h = read_header(f)
                plugins.append({"file": f.name, "masters": [m for m, _ in h.masters],
                                "is_master": f.suffix.lower() in MASTER_EXT or bool(h.flags & 1),
                                "groundcover": _is_groundcover(f), "lua_records": _lual_count(f)})
            except Exception as e:  # noqa: BLE001
                raise ModError(tr('uszkodzony plugin {name}: {e}', name=f.name, e=e)) from None
    archives = sorted(f.name for f in root.iterdir() if f.is_file() and f.suffix.lower() == ".bsa")
    return plugins, archives


def norm_rel(p: str) -> str:
    return p.replace("\\", "/").lower().lstrip("/")


class ModStore:
    def __init__(self, paths: AppPaths, limits: Limits | None = None):
        self.paths = paths
        self.dir = paths.mods_dir
        self.dir.mkdir(parents=True, exist_ok=True)
        self.limits = limits or Limits()

    def list(self) -> list[ModInfo]:
        out = []
        for d in sorted(self.dir.iterdir()):
            m = self.get(d.name)
            if m:
                out.append(m)
        return out

    def get(self, mod_id: str) -> ModInfo | None:
        if not re.match(r"^[a-z0-9][a-z0-9_.-]{0,80}$", mod_id):
            return None
        d = read_json(self.dir / mod_id / "mod.json")
        if not isinstance(d, dict):
            return None
        keys = ModInfo.__dataclass_fields__.keys()
        return ModInfo(**{k: d[k] for k in keys if k in d})

    def data_path(self, m: ModInfo, rel: str | None = None) -> Path:
        p = (self.dir / m.id / (rel or m.data_root)).resolve()
        if not str(p).startswith(str((self.dir / m.id).resolve()) + "/"):
            raise ModError(tr('mod {id}: data_root poza katalogiem moda', id=m.id))  # ochrona przed złym manifestem
        return p

    def layers(self, m: ModInfo) -> list[tuple[Path, list, list, dict]]:
        """Warstwy danych moda w kolejności: (katalog, pluginy, archiwa BSA, cechy) – folder główny i wybrane
        foldery dodatkowe (mody wielofolderowe)."""
        out = [(self.data_path(m), m.plugins, m.archives, m.features or {})]
        alts = {a["root"]: a for a in m.alt_roots}
        for r in m.extra_roots:
            a = alts.get(r)
            if a is not None:
                out.append((self.data_path(m, r), a.get("plugins", []), a.get("archives", []), a.get("features", {})))
        return out

    def set_allow_unsupported(self, mod_id: str, allow: bool) -> ModInfo:
        """Świadoma zgoda na włączenie moda z mechanizmami, których port nie wykonuje (zapis atomowy mod.json)."""
        m = self.get(mod_id)
        if m is None:
            raise ModError(tr('nie ma moda {mod_id}', mod_id=mod_id))
        m.allow_unsupported = bool(allow)
        write_json(self.dir / m.id / "mod.json", m.to_dict())
        return m

    def select_roots(self, mod_id: str, roots: list[str]) -> ModInfo:
        """Wybór folderów dodatkowych moda wielofolderowego (zapis atomowy mod.json)."""
        m = self.get(mod_id)
        if m is None:
            raise ModError(tr('nie ma moda {mod_id}', mod_id=mod_id))
        known = [a["root"] for a in m.alt_roots]
        bad = [r for r in roots if r not in known]
        if bad:
            raise ModError(tr('mod {id}: nieznany folder {root}', id=m.id, root=bad[0]))
        m.extra_roots = [r for r in known if r in roots]      # kolejność jak w archiwum
        write_json(self.dir / m.id / "mod.json", m.to_dict())
        (self.dir / m.id / "files_index.json").unlink(missing_ok=True)
        return m

    def install(self, archive: Path, name: str | None = None) -> ModInfo:
        archive = Path(archive)
        if not archive.is_file():
            raise ModError(tr('brak pliku: {archive}', archive=archive))
        base = re.sub(r"[^a-z0-9]+", "-", (name or archive.stem).lower()).strip("-")[:40] or "mod"
        mod_id = base
        k = 2
        while (self.dir / mod_id).exists():
            mod_id = f"{base}-{k}"
            k += 1
        stage = self.paths.staging / f"{mod_id}-{uuid.uuid4().hex[:8]}"
        try:
            n = extract(archive, stage / "files", self.limits)
            roots = find_data_roots(stage / "files")
            root = roots[0]
            plugins, archives = _root_contents(root)
            rel = lambda r: (Path("files") / r.relative_to(stage / "files")).as_posix()  # noqa: E731
            alt = []
            for r in roots[1:]:
                pl, ar = _root_contents(r)
                alt.append({"root": rel(r), "plugins": pl, "archives": ar, "features": _features(r, pl)})
            info = ModInfo(mod_id, name or archive.stem, rel(root),
                           plugins, archives, n, archive.name, _sha256(archive), time.time(),
                           features=_features(root, plugins), alt_roots=alt)
            write_json(stage / "mod.json", info.to_dict())
            stage.rename(self.dir / mod_id)  # atomowo (ten sam system plików: <data> i <cache> mogą się różnić)
        except OSError as e:
            if e.errno == 18:  # EXDEV – przeniesienie między systemami plików
                shutil.move(str(stage), str(self.dir / mod_id))
            else:
                shutil.rmtree(stage, ignore_errors=True)
                raise ModError(str(e)) from None
        except (ArchiveError, ModError):
            shutil.rmtree(stage, ignore_errors=True)
            raise
        return self.get(mod_id)

    def remove(self, mod_id: str) -> None:
        m = self.get(mod_id)
        if m is None:
            raise ModError(tr('nie ma moda {mod_id}', mod_id=mod_id))
        shutil.rmtree(self.dir / m.id)

    def file_list(self, m: ModInfo) -> list[str]:
        """Pliki danych moda (znormalizowane ścieżki) – luźne pliki i zawartość jego archiwów BSA."""
        cache = self.dir / m.id / "files_index.json"
        idx = read_json(cache)
        if isinstance(idx, list):
            return idx
        out = []
        from mwconv.vfs import BsaArchive
        for root, _pl, archives, _f in self.layers(m):
            for p in root.rglob("*"):
                if p.is_file():
                    rel = p.relative_to(root).as_posix()
                    top = rel.split("/", 1)[0].lower()
                    if top in DATA_DIRS:
                        out.append(norm_rel(rel))
            for a in archives:
                try:
                    out.extend(BsaArchive(root / a).entries.keys())
                except Exception:  # noqa: BLE001
                    pass
        out = sorted(set(out))
        write_json(cache, out)
        return out


# ------------------------------------------------------------------------------------------------
# składanie warstw profilu
# ------------------------------------------------------------------------------------------------

@dataclass
class Resolution:
    config: InstallConfig                       # konfiguracja dla konwertera (bazowa + mody)
    content: list = field(default_factory=list)  # nazwy pluginów w kolejności ładowania
    missing_masters: list = field(default_factory=list)   # [{"plugin", "mod", "missing": [...]}]
    missing_mods: list = field(default_factory=list)      # mody z profilu, których nie ma w magazynie
    conflicts: list = field(default_factory=list)         # [{"file", "providers": [...], "winner"}]
    signature: str = ""                          # zmienia się przy każdej zmianie zestawu/kolejności modów
    entries: list = field(default_factory=list)  # etap 11: [{"file", "mod", "masters", "is_master", "enabled",
                                                 #  "groundcover"}] – wszystkie pluginy (także wyłączone), kolejność ładowania
    unsupported: list = field(default_factory=list)  # etap 11: [{"mod", "feature", "detail"}] – części moda pomijane
    order_fixed: list = field(default_factory=list)  # etap 11: pluginy przesunięte za swoje mastery
    blocked: list = field(default_factory=list)  # etap 11: [{"mod", "features": {...}}] – mody zablokowane (BLOCKING)

    @property
    def ok(self) -> bool:
        return not self.missing_masters and not self.missing_mods


UNSUPPORTED = {"openmw_lua": N_("skrypty Lua OpenMW (.omwscripts) – port uruchamia tylko sprawdzone wersje modów Lua"),
               "openmw_lua_records": N_("rekordy LUAL w pluginie (skrypty Lua OpenMW) – port uruchamia tylko sprawdzone wersje modów Lua"),
               "openmw_lua_files": N_("pliki Lua w scripts/ – port uruchamia tylko sprawdzone wersje modów Lua"),
               "mwse_files": N_("MWSE (Lua i DLL dla Morrowind.exe) – nieobsługiwane także przez OpenMW"),
               "mge_xe_files": N_("MGE XE (shadery, daleki ląd MGE) – nieobsługiwane także przez OpenMW"),
               "openmw_postprocess": N_("post-processing OpenMW (.omwfx) – poza zakresem (grafika)"),
               "openmw_fonts": N_("czcionki OpenMW (.omwfont) – poza zakresem (interfejs)")}


# Mechanizmy, bez których włączenie moda może zmienić rozgrywkę na gorsze (pluginy moda zakładają działające skrypty –
# np. Potential Character Progression zeruje mnożniki awansu, a nowy awans robi w Lua) albo mod nie wnosi niczego:
# takie mody launcher blokuje (resolve: „blocked”), dopóki użytkownik świadomie nie zezwoli (allow_unsupported).
BLOCKING = ("openmw_lua", "openmw_lua_records", "mwse_files", "mge_xe_files")


# etap 11B: mody Lua, których całe wykorzystane API ma status „zgodne” (tools/lua_mod_api_usage.py) i które przeszły
# testy z modem i porównanie z OpenMW (tools/lua_compare.py) – identyfikowane sumami SHA-256 wszystkich plików
# skryptów (.omwscripts i scripts/**), więc zmieniona wersja moda znowu jest blokowana do czasu weryfikacji.
LUA_VERIFIED = Path(__file__).with_name("lua_verified.json")
LUA_RUNTIME_ENV = "MWGODOT_LUA_RUNTIME"     # ścieżka biblioteki mw_lua (domyślnie godot/bin/libmw_lua.* w repozytorium)


def lua_runtime_available() -> bool:
    env = os.environ.get(LUA_RUNTIME_ENV)
    if env:
        return Path(env).is_file()
    root = Path(__file__).resolve().parents[2]
    return any((root / "godot" / "bin").glob("libmw_lua.*"))


def lua_script_hashes(m: "ModInfo", store: "ModStore") -> dict:
    """{ścieżka względna małymi literami: sha256} plików skryptów Lua ze wszystkich warstw moda."""
    import hashlib
    import re
    out = {}
    for root, _pl, _ar, _f in store.layers(m):
        root = Path(root)
        # tylko pliki .omwscripts z katalogu głównego (content= OpenMW) i scripts/ – bez przeglądania modeli i tekstur
        # (Tamriel Data: 54 tys. plików)
        top = list(root.iterdir())
        found = [p for p in top if p.is_file() and p.suffix.lower() == ".omwscripts"]
        for d in top:
            if d.is_dir() and d.name.lower() == "scripts":
                found += [p for p in d.rglob("*") if p.is_file() and p.suffix.lower() == ".lua"]
        # moduły spoza scripts/ wczytywane przez te skrypty (dane MWSE wspólne z wersją OpenMW)
        names = {d.name.lower(): d for d in top if d.is_dir()}
        for p in list(found):
            for q in re.findall(r"""require\s*\(?\s*['"](mwse[./][^'"]+)['"]""",
                                p.read_text(encoding="utf-8", errors="replace"), re.I):
                parts = re.split(r"[./]", q)
                cand = names.get("mwse")
                f = cand.joinpath(*parts[1:]).with_suffix(".lua") if cand else None
                if f is not None and f.is_file() and f not in found:
                    found.append(f)
        for p in found:
            out[p.relative_to(root).as_posix().lower()] = hashlib.sha256(p.read_bytes()).hexdigest()
    return out


def lua_verified(m: "ModInfo", store: "ModStore"):
    """Wpis z lua_verified.json pasujący dokładnie do plików skryptów moda albo None."""
    try:
        entries = json.loads(LUA_VERIFIED.read_text(encoding="utf-8")).get("mods", [])
    except (OSError, ValueError):
        return None
    hashes = lua_script_hashes(m, store)
    for e in entries:
        if hashes and e.get("files") == hashes:
            return e
    return None


def blocking_features(m: "ModInfo", store: "ModStore") -> dict:
    """Mechanizmy blokujące z wybranych warstw moda (folder główny i wybrane foldery dodatkowe): {cecha: liczba}.
    Skrypty Lua zweryfikowanego moda (lua_verified) nie blokują, gdy port ma środowisko Lua (mw_lua); folder MWSE też
    nie – mod ma wtedy sprawdzoną wersję dla OpenMW, który ten folder (poza plikami danych wczytywanymi przez jego
    skrypty) pomija tak samo jak port (np. Tamriel Data, Tamriel Rebuilt)."""
    out: dict = {}
    for _root, _pl, _ar, features in store.layers(m):
        for k, v in features.items():
            if k in BLOCKING:
                out[k] = out.get(k, 0) + (v if isinstance(v, int) else len(v))
    if "openmw_lua" in out and "openmw_lua_records" not in out and lua_runtime_available() \
            and lua_verified(m, store) is not None:
        out.pop("openmw_lua", None)
        out.pop("mwse_files", None)
    return out


def dependency_sort(entries: list[dict]) -> tuple[list[dict], list[str]]:
    """Stabilne sortowanie topologiczne: każdy plugin za swoimi masterami (jak sortowanie zależności launchera
    OpenMW – ContentModel::sortFiles), poza tym kolejność wejściowa. Zwraca (lista, przesunięte pluginy)."""
    names = {e["file"].lower(): e for e in entries}
    out, placed, moved = [], set(), []
    pending = list(entries)
    while pending:
        progress = False
        for e in list(pending):
            deps = [m.lower() for m in e.get("masters", []) if m.lower() in names and m.lower() != e["file"].lower()]
            if all(d in placed for d in deps):
                out.append(e)
                placed.add(e["file"].lower())
                pending.remove(e)
                progress = True
                break
        if not progress:                       # cykl zależności – zostawiamy resztę w kolejności wejściowej
            out.extend(pending)
            break
    idx = {e["file"].lower(): i for i, e in enumerate(entries)}
    for e in entries:                          # pluginy, których master stał na liście za nimi
        if any(idx.get(m.lower(), -1) > idx[e["file"].lower()] for m in e.get("masters", [])):
            moved.append(e["file"])
    return out, moved


def resolve(base: InstallConfig, enabled_mod_ids: list[str], store: ModStore,
            base_files: set[str] | None = None, disabled_plugins: set | None = None,
            plugin_order: list | None = None) -> Resolution:
    """Kolejność domyślna: pliki gry/mastery (baza, potem mody), następnie pozostałe (baza, potem mody), w obrębie
    moda alfabetycznie. plugin_order (nazwy) – jawna kolejność użytkownika; potem każdy plugin za swoimi masterami.
    disabled_plugins – pliki wyłączone (OpenMW: odznaczone w Data Files)."""
    disabled = {d.lower() for d in (disabled_plugins or ())}
    cfg = InstallConfig(list(base.data_dirs), list(base.archives), [], groundcover=list(base.groundcover),
                        origin=base.origin)
    esm, esp = [], []
    for c in base.content:
        e = {"file": Path(c).name, "path": c, "mod": "", "masters": _masters(c),
             "is_master": Path(c).suffix.lower() in MASTER_EXT, "groundcover": False}
        (esm if e["is_master"] else esp).append(e)
    res = Resolution(cfg)
    sig = hashlib.sha256()
    providers: dict[str, list[str]] = {}
    if base_files:
        for f in base_files:
            providers[f] = [tr('(gra)')]
    mods = []
    for mid in enabled_mod_ids:
        m = store.get(mid)
        if m is None:
            res.missing_mods.append(mid)
            continue
        blk = blocking_features(m, store)
        if blk and not m.allow_unsupported:
            res.blocked.append({"mod": m.id, "name": m.name, "features": blk})
            sig.update(f"blocked:{m.id};".encode())
            continue
        mods.append(m)
        feats: dict = {}
        verified = lua_verified(m, store) if lua_runtime_available() else None
        if verified is not None:
            sig.update(f"lua:{verified.get('name', '')}:{verified.get('verified', '')};".encode())
        for root, plugins, archives, features in store.layers(m):
            cfg.data_dirs.append(str(root))
            if verified is not None:          # etap 11B: zweryfikowany mod Lua – .omwscripts do konfiguracji gry
                for rel in features.get("openmw_lua", []):
                    # „content=” OpenMW wskazuje plik przez VFS: ten sam .omwscripts z dwóch modów (Tamriel Data jest też
                    # w Tamriel Rebuilt) działa raz, w wersji z ostatniego katalogu
                    same = [i for i, q in enumerate(cfg.lua_scripts) if Path(q).name.lower() == Path(rel).name.lower()]
                    if same:
                        cfg.lua_scripts[same[0]] = str(root / rel)
                    else:
                        cfg.lua_scripts.append(str(root / rel))
            cfg.archives.extend(str(root / a) for a in archives)
            for p in plugins:
                e = {"file": p["file"], "path": str(root / p["file"]), "mod": m.id, "masters": list(p["masters"]),
                     "is_master": bool(p["is_master"]), "groundcover": bool(p.get("groundcover"))}
                (esm if e["is_master"] else esp).append(e)
            for feat, val in features.items():
                n = val if isinstance(val, int) else len(val)
                feats[feat] = feats.get(feat, 0) + n
        for feat, n in feats.items():
            if verified is not None and feat in ("openmw_lua", "openmw_lua_files"):
                continue                      # obsługiwane przez środowisko Lua portu (lua_verified.json)
            if feat in UNSUPPORTED:
                res.unsupported.append({"mod": m.id, "feature": feat, "detail": UNSUPPORTED[feat], "count": n})
        sig.update(f"{m.id}:{m.archive_sha256}:{'|'.join(m.extra_roots)};".encode())
        for f in store.file_list(m):
            providers.setdefault(f, []).append(m.id)
    entries = esm + esp
    if plugin_order:
        pos = {n.lower(): i for i, n in enumerate(plugin_order)}
        default = {id(e): i for i, e in enumerate(entries)}     # nieznane jawnej kolejności – za nią, domyślnie
        entries.sort(key=lambda e: pos.get(e["file"].lower(), len(pos) + default[id(e)]))
    entries, res.order_fixed = dependency_sort(entries)
    for e in entries:
        e["enabled"] = e["file"].lower() not in disabled
    res.entries = [{k: v for k, v in e.items() if k != "path"} for e in entries]
    active = [e for e in entries if e["enabled"]]
    cfg.content = [e["path"] for e in active if not e["groundcover"]]
    # wtyczka roślinności: osobna lista (openmw.cfg groundcover=), nie content
    cfg.groundcover.extend(e["path"] for e in active if e["groundcover"])
    res.content = [Path(c).name for c in cfg.content]
    seen: list[str] = []
    for e in active:
        if e["groundcover"]:
            continue
        missing = [x for x in e["masters"] if x.lower() not in seen]
        if missing and e["mod"]:
            res.missing_masters.append({"plugin": e["file"], "mod": e["mod"], "missing": missing})
        seen.append(e["file"].lower())
    sig.update(("|".join(res.content) + "#" + "|".join(Path(g).name for g in cfg.groundcover)).encode())
    for f, prov in sorted(providers.items()):
        if len(prov) > 1:
            res.conflicts.append({"file": f, "providers": prov, "winner": prov[-1]})
    res.signature = sig.hexdigest()
    return res


def _masters(path) -> list:
    try:
        return [m for m, _ in read_header(path).masters]
    except Exception:  # noqa: BLE001
        return []
