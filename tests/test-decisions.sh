#!/usr/bin/env bash
set -euo pipefail

scripts/check-public-text.sh < fleet/DECISIONS.md
python3 -I - <<'PY'
import re
from datetime import date
from pathlib import Path

ledger = Path("fleet/DECISIONS.md")
columns = ["ID", "Decision", "Scope", "Origin", "Valid until", "Superseded by"]

def check(rows):
    ids = set()
    for number, line in rows:
        parts = line.strip().split("|")
        if parts[0] or parts[-1] or len(parts) != len(columns) + 2:
            raise ValueError(f"line {number}: expected six cells between pipes")
        cells = [part.strip() for part in parts[1:-1]]
        for name, value in zip(columns, cells):
            if not value:
                raise ValueError(f"line {number}: empty {name}")
        if cells[0] in ids:
            raise ValueError(f"line {number}: duplicate ID")
        ids.add(cells[0])
        origin = cells[3].split()[0]
        if not re.fullmatch(r"\d{4}-\d{2}-\d{2}", origin):
            raise ValueError(f"line {number}: start Origin with YYYY-MM-DD")
        date.fromisoformat(origin)
    if not ids:
        raise ValueError("no decisions")

lines = enumerate(ledger.read_text().splitlines(), 1)
header = next((line for _, line in lines if "|" in line), "")
if [part.strip() for part in header.split("|")] != ["", *columns, ""]:
    raise SystemExit(f"{ledger}: expected decision table header")
if not re.fullmatch(r"\|(?: *:?-+:? *\|){6}", next(lines, (0, ""))[1].strip()):
    raise SystemExit(f"{ledger}: missing table separator")
try:
    check(lines)
except ValueError as error:
    raise SystemExit(f"{ledger}: {error}")

row = "| D1 | Manual | binah dispatch | 2026-12-03 chat with Cat | until revoked | none |"
check([(1, row)])
for invalid in ([row.replace("binah dispatch", "")], [row.replace("2026-12-03 ", "")], [row, row]):
    try:
        check(enumerate(invalid, 1))
    except ValueError:
        continue
    raise SystemExit("accepted an invalid decision fixture")
PY
