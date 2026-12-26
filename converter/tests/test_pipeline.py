"""Konwersja przyrostowa, wznowienie, raport."""

import json
import os
import shutil

from mwconv.install import InstallConfig
from mwconv.pipeline import Options, run


def _cfg(d):
    return InstallConfig(data_dirs=[str(d)], archives=[str(d / "synth.bsa")],
                         content=[str(d / "mwg_synthtown.esm"), str(d / "mwg_synthtown_patch.esp")])


def test_incremental_and_resume(synth_data, tmp_path):
    src = tmp_path / "Data Files"
    shutil.copytree(synth_data["dir"], src)
    out = tmp_path / "out"
    opts = Options(out=out, cells=["Synthville"], jobs=1)
    s1 = run(_cfg(src), opts, log=lambda _m: None)
    assert s1["models"]["ok"] == 9 and s1["models"]["errors"] == 0
    assert s1["textures"]["ok"] == 8 + 16 + 3  # 8 tekstur komórki + 16 ramek interfejsu (menu_thin/thick_border_*) + 3 kursory (cursors.lua 0.52)
    # drugi przebieg: nic do zrobienia
    s2 = run(_cfg(src), opts, log=lambda _m: None)
    assert s2["models"]["skipped_unchanged"] == 9 and "converted" not in s2["models"]
    # zmiana mtime bez zmiany treści → SHA-256 potwierdza brak zmian
    nif = src / "meshes" / "synth" / "test_crate.nif"
    os.utime(nif, (1, 1))
    s3 = run(_cfg(src), opts, log=lambda _m: None)
    assert "converted" not in s3["models"]
    # zmiana treści → konwersja jednego modelu
    from mwconv.synthetic import make_windmill
    (src / "meshes" / "synth" / "test_crate.nif").write_bytes(make_windmill())
    s4 = run(_cfg(src), opts, log=lambda _m: None)
    assert s4["models"]["converted"] == 1
    # „przerwana” konwersja: brak pliku wynikowego → odtworzenie tylko jego
    (out / "meshes" / "synth" / "test_hut.glb").unlink()
    s5 = run(_cfg(src), opts, log=lambda _m: None)
    assert s5["models"]["converted"] == 1
    assert s5["world_load"].get("skipped") is True  # ESM/ESP bez zmian ⇒ bez ponownego eksportu świata
    rep = json.loads((out / "reports" / "conversion.json").read_text())
    assert rep["stats"]["world_export"]["cells"] == 5
    # zmiana pluginu ⇒ pełny eksport świata
    esp = src / "mwg_synthtown_patch.esp"
    esp.write_bytes(esp.read_bytes())  # ta sama treść: nadal bez zmian
    assert run(_cfg(src), opts, log=lambda _m: None)["world_load"].get("skipped") is True
    from mwconv.synthetic_world import write_patch2
    write_patch2(src)
    cfg = _cfg(src)
    cfg.content.append(str(src / "mwg_synthtown_patch2.esp"))
    s6 = run(cfg, opts, log=lambda _m: None)
    assert not s6["world_load"].get("skipped") and s6["world_export"]["cells"] == 5
    terrain = json.loads((out / "world" / "terrain" / "0_0.json").read_text())
    assert terrain["texture_palette"] and terrain["heights_f32_b64"]


def test_overlay_removes_outputs_shadowing_base(synth_data, tmp_path):
    """Etap 11: nakładka profilu po zmianie zestawu modów – tekstura zastępująca bazową (mod aktywny) jest w profilu;
    po wyłączeniu moda jej wynik znika z profilu (inaczej zasłaniałby bazę), zasób nowy z usuniętego moda – też;
    aktualizacja moda – ponowna konwersja tylko zmienionego zasobu."""
    src = tmp_path / "Data Files"
    shutil.copytree(synth_data["dir"], src)
    base, prof = tmp_path / "base", tmp_path / "prof"
    run(_cfg(src), Options(out=base, all_cells=True, jobs=1), log=lambda _m: None)
    mod = tmp_path / "mod"
    (mod / "textures").mkdir(parents=True)
    shutil.copy(src / "textures" / "menu_thick_border_top.dds", mod / "textures" / "tx_synth_planks.dds")
    shutil.copy(src / "textures" / "menu_thick_border_top.dds", mod / "textures" / "tx_mod_only.dds")

    def cfg(with_mod):
        c = _cfg(src)
        if with_mod:
            c.data_dirs.append(str(mod))
        return c
    opts = Options(out=prof, all_cells=True, all_textures=True, jobs=1, base_out=base)
    s1 = run(cfg(True), opts, log=lambda _m: None)
    assert s1["textures"]["from_base"] > 0
    assert (prof / "textures" / "tx_synth_planks.png").is_file() and (prof / "textures" / "tx_mod_only.png").is_file()
    # aktualizacja moda: zmieniona jedna tekstura
    shutil.copy(src / "textures" / "menu_thick_border_left.dds", mod / "textures" / "tx_mod_only.dds")
    s2 = run(cfg(True), opts, log=lambda _m: None)
    assert s2["textures"].get("converted") == 1
    # mod wyłączony: wynik zasłaniający bazę i zasób tylko z moda usunięte z profilu
    s3 = run(cfg(False), opts, log=lambda _m: None)
    assert not (prof / "textures" / "tx_synth_planks.png").exists()
    assert not (prof / "textures" / "tx_mod_only.png").exists()
    assert s3["overlay_stale_removed"]["texture"] == 2
    assert not (prof / "textures").exists()                                 # puste katalogi usunięte
    assert (base / "textures" / "tx_synth_planks.png").is_file()           # baza nietknięta


def test_overlay_flora_from_base_without_recompute(synth_data, tmp_path):
    """Etap 11: profil z modem, który nie zmienia terenu – roślinność nie jest liczona od nowa (odcisk wejścia jak
    w bazie), profil nie ma world/flora, gra czyta bazę."""
    src = tmp_path / "Data Files"
    shutil.copytree(synth_data["dir"], src)
    fl = {"enabled": True, "source": "automatic", "density": 1.0, "exclusion_distance": 3.0}
    base, prof = tmp_path / "base", tmp_path / "prof"
    run(_cfg(src), Options(out=base, all_cells=True, jobs=1, flora=fl), log=lambda _m: None)
    assert (base / "world" / "flora" / "index.json").is_file()
    mod = tmp_path / "mod"
    (mod / "textures").mkdir(parents=True)
    shutil.copy(src / "textures" / "menu_thick_border_top.dds", mod / "textures" / "tx_mod_only.dds")
    c = _cfg(src)
    c.data_dirs.append(str(mod))
    s = run(c, Options(out=prof, all_cells=True, jobs=1, flora=fl, base_out=base), log=lambda _m: None)
    assert s["flora"].get("same_as_base") and not (prof / "world" / "flora").exists()
