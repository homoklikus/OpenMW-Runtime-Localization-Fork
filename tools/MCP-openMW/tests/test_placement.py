"""Etap 10: walidacja pozycji testowych – geometria (bez danych gry)."""

from __future__ import annotations

import numpy as np

from openmw_mcp import placement as pl


def _box_tris(lo, hi):
    lo, hi = np.array(lo, float), np.array(hi, float)
    c = np.array([[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])])
    quads = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    t = []
    for a, b, cc, d in quads:
        t += [[c[a], c[b], c[cc]], [c[a], c[cc], c[d]]]
    return np.array(t)


def _world(boxes, ground=0.0):
    cols = []
    for name, lo, hi in boxes:
        tr = _box_tris(lo, hi)
        p = tr.reshape(-1, 3)
        cols.append(pl.Collider(name, tr, p.min(axis=0), p.max(axis=0)))
    return pl.World(cols, (lambda x, y: ground) if ground is not None else None, 0.0 if ground is not None else None)


BOX = ((0.0, 0.0, 64.0), (29.0, 29.0, 64.0))


def test_tri_box_overlap_basic():
    tri = np.array([[[-10, -10, 0], [10, -10, 0], [0, 10, 0]]], float)
    assert pl.tri_box_overlap(tri, np.array([0, 0, 0.0]), np.array([1, 1, 1.0]))[0]
    assert not pl.tri_box_overlap(tri, np.array([0, 0, 5.0]), np.array([1, 1, 1.0]))[0]
    assert not pl.tri_box_overlap(tri, np.array([20, 20, 0.0]), np.array([1, 1, 1.0]))[0]


def test_open_ground_ok_and_feet_on_terrain():
    w = _world([], ground=100.0)
    r = pl.check_actor(w, [0, 0, 300], BOX)
    assert r["ok"] and abs(r["feet_z"] - 100.0) < 1e-6 and r["ground"] == "teren"


def test_inside_building_rejected():
    w = _world([("dom", (-200, -200, 0), (200, 200, 400))], ground=0.0)
    r = pl.check_actor(w, [0, 0, 50], BOX)
    # start z = max(50, 0) + 20 – bryła wewnątrz ścian? wnętrze pudła jest puste, ale postać ląduje na dnie (z=0)
    # i stoi w zamkniętej bryle – stopy na terenie/podłodze, bez przecięć; sprawdzenie dachu: start pod dachem
    assert r["feet_z"] == 0.0
    r2 = pl.check_actor(w, [180, 0, 50], BOX)          # bryła przecina ścianę x=200
    assert not r2["ok"] and any("dom" in x for x in r2["reasons"])


def test_lands_on_roof_when_dropped_from_above():
    w = _world([("dach", (-200, -200, 390), (200, 200, 400))], ground=0.0)
    r = pl.check_actor(w, [0, 0, 1000], BOX)
    assert r["ok"] and abs(r["feet_z"] - 400.0) < 1e-6 and "dach" in r["ground"]


def test_camera_inside_closed_box_and_free():
    w = _world([("skrzynia", (-50, -50, 0), (50, 50, 100))], ground=None)
    assert not pl.check_camera(w, [0, 0, 50])["ok"]
    assert pl.check_camera(w, [0, 0, 300])["ok"]
    assert not pl.check_camera(w, [49, 0, 50])["ok"]


def test_suggest_moves_out_of_wall():
    w = _world([("mur", (-20, -500, 0), (20, 500, 300))], ground=0.0)
    s = pl.suggest(w, [0, 0, 10], BOX)
    assert s is not None and s["ok"] and s["moved_by"] >= 32


def test_request_points_crime_requires_explicit_positions():
    pts, errs = pl.request_points("ai", {"pos": [1, 2, 3], "crime": {"victim": "a", "guard": "b"}})
    assert errs and "crime.player_pos" in errs[0] and len(pts) == 1
    pts, errs = pl.request_points("ai", {"pos": [1, 2, 3], "crime": {"victim": "a", "guard": "b", "player_pos": [0, 0, 0],
                                                                    "victim_pos": [50, 0, 0], "guard_pos": [400, 0, 0]}})
    assert not errs and [p["id"] for p in pts] == ["gracz", "napaść: gracz", "napaść: ofiara (a)", "napaść: strażnik (b)"]


def test_request_points_ranged_and_swim():
    pts, _ = pl.request_points("ranged", {"cell": "Vivec, Arena Pit", "pos": [0, -250, -470], "victim_pos": [0, 200, -470],
                                          "victim": "guar"})
    assert [p["interior"] for p in pts] == ["Vivec, Arena Pit"] * 2
    pts, _ = pl.request_points("swim", {"pos": [0, 0, 0], "eye_pos": [1, 1, 300]})
    assert len(pts) == 2 and pts[0].get("water_expected")
