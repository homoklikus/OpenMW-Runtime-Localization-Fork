#!/usr/bin/env python3
"""Weryfikacja eksportu świata konwertera (etap 11): niezależnie od pipeline'u wczytuje pliki zawartości, odtwarza
w pamięci komórki, rekordy, indeks referencji i dialogi tak jak eksport świata i porównuje bajt po bajcie z plikami
w <out>/world. Niczego nie zapisuje w katalogu konwersji.

    python3 tools/verify_world_export.py --out KATALOG_KONWERSJI --data "…/Data Files" [--data …] \
        [--archive …/Morrowind.bsa …] [--all-cells]

Sprawdza też: sumy SHA-256 plików zawartości z manifestu, wersję eksportu w export_state.json, komplet plików
komórek z index.json (istnienie, JSON), wynik walidacji rekordów (manifest „validation”).
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "converter"
sys.path.insert(0, str(ROOT))

from mwconv import pipeline  # noqa: E402
from mwconv import records as recdec  # noqa: E402
from mwconv import dialogue as dialmod  # noqa: E402
from mwconv.vfs import Vfs  # noqa: E402
from mwconv.world import (cell_file_rel, cell_to_json, load_world, model_glb_rel, select_cells)  # noqa: E402


def same(a, b, tol: float = 1e-9) -> bool:
    """Równość JSON z tolerancją ostatnich bitów liczb zmiennoprzecinkowych (inna biblioteka matematyczna/CPU niż
    przy konwersji – np. kwaterniony drzwi różnią się o 1 ULP)."""
    if isinstance(a, float) or isinstance(b, float):
        return isinstance(a, (int, float)) and isinstance(b, (int, float)) and abs(a - b) <= tol * max(1.0, abs(a), abs(b))
    if isinstance(a, dict):
        return isinstance(b, dict) and a.keys() == b.keys() and all(same(a[k], b[k], tol) for k in a)
    if isinstance(a, list):
        return isinstance(b, list) and len(a) == len(b) and all(same(x, y, tol) for x, y in zip(a, b))
    return a == b


class Compare:
    def __init__(self, wdir: Path, base_wdir: Path | None = None):
        self.wdir = wdir
        self.base_wdir = base_wdir
        self.ok = 0
        self.diff: list[str] = []
        self.missing: list[str] = []
        self.seen: set[str] = set()
        self.float_only = 0

    def write_json(self, path, obj, compact: bool = False):
        path = Path(path)
        rel = path.relative_to(self.wdir).as_posix()
        self.seen.add(rel)
        if not path.is_file() and self.base_wdir is not None and (self.base_wdir / rel).is_file():
            path = self.base_wdir / rel           # nakładka profilu: plik identyczny z bazą leży w bazie
        if compact:
            data = json.dumps(obj, ensure_ascii=False, separators=(",", ":"))
        else:
            data = json.dumps(obj, ensure_ascii=False, indent=1)
        if not path.is_file():
            self.missing.append(rel)
        elif path.read_text(encoding="utf-8") != data:
            if same(json.loads(data), json.loads(path.read_text(encoding="utf-8"))):
                self.float_only += 1
                self.ok += 1
            else:
                self.diff.append(rel)
        else:
            self.ok += 1


def sha256(p: Path) -> str:
    h = hashlib.sha256()
    with open(p, "rb") as fh:
        for b in iter(lambda: fh.read(1 << 20), b""):
            h.update(b)
    return h.hexdigest()


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", required=True)
    ap.add_argument("--data", action="append", default=[])
    ap.add_argument("--archive", action="append", default=[])
    ap.add_argument("--all-cells", action="store_true")
    ap.add_argument("--base-out", help="konwersja bazowa – świat profilu jest nakładką (brakujące pliki z bazy)")
    a = ap.parse_args()
    out = Path(a.out)
    wdir = out / "world"
    rep: dict = {"problems": []}
    man = json.loads((wdir / "manifest.json").read_text())
    st = json.loads((out / ".mwconv" / "export_state.json").read_text())
    rep["export_version"] = st["key"].get("world")
    rep["expected_version"] = pipeline.WORLD_EXPORT_VERSION
    if rep["export_version"] != rep["expected_version"] or not st.get("complete"):
        rep["problems"].append("wersja eksportu lub brak „complete”")
    content = []
    for c in man["content"]:
        p = next((Path(d) / c["name"] for d in a.data if (Path(d) / c["name"]).is_file()), None)
        if p is None:
            rep["problems"].append(f"brak pliku zawartości {c['name']}")
            continue
        if sha256(p) != c["sha256"]:
            rep["problems"].append(f"{c['name']}: inna suma SHA-256 niż w manifeście")
        content.append(p)
    world = load_world(content)
    rep["validation_equal"] = world.validation == man.get("validation")
    if not rep["validation_equal"]:
        rep["problems"].append("walidacja rekordów różna od manifestu")
    keys = select_cells(world, (), (), a.all_cells)
    idx = json.loads((wdir / "index.json").read_text())

    def wfile(rel):
        p = wdir / rel
        return p if p.is_file() or bw is None else bw / rel
    ikeys = [c["key"] for c in idx["cells"]]
    rep["cells_expected"] = len(keys)
    rep["cells_index"] = len(ikeys)
    if sorted(keys) != sorted(ikeys):
        rep["problems"].append(f"komórki: oczekiwane {len(keys)}, w index.json {len(ikeys)}")
    bw = Path(a.base_out) / "world" if a.base_out else None
    cmp = Compare(wdir, bw)
    for k in keys:
        cmp.write_json(wdir / cell_file_rel(k), cell_to_json(world.cells[k], world))
    vfs = Vfs.from_install([Path(d) for d in a.data], [Path(x) for x in a.archive])
    for bp in world.records.get("BODY", {}).values():
        mk = vfs.resolve_mesh(bp["model"]) if bp.get("model") else None
        if mk:
            bp["glb"] = model_glb_rel(mk)
    exported_index = json.loads(wfile("records/index.json").read_text())
    extra = {k: exported_index[k] for k in ("actor", "additional_anims") if k in exported_index}
    recdec.export(world.records, wdir, cmp.write_json, extra_index=extra)
    pipeline._ref_index(world, wdir, cmp.write_json)
    dialmod.export(world.dialogue.finish(), wdir, cmp.write_json)
    rep["files_equal"] = cmp.ok
    rep["files_equal_within_float_ulp"] = cmp.float_only
    rep["files_different"] = cmp.diff[:50]
    rep["files_different_count"] = len(cmp.diff)
    rep["files_missing"] = cmp.missing[:50]
    if cmp.diff or cmp.missing:
        rep["problems"].append(f"{len(cmp.diff)} plików różnych, {len(cmp.missing)} brakujących")
    bad_json = []
    for c in idx["cells"]:
        try:
            json.loads(wfile(c["file"]).read_text())
        except (OSError, ValueError):
            bad_json.append(c["file"])
    rep["cell_files_unreadable"] = bad_json[:20]
    if bad_json:
        rep["problems"].append(f"{len(bad_json)} nieczytelnych plików komórek")
    rep["ok"] = not rep["problems"]
    print(json.dumps(rep, ensure_ascii=False, indent=1))
    return 0 if rep["ok"] else 1


if __name__ == "__main__":
    sys.exit(main())
