"""Makes a local copy of the Power BI report that points to data/export on this computer, and opens it.

The copy is in local/, which Git ignores, so no personal folder name ends up in the published files.
"""
import os
import re
import shutil
import sys

from warehouse import ROOT

SOURCE, COPY = ROOT / "powerbi", ROOT / "local" / "powerbi"


def main():
    if not (ROOT / "data" / "export" / "fct_session.csv").exists():
        raise SystemExit("No data. Run scripts/pipeline.py first")
    if COPY.exists():
        shutil.rmtree(COPY)
    shutil.copytree(SOURCE, COPY)
    file = COPY / "DigitalCommerce.SemanticModel" / "definition" / "expressions.tmdl"
    text = file.read_bytes().decode("utf-8")
    folder = str(ROOT / "data" / "export")
    text, changed = re.subn(r'(expression ExportFolder = )"[^"]*"', lambda m: f'{m.group(1)}"{folder}"', text)
    if changed != 1:
        raise SystemExit("ExportFolder not found")
    file.write_bytes(text.encode("utf-8"))
    print(f"Report copy: {COPY / 'DigitalCommerce.pbip'}")
    if sys.platform == "win32":
        os.startfile(COPY / "DigitalCommerce.pbip")
        print("In Power BI, choose Refresh now")


if __name__ == "__main__":
    main()
