"""Krew trafień: w danych gry nazwy modeli i tekstur są w [Blood] Morrowind.ini (nie w GMST) – muszą trafić do
fallbacks.json i do listy konwertowanych zasobów (bez nich combat/local.lua kończył się błędem i krwi nie było)."""
from types import SimpleNamespace

from mwconv import fallbacks, pipeline


def test_blood_from_ini(tmp_path):
    (tmp_path / "Data Files").mkdir()
    (tmp_path / "Morrowind.ini").write_text("[Blood]\nModel 0=BloodSplat.nif\nModel 1=BloodSplat2.nif\nTexture 0=Tx_Blood.tga\n", encoding="cp1252")
    v = fallbacks.find_values(SimpleNamespace(origin="", data_dirs=[str(tmp_path / "Data Files")]))
    assert v["Blood_Model_0"] == "BloodSplat.nif" and v["Blood_Texture_0"] == "Tx_Blood.tga"
    vfs = SimpleNamespace(resolve_mesh=lambda s: "meshes/" + s.lower(), resolve_texture=lambda s: "textures/" + s.lower())
    world = SimpleNamespace(records={"GMST": {}})
    assert pipeline._blood_models(world, vfs, v) == {"meshes/bloodsplat.nif", "meshes/bloodsplat2.nif"}
    assert pipeline._blood_textures(world, vfs, v) == {"textures/tx_blood.tga"}
    world.records["GMST"]["blood_model_0"] = {"value": "mod.nif"}
    assert "meshes/mod.nif" in pipeline._blood_models(world, vfs, v)


def test_blood_from_openmw_cfg(tmp_path):
    p = tmp_path / "openmw.cfg"
    p.write_text("fallback=Blood_Model_0,BloodSplat.nif\nfallback=Weather_Clear_Clouds_Texture,x.tga\n", encoding="utf-8")
    v = fallbacks.find_values(SimpleNamespace(origin=str(p), data_dirs=[]))
    assert v["Blood_Model_0"] == "BloodSplat.nif"
