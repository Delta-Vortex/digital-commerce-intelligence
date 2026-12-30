"""The repository holds no credentials, user identifiers or event-level data."""
import re
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent.parent
LOCAL = {".git", ".venv", "data", "local", "_transfer", "__pycache__", ".pytest_cache", ".pbi"}


def published_files():
    listed = subprocess.run(["git", "ls-files", "--cached", "--others", "--exclude-standard"], cwd=ROOT, capture_output=True, text=True)
    if listed.returncode == 0 and listed.stdout.strip():
        files = [ROOT / line for line in listed.stdout.splitlines()]
    else:
        files = [p for p in ROOT.rglob("*") if not LOCAL & set(p.relative_to(ROOT).parts)]
    return [p for p in files if p.is_file()]


TEXT = [p for p in published_files() if p.suffix.lower() not in {".png", ".zip"}]


@pytest.mark.parametrize("name, pattern", [
    ("Google user identifier", r"\b\d{6,10}\.\d{9,10}\b"),
    ("private key", r"-----BEGIN [A-Z ]*PRIVATE KEY"),
    ("Google API key", r"AIza[0-9A-Za-z_\-]{35}"),
    ("sign-in token", r"ya29\.[0-9A-Za-z_\-]+|\"refresh_token\"\s*:"),
    ("e-mail address", r"[\w.+-]+@(gmail|outlook|hotmail)\.\w+"),
    ("Windows user folder", r"[A-Z]:\\+Users\\+\w+"),
])
def test_nothing_private_is_published(name, pattern):
    assert not [str(p.relative_to(ROOT)) for p in TEXT if re.search(pattern, p.read_text(encoding="utf-8", errors="ignore"))], name


def test_no_large_or_local_files():
    files = published_files()
    assert not [p for p in files if {"data", "local"} & set(p.relative_to(ROOT).parts)]
    assert not [p for p in files if p.stat().st_size > 3_000_000]
