"""Tests whether conversion differs between devices and between continents, or whether chance explains the variation.

Pearson chi-square test on the exported session table. Sessions of the same user are treated as independent, which
makes a difference look more certain than it is. A result that is not significant is therefore safe to read as such.
"""
import math

import pandas as pd

from warehouse import ROOT


def p_value(statistic, freedom):
    """Upper tail of the chi-square distribution, exact for an even number of degrees of freedom."""
    if freedom % 2:
        raise ValueError("Only even degrees of freedom are supported")
    half, term, total = statistic / 2, 1.0, 1.0
    for i in range(1, freedom // 2):
        term *= half / i
        total += term
    return math.exp(-half) * total


def chi_square(groups):
    """groups: rows of (successes, trials)."""
    share = sum(s for s, _ in groups) / sum(n for _, n in groups)
    statistic = sum((s - n * share) ** 2 / (n * share) + (s - n * share) ** 2 / (n * (1 - share)) for s, n in groups)
    return statistic, p_value(statistic, len(groups) - 1)


def main():
    folder = ROOT / "data" / "export"
    s = pd.read_csv(folder / "fct_session.csv", usecols=["date_key", "country_key", "device", "purchase_events", "funnel_step"])
    s = s.merge(pd.read_csv(folder / "dim_country.csv"), on="country_key").merge(pd.read_csv(folder / "dim_date.csv"), on="date_key")
    located, tracked = s[s.continent != "(not set)"], s[s.is_cart_tracked]
    rows = []
    for test, data, by, success in [("Session conversion by device", s, "device", s.purchase_events > 0), ("Session conversion by continent", located, "continent", located.purchase_events > 0),
                                    ("Ordered funnel conversion by device", tracked, "device", tracked.funnel_step == 4)]:
        groups = success.groupby(data[by]).agg(["sum", "size"])
        statistic, p = chi_square(list(groups.itertuples(index=False, name=None)))
        rows.append({"test": test, "groups": len(groups), "sessions": int(groups["size"].sum()), "lowest_rate": round(float((groups["sum"] / groups["size"]).min()), 5),
                     "highest_rate": round(float((groups["sum"] / groups["size"]).max()), 5), "chi_square": round(statistic, 3), "p_value": round(p, 3)})
        print(f"  {test}: p = {p:.3f}")
    pd.DataFrame(rows).to_csv(ROOT / "validation" / "significance.csv", index=False, lineterminator="\n")


if __name__ == "__main__":
    main()
