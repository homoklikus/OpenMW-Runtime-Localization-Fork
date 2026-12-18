"""Etap 11: pliki zawartości modów wg OpenMW 0.51 (esmloader.cpp, esmstore.cpp, store.cpp, load*.cpp).

Usuwanie tylko podrekordem DELE, rekordy z flagą Ignored pomijane, bieżący dialog wspólny dla wszystkich plików,
usunięte i pozasklepowe rekordy nie zerują bieżącego dialogu, master brakujący lub wczytywany później, nieznane
typy rekordów."""
import struct
import subprocess
import sys

from mwconv.esm import writer as W
from mwconv.world import content_problems, load_world


def write(path, recs, masters=(), is_master=False):
    path.write_bytes(W.header(list(masters), len(recs), is_master=is_master) + b"".join(recs))
    return str(path)


def book(bid, name="Book", deleted=False, flags=0):
    subs = [W.sub("NAME", W.zs(bid)), W.sub("FNAM", W.zs(name)),
            W.sub("BKDT", struct.pack("<fiiii", 1.0, 10, 0, -1, 10))]
    if deleted:
        subs.append(W.sub("DELE", b"\0\0\0\0"))
    return W.record("BOOK", subs, flags=flags)


def test_delete_only_by_dele_and_ignored_flag(tmp_path):
    base = write(tmp_path / "base.esm", [book("bk_a"), book("bk_b"), book("bk_c"), book("bk_d")], is_master=True)
    patch = write(tmp_path / "patch.esp", [
        book("bk_a", flags=0x20),                       # flaga nagłówka 0x20 bez DELE – OpenMW nie usuwa (nadpisanie)
        book("bk_b", deleted=True),                     # DELE – usunięty
        book("bk_c", "Zmieniona", flags=0x1000),        # FLAG_Ignored – rekord pominięty, zostaje wersja z bazy
        book("bk_d", deleted=True, flags=0x1000),       # usunięcie z flagą Ignored – pominięte
        book("bk_new", "Nowa")], masters=[("base.esm", 0)])
    w = load_world([base, patch])
    b = w.records["BOOK"]
    assert "bk_a" in b and b["bk_a"]["source"] == "patch.esp"
    assert "bk_b" not in b
    assert b["bk_c"]["name"] == "Book" and b["bk_c"]["source"] == "base.esm"
    assert "bk_d" in b
    assert b["bk_new"]["name"] == "Nowa"
    assert w.record_counts.get("ignored") == 2


def test_dialogue_continues_across_files(tmp_path):
    base = write(tmp_path / "base.esm", [W.dial("Background", 0), W.info("1", "", "", "pierwsza")], is_master=True)
    # plugin zaczyna się od INFO bez DIAL: EsmLoader::mDialogue – dopisanie do dialogu z poprzedniego pliku
    patch = write(tmp_path / "patch.esp", [W.info("2", "1", "", "druga"),
                                           W.dial("Topic B", 0), W.info("b1", "", "", "b"),
                                           book("bk_x", deleted=True),      # usunięty rekord – nie zeruje dialogu
                                           W.info("b2", "b1", "", "b2"),
                                           W.record("SKIL", [W.sub("INDX", struct.pack("<i", 0)),
                                                             W.sub("SKDT", struct.pack("<iiffff", 0, 0, 1, 1, 1, 1)),
                                                             W.sub("DESC", W.zs("x"))]),   # SKIL – nie zeruje
                                           W.info("b3", "b2", "", "b3"),
                                           book("bk_y"),                    # zwykły rekord – zeruje
                                           W.info("sierota", "", "", "bez dialogu")],
                   masters=[("base.esm", 0)])
    w = load_world([base, patch])
    res = w.dialogue.finish()
    assert [i["id"] for i in res["dialogues"]["background"]["infos"]] == ["1", "2"]
    assert [i["id"] for i in res["dialogues"]["topic b"]["infos"]] == ["b1", "b2", "b3"]
    assert w.dialogue.orphan_infos == 1


