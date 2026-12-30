"""refindex.json: obiekty nazwane tylko w wynikach rozmów (np. "skrzynia"->AddItem) – bez nich AddItem na niewczytanej
komórce trafiał w próżnię (TG_LootAldruhnMG, skrzynia Anarerena)."""
from types import SimpleNamespace as NS

from mwconv.pipeline import _ref_index, _script_objects

BODY = [["call", None, "journal", [["str", "tg_loot"], ["num", 10.0]]],
        ["if", [[["num", 1.0], [["call", "chest_quest", "additem", [["str", "tanto"], ["num", 1.0]]]]]]]]
DIALOGUES = [{"infos": [{"id": "1"}, {"id": "2", "result_body": BODY}]}]


def _world():
    def cell(*refs):
        return NS(refs={i: NS(sid=s, ref=NS(base=b)) for i, (s, b) in enumerate(refs)})
    return NS(records={"SCPT": {}, "NPC_": {}, "CREA": {}}, objects={},
              cells={"int:b": cell(("m#3", "Chest_Quest")), "int:a": cell(("m#1", "other"), ("m#2", "chest_quest"))})


def test_dialogue_results_name_objects():
    assert "chest_quest" not in _script_objects(_world())
    assert "chest_quest" in _script_objects(_world(), DIALOGUES)


def test_ref_index_has_container_from_dialogue(tmp_path):
    out = {}
    try:
        _ref_index(_world(), tmp_path, lambda p, d: out.setdefault(p.name, d), DIALOGUES)
    except AttributeError:
        pass                                      # dalsza część (znaczniki podróży) potrzebuje pełnych danych świata
    assert out["refindex.json"]["chest_quest"] == {"sid": "m#2", "cell": "int:a", "n": 2}
    assert "other" not in out["refindex.json"]
