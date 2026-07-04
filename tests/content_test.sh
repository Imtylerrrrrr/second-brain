#!/usr/bin/env bash
# content_test.sh — banner + schema consistency across shipped content files
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok  - $1"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL- $1"; }
check() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi; }

BANNER='Facts must cite real evidence'
for f in references/discipline.md templates/Projects/_PROTOCOL.md templates/CLAUDE-block.md README.md README.ko.md; do
  check "banner in $f"        grep -q "$BANNER" "$ROOT/$f"
  check "KR banner in $f"     grep -q '사실은 실제 근거' "$ROOT/$f"
done

check "template has Thread"           grep -q '## ▶ Thread' "$ROOT/templates/Projects/_TEMPLATE.md"
check "template has Milestones"       grep -q '## 🏁 Milestones' "$ROOT/templates/Projects/_TEMPLATE.md"
check "template has anchor key"       grep -q '^last_handoff_commit:' "$ROOT/templates/Projects/_TEMPLATE.md"
check "dashboard has index columns"   grep -q '| Project | Status | Last session | Next | Updated |' "$ROOT/templates/Projects/Dashboard.md"
check "discipline has handoff part"   grep -q '## Part 1 — Handoff rules' "$ROOT/references/discipline.md"
check "discipline has analysis part"  grep -q '## Part 2 — Deep analysis' "$ROOT/references/discipline.md"
check "discipline bans percentages"   grep -qi 'no synthesized percentages' "$ROOT/references/discipline.md"
check "CLAUDE block has markers"      grep -q '<!-- second-brain:start -->' "$ROOT/templates/CLAUDE-block.md"

echo; echo "PASS=$PASS FAIL=$FAIL"
[ "$FAIL" = 0 ]
