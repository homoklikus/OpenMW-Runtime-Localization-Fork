"""Etap 11, pkt 6: duże syntetyczne zestawy modów (setki pluginów) – scalanie rekordów, komórek i dialogów,
łańcuchy masterów, kolejność w launcherze, konflikty plików, nakładka profilu. Nie zastępuje testów Patch for
Purists, Tamriel Data i Tamriel Rebuilt (czekają na archiwa)."""

import json
import shutil
import subprocess
import sys
import time
import zipfile
from pathlib import Path

from mwconv.synthetic_modset import BASE, generate, mod_name
from mwconv.world import content_problems, load_world
from mwcore import install, mods
from tests.test_mwcore import fake_game, paths  # noqa: F401

ROOT = Path(__file__).resolve().parents[2]


def _check_world(w, exp):
    assert not w.missing_masters and not w.unknown_records
    misc = w.records["MISC"]
    assert misc["misc_shared"]["value"] == exp["misc_shared_value"]
    assert sorted(k for k in misc if k.startswith("misc_mod_")) == exp["misc_present"]
    assert not set(exp["misc_deleted"]) & set(misc)
    assert [i["id"] for i in w.records["LEVI"]["l_shared"]["items"]] == exp["levi_items"]
    assert len(w.cells["int:shared hall"].refs) == exp["shared_hall_refs"]
    assert all(k in w.cells for k in exp["ext_cells"])
    infos = w.dialogue.finish()["dialogues"]["shared_topic"]["infos"]
    assert [i["id"] for i in infos] == exp["topic_order"]


def test_large_modset_300_plugins(tmp_path):
    exp = generate(tmp_path, 300)
    paths_ = [tmp_path / c for c in exp["content"]]
    assert content_problems(paths_) == []
    t = time.perf_counter()
    w = load_world(paths_)
    dt = time.perf_counter() - t
    _check_world(w, exp)
    assert dt < 20.0, f"wczytanie 300 pluginów: {dt:.1f} s"
    # zła kolejność w łańcuchu: mod 3 przed swoim masterem (mod 2) – błąd jak w OpenMW
    bad = list(paths_)
    bad[3], bad[4] = bad[4], bad[3]
    assert any("ms_mod_002.esp" in p for p in content_problems(bad))


def test_large_modset_launcher_order_and_conflicts(paths, tmp_path, synth_data):  # noqa: F811
    """150 modów w magazynie launchera: domyślna kolejność, jawna odwrotna kolejność poprawiona do łańcuchów
    masterów, konflikt pliku wspólnego (wygrywa ostatni), wyłączenie jednego moda zgłasza brak mastera u następnych
    w łańcuchu, czas rozwiązania konfiguracji."""
    n = 150
    src = tmp_path / "gen"
    dds = (synth_data["dir"] / "textures" / "menu_thick_border_top.dds").read_bytes()
    exp = generate(src, n, textures=True, dds=dds)
    g = fake_game(tmp_path, synth_data)
    shutil.copy(src / BASE, g / "Data Files" / BASE)
    (g / "Morrowind.ini").write_text("[Archives]\n[Game Files]\nGameFile0=Morrowind.esm\nGameFile1=" + BASE + "\n")
    rep = install.inspect(g)
    store = mods.ModStore(paths)
    ids = []
    for i in range(n):
        z = tmp_path / "zips" / f"m{i:03d}.zip"
        z.parent.mkdir(exist_ok=True)
        with zipfile.ZipFile(z, "w") as zf:
            zf.write(src / mod_name(i), f"Data Files/{mod_name(i)}")
            zf.write(src / "textures" / f"ms_mod_{i:03d}.dds", f"Data Files/textures/ms_mod_{i:03d}.dds")
            zf.write(src / "textures" / "ms_shared.dds", "Data Files/textures/ms_shared.dds")
        ids.append(store.install(z, name=f"MS {i:03d}").id)
    t = time.perf_counter()
    r = mods.resolve(rep.config, ids, store)
    dt = time.perf_counter() - t
    assert r.ok and r.content == ["Morrowind.esm"] + exp["content"] and not r.order_fixed
    shared = [c for c in r.conflicts if c["file"] == "textures/ms_shared.dds"]
    assert shared and shared[0]["winner"] == ids[-1] and len(shared[0]["providers"]) == n
    assert dt < 10.0, f"resolve 150 modów: {dt:.1f} s"
    # jawna odwrotna kolejność: łańcuchy przywracane (każdy za swoim masterem)
    r2 = mods.resolve(rep.config, ids, store, plugin_order=list(reversed(r.content)))
    pos = {c.lower(): i for i, c in enumerate(r2.content)}
    for i in range(n):
        if i % 5:
            assert pos[mod_name(i - 1)] < pos[mod_name(i)]
    assert r2.order_fixed and content_problems([Path(c) for c in r2.config.content]) == []
    # wyłączony mod w łańcuchu: następne mody tego łańcucha zgłaszają brak mastera (OpenMW ich nie wczyta)
    r3 = mods.resolve(rep.config, ids, store, disabled_plugins={mod_name(11)})
    assert {m["plugin"] for m in r3.missing_masters} == {mod_name(12)} and not r3.ok
    # world z pełnej konfiguracji launchera = wynik oczekiwany
    _check_world(load_world(r.config.content), exp)


def test_large_modset_overlay_profile(synth_data, tmp_path):
    """Nakładka profilu na bazie z 60 modami syntetycznymi: świat profilu poprawny (weryfikacja niezależna od
    pipeline'u), usunięcie połowy modów – pozostałości usunięte, świat znów poprawny."""
    from mwconv.install import InstallConfig
    from mwconv.pipeline import Options, run
    src = tmp_path / "Data Files"
    shutil.copytree(synth_data["dir"], src)
    gen = tmp_path / "gen"
    dds = (src / "textures" / "menu_thick_border_top.dds").read_bytes()
    exp = generate(gen, 60, textures=True, dds=dds)
    base_content = [str(src / "mwg_synthtown.esm"), str(src / "mwg_synthtown_patch.esp")]
    base = tmp_path / "base"
    run(InstallConfig([str(src)], [str(src / "synth.bsa")], base_content), Options(out=base, all_cells=True, jobs=1),
        log=lambda _m: None)
    prof = tmp_path / "prof"

    def conv(k):
        cfg = InstallConfig([str(src), str(gen)], [str(src / "synth.bsa")],
                            base_content + [str(gen / c) for c in exp["content"][:k + 1]])
        t = time.perf_counter()
        s = run(cfg, Options(out=prof, all_cells=True, all_textures=True, jobs=1, base_out=base), log=lambda _m: None)
        v = subprocess.run([sys.executable, str(ROOT / "tools" / "verify_world_export.py"), "--out", str(prof),
                            "--base-out", str(base), "--data", str(src), "--data", str(gen), "--archive",
                            str(src / "synth.bsa"), "--all-cells"], capture_output=True, text=True)
        return s, json.loads(v.stdout), time.perf_counter() - t
    s1, v1, _ = conv(60)
    assert v1["ok"], v1
    assert s1["world_export"]["cells"] >= 60 + 1
    s2, v2, _ = conv(30)
    assert v2["ok"], v2
    idx = json.loads((prof / "world" / "index.json").read_text())
    assert not [c for c in idx["cells"] if c["key"] in exp["ext_cells"][31:]]
    assert not (prof / "world" / "cells" / "ext" / "150_0.json").exists()   # komórka usuniętego moda – usunięta