def test_content_problems_missing_and_order(tmp_path):
    a = write(tmp_path / "a.esm", [book("bk_a")], is_master=True)
    b = write(tmp_path / "b.esp", [book("bk_b")], masters=[("a.esm", 0)])
    c = write(tmp_path / "c.esp", [book("bk_c")], masters=[("nieznany.esm", 0)])
    assert content_problems([a, b]) == []
    p = content_problems([b, a, c])
    assert any("b.esp" in x and "a.esm" in x and "później" in x for x in p)
    assert any("c.esp" in x and "brak mastera nieznany.esm" in x for x in p)
    w = load_world([b, a])
    assert w.missing_masters == [{"plugin": "b.esp", "master": "a.esm", "problem": "później"}]


def test_unknown_record_and_cli_refuses(tmp_path):
    a = write(tmp_path / "a.esm", [book("bk_a"), W.record("XXXX", [W.sub("NAME", W.zs("q"))])], is_master=True)
    w = load_world([a])
    assert w.unknown_records == {"a.esm": {"XXXX": 1}}
    # CLI: OpenMW nie wczyta takiego zestawu – konwersja kończy się kodem 4 bez wyników świata
    out = tmp_path / "out"
    r = subprocess.run([sys.executable, "-m", "mwconv", "convert", "--data", str(tmp_path), "--content", "a.esm",
                        "--out", str(out), "--all-cells"], capture_output=True, text=True)
    assert r.returncode == 4 and "nieznane rekordy XXXX" in r.stderr
    b = write(tmp_path / "b.esp", [book("bk_b")], masters=[("brak.esm", 0)])
    r = subprocess.run([sys.executable, "-m", "mwconv", "convert", "--data", str(tmp_path), "--content", "b.esp",
                        "--out", str(out), "--all-cells"], capture_output=True, text=True)
    assert r.returncode == 4 and "brak mastera brak.esm" in r.stderr
    assert not (out / "world" / "index.json").exists()


def _mgef(idx):
    return W.record("MGEF", [W.sub("INDX", struct.pack("<i", idx)),
                             W.sub("MEDT", struct.pack("<ifiiiifff", 2, 5.0, 0, 255, 0, 0, 1.0, 1.0, 1.0))])


def _enam(eff, skill=-1, attr=-1):
    return W.sub("ENAM", struct.pack("<hbbiiiii", eff, skill, attr, 0, 0, 10, 5, 10))


def test_validate_like_esmstore(tmp_path):
    from mwconv.esm.writer import cell, ref_subs
    base = write(tmp_path / "base.esm", [
        W.record("CLAS", [W.sub("NAME", W.zs("Acrobat"))]), W.record("CLAS", [W.sub("NAME", W.zs("Warrior"))]),
        W.record("RACE", [W.sub("NAME", W.zs("Argonian"))]), W.record("RACE", [W.sub("NAME", W.zs("Nord"))]),
        W.record("FACT", [W.sub("NAME", W.zs("Guild"))]),
        W.record("SCPT", [W.sub("SCHD", W.zs("goodscript").ljust(52, b"\0")), W.sub("SCTX", W.zs("begin goodscript\nend"))]),
        W.record("NPC_", [W.sub("NAME", W.zs("n1")), W.sub("RNAM", W.zs("Nord")), W.sub("CNAM", W.zs("Warrior")),
                          W.sub("ANAM", W.zs("Guild")), W.sub("SCRI", W.zs("goodscript")),
                          W.sub("NPDT", struct.pack("<hBBBBBi", 5, 50, 0, 3, 0, 0, 0))]),
        W.record("CREA", [W.sub("NAME", W.zs("c1")), W.sub("SCRI", W.zs("goodscript"))]),
        _mgef(14), _mgef(17),
        W.record("SPEL", [W.sub("NAME", W.zs("sp1")), W.sub("SPDT", struct.pack("<iii", 0, 5, 0)),
                          _enam(14, attr=3), _enam(17, attr=2), _enam(99)]),
        W.record("MISC", [W.sub("NAME", W.zs("key_x")), W.sub("MCDT", struct.pack("<fii", 0.1, 5, 0))]),
        W.record("MISC", [W.sub("NAME", W.zs("misc_y")), W.sub("MCDT", struct.pack("<fii", 0.1, 5, 0))]),
        W.record("DOOR", [W.sub("NAME", W.zs("door_a")), W.sub("MODL", W.zs("d.nif"))]),
        cell("Test Cell", interior=True, refs=[ref_subs(1, "door_a", (0, 0, 0), extra={"key": "key_x"})]),
    ], is_master=True)
    # mod usuwa frakcję, klasę Warrior, rasę Nord i skrypt – OpenMW poprawia NPC/stworzenie zamiast ich usuwać
    patch = write(tmp_path / "patch.esp", [
        W.record("FACT", [W.sub("NAME", W.zs("Guild")), W.sub("DELE", b"\0\0\0\0")]),
        W.record("CLAS", [W.sub("NAME", W.zs("Warrior")), W.sub("DELE", b"\0\0\0\0")]),
        W.record("RACE", [W.sub("NAME", W.zs("Nord")), W.sub("DELE", b"\0\0\0\0")]),
        W.record("SCPT", [W.sub("SCHD", W.zs("goodscript").ljust(52, b"\0")), W.sub("DELE", b"\0\0\0\0")]),
    ], masters=[("base.esm", 0)])
    w = load_world([base, patch])
    n = w.records["NPC_"]["n1"]
    assert "faction" not in n and n["rank"] == 0
    assert n["class"] == "Acrobat" and n["race"] == "Argonian" and "script" not in n
    assert "script" not in w.records["CREA"]["c1"]
    effs = w.records["SPEL"]["sp1"]["effects"]
    assert [(e["effect"], e["attribute"]) for e in effs] == [(14, -1), (17, 2)]
    assert w.records["MISC"]["key_x"]["key"] and not w.records["MISC"]["misc_y"]["key"]
    fixes = {(v["record"], v["fix"]) for v in w.validation}
    assert {("NPC_", "faction"), ("NPC_", "class"), ("NPC_", "race"), ("NPC_", "script"), ("CREA", "script"),
            ("SPEL", "effect"), ("SPEL", "attribute"), ("MISC", "key")} <= fixes


