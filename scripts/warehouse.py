"""Connection to BigQuery. Uses the Google sign-in stored for this Windows user, never a key file in the project."""
import os
from pathlib import Path

from google.cloud import bigquery

ROOT = Path(__file__).resolve().parent.parent
PROJECT_FILE = ROOT / "local" / "project.txt"  # Ignored by Git
LOCATION = "US"  # The public dataset is stored in the US multi-region


def project_id():
    project = os.environ.get("GOOGLE_CLOUD_PROJECT")
    if not project and PROJECT_FILE.exists():
        project = PROJECT_FILE.read_text(encoding="utf-8-sig").strip()
    if not project:
        raise SystemExit("No Google Cloud project. Run scripts/setup_windows.ps1, or set GOOGLE_CLOUD_PROJECT.")
    return project


def connect():
    return bigquery.Client(project=project_id(), location=LOCATION)
