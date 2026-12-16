#!/usr/bin/env bash
set -euo pipefail
if (( $# < 1 || $# > 2 )); then
  echo "Usage: $0 <manifest> [dir]" >&2
  exit 2
fi

exec python3 - "$@" <<'PY'
import hashlib
import json
import re
import sys
from datetime import date
from pathlib import Path


def unique_keys(pairs):
    obj = dict(pairs)
    if len(obj) != len(pairs):
        sys.exit("duplicate JSON field")
    return obj


def fields(obj, expected):
    if not isinstance(obj, dict) or obj.keys() != set(expected.split()):
        sys.exit(f"expected exactly these fields: {expected}")


def text(value):
    return isinstance(value, str) and value.strip()


def check_file(path, artifact):
    if path.is_symlink() or not path.is_file():
        sys.exit(f"{path}: expected a regular file")
    if path.stat().st_size != artifact["size_bytes"]:
        sys.exit(f"{path}: size mismatch")
    digest = hashlib.sha256()
    with path.open("rb") as source:
        while chunk := source.read(1024 * 1024):
            digest.update(chunk)
    if digest.hexdigest() != artifact["sha256"].lower():
        sys.exit(f"{path}: SHA-256 mismatch")


def check(manifest, directory=None):
    data = json.loads(Path(manifest).read_text(encoding="utf-8"), object_pairs_hook=unique_keys)
    fields(data, "study commit command data_sources start_date end_date holdout_used artifacts")
    for key in ("study", "commit", "command", "start_date", "end_date"):
        if not text(data[key]):
            sys.exit(f"{key} must be a nonempty string")
    if not re.fullmatch("[0-9a-fA-F]{40}", data["commit"]):
        sys.exit("expected a full commit SHA")
    sources = data["data_sources"]
    if not isinstance(sources, list) or not sources or not all(map(text, sources)):
        sys.exit("data_sources must list source names")
    for key in ("start_date", "end_date"):
        if date.fromisoformat(data[key]).isoformat() != data[key]:
            sys.exit(f"{key} must use YYYY-MM-DD")
    if data["start_date"] > data["end_date"]:
        sys.exit("start_date exceeds end_date")
    if not isinstance(data["holdout_used"], bool):
        sys.exit("holdout_used must be a boolean")
    if not isinstance(data["artifacts"], list) or not data["artifacts"]:
        sys.exit("artifacts must be a nonempty list")

    names = set()
    for item in data["artifacts"]:
        fields(item, "file size_bytes sha256 storage_ref")
        name = item["file"]
        if not text(name) or name in (".", "..") or re.search(r"[/\\\x00-\x1f]", name):
            sys.exit("file must be a basename")
        if name in names:
            sys.exit("duplicate artifact file")
        names.add(name)
        if type(item["size_bytes"]) is not int or item["size_bytes"] < 0:
            sys.exit("size_bytes must be a nonnegative integer")
        if not text(item["sha256"]) or not re.fullmatch("[0-9a-fA-F]{64}", item["sha256"]):
            sys.exit("invalid sha256")
        ref = item["storage_ref"]
        if not text(ref) or not re.fullmatch("[A-Za-z0-9._/:-]+", ref) or "//" in ref:
            sys.exit("storage_ref must be an opaque identifier")

    if directory is not None:
        for item in data["artifacts"]:
            check_file(Path(directory) / item["file"], item)


try:
    check(*sys.argv[1:])
except (ValueError, OSError) as error:
    sys.exit(str(error))
PY