def _write_tes4_bsa(path, files: dict, version=104, compress=True, embed_names=False):
    """Minimalny zapis BSA TES4 (do testu czytnika): katalogi i pliki w kolejności, zlib."""
    import zlib
    folders: dict = {}
    for full, data in files.items():
        d, _, n = full.replace("/", "\\").rpartition("\\")
        folders.setdefault(d, []).append((n, data))
    aflags = 0x1 | 0x2 | (0x4 if compress else 0) | (0x100 if embed_names else 0)
    names_blob = b"".join(n.encode() + b"\0" for d in folders for n, _ in folders[d])
    folder_names_len = sum(len(d) + 1 for d in folders)
    head_len, frec = 36, 16
    recs_len = len(folders) * frec
    block_len = sum(1 + len(d) + 1 + 16 * len(v) for d, v in folders.items())
    data_off = head_len + recs_len + block_len + len(names_blob)
    blobs, file_recs = [], []
    off = data_off
    for d, v in folders.items():
        for n, data in v:
            body = data
            if compress:
                body = struct.pack("<I", len(data)) + zlib.compress(data)
            if embed_names:
                full = f"{d}\\{n}".encode()
                body = bytes([len(full)]) + full + body
            file_recs.append((len(body), off))
            blobs.append(body)
            off += len(body)
    out = bytearray(struct.pack("<4sIIIIIIII", b"BSA\0", version, 36, aflags, len(folders),
                                sum(len(v) for v in folders.values()), folder_names_len, len(names_blob), 0))
    for d, v in folders.items():
        out += struct.pack("<QII", 0, len(v), 0)
    k = 0
    for d, v in folders.items():
        out += bytes([len(d) + 1]) + d.encode() + b"\0"
        for _ in v:
            out += struct.pack("<QII", 0, *file_recs[k])
            k += 1
    out += names_blob
    for b in blobs:
        out += b
    path.write_bytes(bytes(out))


