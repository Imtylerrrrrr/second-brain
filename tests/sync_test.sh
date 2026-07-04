#!/usr/bin/env bash
# sync_test.sh — file-effect assertions for scripts/sync.sh against a scratch vault
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SCRATCH="$(mktemp -d)"
export SECOND_BRAIN_REGISTRY="$SCRATCH/registry"
VAULT="$SCRATCH/vault"
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok  - $1"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL- $1"; }
check() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi; }

# fixture: vault with 2 repos (alpha clean, beta dirty) + 1 non-repo dir
mkdir -p "$VAULT/alpha" "$VAULT/beta" "$VAULT/not-a-repo"
git -C "$VAULT/alpha" init -q -b main
git -C "$VAULT/alpha" -c user.email=t@t -c user.name=t commit -q --allow-empty -m "init alpha"
git -C "$VAULT/beta" init -q -b main
git -C "$VAULT/beta" -c user.email=t@t -c user.name=t commit -q --allow-empty -m "init beta"
echo dirty > "$VAULT/beta/x.txt"
echo "$VAULT" > "$SECOND_BRAIN_REGISTRY"

bash "$ROOT/scripts/sync.sh"

AUTO="$VAULT/Projects/_AUTO_status.md"
check "creates _AUTO_status.md"            test -f "$AUTO"
check "lists alpha"                        grep -q 'alpha' "$AUTO"
check "lists beta"                         grep -q 'beta' "$AUTO"
check "flags beta dirty"                   grep -q '1 changed' "$AUTO"
check "ignores non-repo dir"               bash -c "! grep -q 'not-a-repo' '$AUTO'"
check "creates alpha stub"                 test -f "$VAULT/Projects/alpha.md"
check "stub has repo frontmatter"          grep -q '^repo: alpha' "$VAULT/Projects/alpha.md"
check "stub has Thread section"            grep -q '## ▶ Thread' "$VAULT/Projects/alpha.md"
check "stub anchor is none"                grep -q '^last_handoff_commit: none' "$VAULT/Projects/alpha.md"
check "stdout stays clean (hook safety)"   bash -c "[ -z \"\$(bash '$ROOT/scripts/sync.sh')\" ]"

# idempotency: existing notes are never overwritten
echo "MARKER" >> "$VAULT/Projects/alpha.md"
bash "$ROOT/scripts/sync.sh"
check "re-run keeps existing note"         grep -q 'MARKER' "$VAULT/Projects/alpha.md"

# renamed note still tracked via frontmatter repo:
mv "$VAULT/Projects/alpha.md" "$VAULT/Projects/Alpha-Note.md"
bash "$ROOT/scripts/sync.sh"
check "no duplicate stub for renamed note" bash -c "! test -f '$VAULT/Projects/alpha.md'"

# a missing vault path in the registry must not abort the others
echo "$SCRATCH/ghost" >> "$SECOND_BRAIN_REGISTRY"
bash "$ROOT/scripts/sync.sh"
check "missing vault tolerated"            test -f "$AUTO"

echo; echo "PASS=$PASS FAIL=$FAIL"
rm -rf "$SCRATCH"
[ "$FAIL" = 0 ]
