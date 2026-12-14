#!/usr/bin/env bash
set -euo pipefail

exec python3 -I - 3<&0 <<'PY'
import re
import sys

sizing = re.compile(r"\b(?:cap|max(?:imum)?|threshold|stop|size)\b", re.I)
number = r"(?:\d+(?:,\d{3})*(?:\.\d+)?|\.\d+)[km]?"
currency = r"(?:USD[CT]?|dollars?|BTC|ETH|SOL|DAI|BNB|XRP|DOGE|sats?|wei)"
amount = re.compile(
    rf"(?:\$|\b{currency}|[₿Ξ])\s*{number}|(?<![\w#]){number}\s*(?:{currency}\b|\$|[₿Ξ])",
    re.I,
)
base58 = r"[1-9A-HJ-NP-Za-km-z]"
patterns = {
    "EVM address": r"\b0[xX][a-fA-F0-9]{40}\b",
    "BTC address": rf"\b(?:[13]{base58}{{25,34}}|(?i:bc1[ac-hj-np-z02-9]{{11,71}}))\b",
    "Solana address": rf"\b{base58}{{32,44}}\b",
    "private key": (
        r"-----BEGIN [A-Z0-9 ]*PRIVATE KEY-----"
        r"|\b(?:0[xX])?[a-fA-F0-9]{64}\b"
        rf"|\b(?:5{base58}{{50}}|[KL]{base58}{{51}}|{base58}{{87,88}})\b"
    ),
    "seed phrase": (
        r"(?i)\b(?:seed(?:[ _-]?phrase)?|recovery phrase|mnemonic(?: phrase)?)"
        r"(?:\s*[:=])?\s*[`\x22\x27]?(?:[a-z]+\s+){11}[a-z]+\b"
    ),
    "API key": (
        r"\b(?:AKIA[0-9A-Z]{16}|gh[po]_[A-Za-z0-9]{36}|github_pat_[A-Za-z0-9_]{22,}"
        r"|sk_live_[0-9A-Za-z]{24,}|sk-[A-Za-z0-9_-]{20,})\b"
        r"|\bxox[baprs]-[0-9A-Za-z-]{10,}"
        r"|(?i:\bapi[ _-]?key\s*[:=]\s*[`\x22\x27]?[\w-]{12,})"
    ),
}

with open(3, encoding="utf-8") as source:
    text = source.read()

findings = set()
if any(sizing.search(line) and amount.search(line) for line in text.splitlines()):
    findings.add("sizing amount")

for category, pattern in patterns.items():
    for match in re.finditer(pattern, text):
        if match[0].isdigit() and match.start() and text[match.start() - 1] == "#":
            continue
        if not re.fullmatch(r"[a-fA-F0-9]{7,40}", match[0]):
            findings.add(category)
            break

for category in sorted(findings):
    print(f"Remove the {category} from the title or body.", file=sys.stderr)
sys.exit(bool(findings))
PY
