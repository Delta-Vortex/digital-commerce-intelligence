"""Builds, exports, validates and tests. Stops at the first step that fails."""
import subprocess
import sys

from warehouse import ROOT

STEPS = [("Pipeline", ["scripts/pipeline.py"]), ("Significance tests", ["scripts/significance.py"]), ("Independent validation", ["scripts/validate.py"]), ("Tests", ["-m", "pytest", "-q"])]

for name, arguments in STEPS:
    print(f"\n=== {name}", flush=True)
    if subprocess.run([sys.executable, *arguments], cwd=ROOT).returncode:
        raise SystemExit(f"STOPPED: {name} did not pass")
print("\nALL STEPS FINISHED")
