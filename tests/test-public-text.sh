#!/usr/bin/env bash
set -euo pipefail

check=$(git rev-parse --show-toplevel)/scripts/check-public-text.sh

reject() {
  local output
  if output=$("$check" <<<"$2" 2>&1); then
    printf 'missed synthetic %s\n' "$1" >&2
    exit 1
  fi
  if [[ $output != *"Remove the $1"* || $output == *"$2"* ]]; then
    printf 'unsafe or missing diagnostic for %s\n' "$1" >&2
    exit 1
  fi
}

"$check" <<'TEXT'
Closes #123. See PR #456 and commits abc1234 and 123456789abcdef123456789abcdef123456789a.
Use placeholders 0x… 0x... <address> for examples.
The size changed.
The example costs $10 or 1 SOL.
Document seed phrases and private keys.
TEXT

reject 'sizing amount' 'cap $1,000'
reject 'sizing amount' '0.05 ETH is the MAX'
reject 'sizing amount' 'threshold of 10 USDC'
reject 'sizing amount' '$12 stop'
reject 'sizing amount' 'size: .5 SOL'
reject 'EVM address' "0x$(printf 'a%.0s' {1..40})"
reject 'Solana address' "$(printf 'Z%.0s' {1..44})"
reject 'BTC address' "1$(printf 'Z%.0s' {1..33})"
reject 'BTC address' "bc1q$(printf 'q%.0s' {1..38})"
reject 'private key' '-----BEGIN ''RSA PRIVATE KEY-----'
reject 'private key' "$(printf 'b%.0s' {1..64})"
reject 'seed phrase' "seed phrase: $(printf 'fake %.0s' {1..12})"
reject 'API key' "ghp_$(printf 'a%.0s' {1..36})"
reject 'API key' "sk-$(printf 'z%.0s' {1..32})"
