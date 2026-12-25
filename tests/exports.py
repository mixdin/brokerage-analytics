"""Cross-check exported measures with the trade-level file. Standard library only."""
import csv
from decimal import Decimal
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "data"


def read(name):
    with (root / name).open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


trades = read("trades.csv")
months = read("05_monthly.csv")
pareto = read("07_pareto.csv")
assert len(trades) == len({r["trade_id"] for r in trades}) == 1634
assert len(months) == 12 and len(pareto) == 100
for m in months:
    group = [r for r in trades if r["trade_date"][:7] == m["Месяц"][:7]]
    assert len(group) == int(m["Количество сделок"])
    assert len({r["client_id"] for r in group}) == int(m["Активные клиенты"])
    for field, column in [("turnover", "Торговый оборот"), ("commission", "Выручка брокера")]:
        exact = sum(Decimal(r[field]) for r in group)
        assert abs(exact - Decimal(m[column])) <= Decimal("0.005")
assert pareto[19]["Накопительная доля выручки (%)"] == "44.34"
assert pareto[0]["Клиентов для достижения 80%"] == "44"
assert sum(int(r["Всего заявок"]) for r in read("06_execution.csv")) == 1035
assert sum(int(r["Количество клиентов"]) for r in read("04_segments.csv")) == 100
assert sum(int(r["Количество сделок"]) for r in read("03_tariffs.csv")) == len(trades)
assert len(read("02_instruments.csv")) == 10 and read("01_geography.csv")
print("CSV checks passed")
