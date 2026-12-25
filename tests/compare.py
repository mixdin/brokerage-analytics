from pathlib import Path
import csv
from collections import Counter

# Порядок при равных значениях может отличаться. Сравниваем также кратность строк.
base = Path(__file__).resolve().parents[1]
for name in sorted((base / "data").glob("*.csv")):
    with name.open(encoding="utf-8-sig", newline="") as new, (
        base / "reference" / name.name
    ).open(encoding="utf-8-sig", newline="") as old:
        actual, expected = csv.reader(new), csv.reader(old)
        assert next(actual) == next(expected), name.name
        assert Counter(map(tuple, actual)) == Counter(map(tuple, expected)), name.name
    print("OK", name.name)