def test_compressed_tes4_bsa(tmp_path):
    from mwconv.vfs import BsaArchive, CompressedBsaArchive, Vfs
    files = {"meshes/mymod/thing.nif": b"NIF" * 100, "textures/tx_mod.dds": b"DDS" * 50}
    for ver, embed in ((103, False), (104, True)):
        p = tmp_path / f"m{ver}.bsa"
        _write_tes4_bsa(p, files, version=ver, embed_names=embed)
        a = BsaArchive(p)
        assert isinstance(a, CompressedBsaArchive) and a.version == ver
        assert sorted(a.entries) == ["meshes/mymod/thing.nif", "textures/tx_mod.dds"]
        assert a.read("Meshes\\MyMod\\thing.nif") == files["meshes/mymod/thing.nif"]
        v = Vfs.from_install([], [str(p)])
        assert v.read("textures/tx_mod.dds") == files["textures/tx_mod.dds"]
    p = tmp_path / "plain.bsa"
    _write_tes4_bsa(p, files, version=104, compress=False)
    assert BsaArchive(p).read("textures/tx_mod.dds") == files["textures/tx_mod.dds"]


def test_additional_anim_sources(tmp_path):
    """Animation::loadAdditionalAnimations: meshes/X.kf → animations/X/**.kf (rekurencyjnie, alfabetycznie);
    VFS indeksuje katalog animations/ modów."""
    from mwconv.pipeline import additional_kfs
    from mwconv.vfs import Vfs
    d = tmp_path / "Data Files"
    for rel in ("meshes/xbase_anim.kf", "Animations/xbase_anim/b/run.KF", "animations/xbase_anim/a.kf",
                "animations/xbase_anim/notes.txt", "animations/xbase_animkna/x.kf", "animations/other/y.kf"):
        (d / rel).parent.mkdir(parents=True, exist_ok=True)
        (d / rel).write_bytes(b"kf")
    v = Vfs.from_install([d], [])
    assert additional_kfs(v, "meshes/xbase_anim.kf") == ["animations/xbase_anim/a.kf", "animations/xbase_anim/b/run.kf"]
    assert additional_kfs(v, "meshes/xbase_animkna.kf") == ["animations/xbase_animkna/x.kf"]
    assert additional_kfs(v, "animations/other/y.kf") == []


def _levi(lid, items, chance=0, deleted=False):
    subs = [W.sub("NAME", W.zs(lid))]
    if deleted:
        subs.append(W.sub("DELE", b"\0\0\0\0"))
    subs += [W.sub("DATA", struct.pack("<i", 1)), W.sub("NNAM", bytes([chance])),
             W.sub("INDX", struct.pack("<i", len(items)))]
    for iid, lvl in items:
        subs += [W.sub("INAM", W.zs(iid)), W.sub("INTV", struct.pack("<h", lvl))]
    return W.record("LEVI", subs)


def test_leveled_lists_replaced_not_merged(tmp_path):
    """Store<T>::load: rekord z późniejszego pliku zastępuje cały rekord – listy poziomowane nie są scalane
    (scalanie robią narzędzia zewnętrzne, np. tes3merge / delta plugin, jako osobny plugin)."""
    base = write(tmp_path / "base.esm", [_levi("l_loot", [("bk_a", 1), ("bk_b", 5)]), _levi("l_gone", [("bk_a", 1)]),
                                         book("bk_a"), book("bk_b")], is_master=True)
    mod_a = write(tmp_path / "mod_a.esp", [_levi("l_loot", [("bk_a", 1), ("bk_b", 5), ("bk_mod_a", 2)]),
                                           book("bk_mod_a", "A")], masters=[("base.esm", 0)])
    mod_b = write(tmp_path / "mod_b.esp", [_levi("l_loot", [("bk_a", 1), ("bk_mod_b", 3)], chance=10),
                                           _levi("l_gone", [], deleted=True), book("bk_mod_b", "B")],
                  masters=[("base.esm", 0)])
    w = load_world([base, mod_a, mod_b])
    lv = w.records["LEVI"]
    assert [i["id"] for i in lv["l_loot"]["items"]] == ["bk_a", "bk_mod_b"] and lv["l_loot"]["chance_none"] == 10
    assert lv["l_loot"]["source"] == "mod_b.esp" and "l_gone" not in lv
    w2 = load_world([base, mod_b, mod_a])                 # kolejność ładowania odwrotna – wygrywa mod_a
    assert [i["id"] for i in w2.records["LEVI"]["l_loot"]["items"]] == ["bk_a", "bk_b", "bk_mod_a"]
