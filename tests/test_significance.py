"""The chi-square test against values that can be checked in any statistics table."""
import pytest

import significance


@pytest.mark.parametrize("statistic, freedom, p", [(5.991, 2, 0.05), (9.210, 2, 0.01), (9.488, 4, 0.05), (0, 2, 1)])
def test_table_values(statistic, freedom, p):
    assert significance.p_value(statistic, freedom) == pytest.approx(p, abs=0.0002)


def test_equal_and_different_groups():
    assert significance.chi_square([(10, 100), (20, 200), (30, 300)]) == (pytest.approx(0), pytest.approx(1))
    statistic, p = significance.chi_square([(10, 100), (30, 100), (20, 100)])  # 20 expected in each group: 200 / 20 + 200 / 80
    assert statistic == pytest.approx(12.5) and p < 0.01
