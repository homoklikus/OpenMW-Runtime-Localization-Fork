"""Analiza statystyczna porównań (tools/compare_stats.py)."""
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
import compare_stats as cs  # noqa: E402


def _runs(mean, n, seed, word="a"):
    r = random.Random(seed)
    return [{"fixed": 5, "x": r.gauss(mean, 1.0), "w": r.choice([word, "b"])} for _ in range(n)]


def test_same_distribution_and_constant_fields():
    rep = cs.analyse(_runs(10, 20, 1), _runs(10, 20, 2))
    assert rep["zgodność"] and rep["liczba"]["zgodne"] == 1 and rep["liczba"]["losowe-ok"] == 2
    assert rep["losowe"][".x"]["wykrywalna_różnica"] > 0


def test_shifted_distribution_detected():
    rep = cs.analyse(_runs(10, 20, 1), _runs(12, 20, 2))
    assert ".x" in rep["różnice"] and rep["różnice"][".x"]["wynik"] == "losowe-różne"
    rep = cs.analyse(_runs(10, 20, 1, "a"), _runs(10, 20, 2, "c"))
    assert rep["różnice"][".w"]["wynik"] == "losowe-różne"


def test_constant_difference_and_too_few_runs():
    rep = cs.analyse([{"x": 1}] * 3, [{"x": 2}] * 3)
    assert rep["różnice"][".x"]["wynik"] == "różne"
    rep = cs.analyse(_runs(10, 3, 1), _runs(30, 3, 2))
    assert rep["losowe"][".x"]["wynik"] == "za-mało" and not rep["zgodność"]


def test_repeatability():
    assert cs.repeatability({"a": 1.0, "b": "x"}, {"a": 1.004, "b": "y"}) == [".b"]


def test_large_values_use_printed_precision():
    a = [{"d": 123456.0}] * 4
    assert cs.analyse(a, [{"d": 123456.4}] * 4, tol=0.01)["zgodność"]
    assert not cs.analyse(a, [{"d": 123458.0}] * 4, tol=0.01)["zgodność"]
    assert not cs.analyse([{"d": 10.0}] * 4, [{"d": 10.4}] * 4, tol=0.01)["zgodność"]
