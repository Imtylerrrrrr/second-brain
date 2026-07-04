# second-brain Plugin Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the `second-brain` Claude Code plugin — 4 skills (setup / start-session / end-session / analyze), a mechanical git-sync script with a Stop hook, and a discipline SSOT — per the approved spec at `docs/specs/2026-07-05-second-brain-design.md`.

**Architecture:** One plugin, two modules over a shared markdown store. Module B (start-session/end-session) is the daily git-anchored thread cycle; Module A (setup/analyze) scaffolds the vault and runs occasional evidence passes. `scripts/sync.sh` (pure bash, no LLM) regenerates `_AUTO_status.md` per registered vault; skills are SKILL.md prompt files that read one shared discipline file at runtime.

**Tech Stack:** Claude Code plugin (`.claude-plugin/plugin.json`, `hooks/hooks.json`, `skills/*/SKILL.md`), bash + git only (no jq/python), plain markdown store.

## Decisions locking spec §13 (open questions)

- **Vault registry:** plain text file `~/.claude/second-brain/vaults` — one absolute vault path per line, `#` comments allowed. Env override `SECOND_BRAIN_REGISTRY` (used by tests). No JSON → no jq dependency.
- **Dashboard columns:** `| Project | Status | Last session | Next | Updated |` (git facts live in `_AUTO_status.md`, not duplicated).
- **Marketplace:** self-hosted — this repo carries `.claude-plugin/marketplace.json`, so `/plugin marketplace add <owner>/second-brain` works; community-marketplace submission is post-v1.
- **Links:** standard markdown links in all templates; Obsidian wikilinks documented as an option in README only.

## Global Constraints

- Scripts use **bash + git only** — no jq, python, or network (except optional `--prs` via `gh`).
- `plugin.json` **omits `version`** → every commit is a new version (auto-update).
- The **banner text below must appear verbatim** (both languages) in `references/discipline.md`, `templates/Projects/_PROTOCOL.md`, `templates/CLAUDE-block.md`, and `README.md`:
  > ⚠️ Facts must cite real evidence — a commit, a file, a passing test. Intentions must be labeled as intentions. No evidence → write "needs check." Never invent work to look complete.
  > ⚠️ 사실은 실제 근거(커밋·파일·통과 테스트)를 인용해야 한다. 의도는 의도라고 표기한다. 근거 없으면 "확인 필요". 지어내지 말 것.
- **No synthesized percentages** anywhere. Only `/analyze` checks milestone boxes; `end-session` writes Thread + TODO candidates only.
- English primary, Korean secondary. Standard markdown links.
- Setup/merge operations are **idempotent** and never overwrite existing user files.
- All commits from repo root `/Users/tylerrr/Documents/GitHub/second-brain`, message footer: `Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>`.

## File Structure

```
second-brain/
  .claude-plugin/plugin.json        # Task 3 — plugin manifest (no version field)
  .claude-plugin/marketplace.json   # Task 3 — self-hosted marketplace
  hooks/hooks.json                  # Task 3 — Stop hook → sync.sh
  scripts/sync.sh                   # Task 1 — L1 mechanical sync (registry-driven)
  tests/sync_test.sh                # Task 1 — bash assertions, scratch vault
  tests/content_test.sh             # Task 2 — banner/consistency assertions
  references/discipline.md          # Task 2 — SSOT: handoff rules + deep-analysis
  templates/Projects/Dashboard.md   # Task 2
  templates/Projects/_PROTOCOL.md   # Task 2
  templates/Projects/_TEMPLATE.md   # Task 2
  templates/CLAUDE-block.md         # Task 2
  skills/setup/SKILL.md             # Task 4
  skills/end-session/SKILL.md       # Task 5
  skills/start-session/SKILL.md     # Task 6
  skills/analyze/SKILL.md           # Task 7
  README.md                         # Task 8 — English (primary)
  README.ko.md                      # Task 8 — Korean translation
  LICENSE                           # Task 8 — MIT
```

---

### Task 1: `scripts/sync.sh` — L1 mechanical sync (TDD)

**Files:**
- Create: `tests/sync_test.sh`
- Create: `scripts/sync.sh`

**Interfaces:**
- Consumes: registry file at `$SECOND_BRAIN_REGISTRY` (default `~/.claude/second-brain/vaults`), one absolute vault path per line.
- Produces: per vault — `Projects/_AUTO_status.md` (machine-owned, overwritten) and `Projects/<repo>.md` stubs for untracked repos. Log at `<registry-dir>/sync.log`, **nothing on stdout** (hook safety). Later tasks call it as `bash ${CLAUDE_PLUGIN_ROOT}/scripts/sync.sh`.

- [ ] **Step 1: Write the failing test**

Create `tests/sync_test.sh`:

```bash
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `bash tests/sync_test.sh`
Expected: FAILs (script missing) and exit code 1 — `echo $?` → `1`.

- [ ] **Step 3: Write the implementation**

Create `scripts/sync.sh`:

```bash
#!/usr/bin/env bash
# sync.sh — second-brain L1 mechanical sync (git facts only, no LLM)
#
# For every vault listed in the registry:
#   1) scan git repos directly under the vault root
#   2) collect branch / last commit / dirty count / ahead-behind
#   3) create a stub note in Projects/ for any repo without one
#   4) rewrite Projects/_AUTO_status.md (machine-owned, overwritten)
#
# Trigger: plugin Stop hook (best-effort) + explicitly from skills.
# Usage:   sync.sh [--prs]     --prs: also count open PRs via gh (network)
# Registry: $SECOND_BRAIN_REGISTRY or ~/.claude/second-brain/vaults
#           (plain text, one absolute vault path per line, # = comment)

set -uo pipefail

REGISTRY="${SECOND_BRAIN_REGISTRY:-$HOME/.claude/second-brain/vaults}"
STATE_DIR="$(dirname "$REGISTRY")"
mkdir -p "$STATE_DIR"

# Hook safety: never pollute stdout (stray output corrupts hook handling).
exec >>"$STATE_DIR/sync.log" 2>&1

WANT_PRS=0
[ "${1:-}" = "--prs" ] && WANT_PRS=1
NOW="$(date '+%Y-%m-%d %H:%M:%S')"
TODAY="$(date '+%Y-%m-%d')"

[ -f "$REGISTRY" ] || { echo "[sync] $NOW no registry at $REGISTRY"; exit 0; }

sync_vault() {
  local VAULT="$1"
  [ -d "$VAULT" ] || { echo "[sync] vault missing: $VAULT"; return 0; }
  local PROJ="$VAULT/Projects"
  local OUT="$PROJ/_AUTO_status.md"
  mkdir -p "$PROJ"

  # map |repo=>note.md| from each note's frontmatter `repo:` value
  local tracked="" f base r
  for f in "$PROJ"/*.md; do
    [ -e "$f" ] || continue
    base="$(basename "$f")"
    case "$base" in _*|Dashboard.md) continue;; esac
    r="$(grep -m1 '^repo:' "$f" 2>/dev/null | sed 's/^repo:[[:space:]]*//')"
    [ -n "$r" ] && tracked="$tracked|$r=>$base|"
  done

  local new_repos="" rows=""
  local dir repo branch last dirty ab behind ahead syncst prs dirtytxt note stub
  for dir in "$VAULT"/*/; do
    repo="$(basename "$dir")"
    [ -d "$dir/.git" ] || continue
    case "$repo" in Projects) continue;; esac

    branch="$(git -C "$dir" rev-parse --abbrev-ref HEAD 2>/dev/null || echo '?')"
    last="$(git -C "$dir" log -1 --format='%h · %cs · %s' 2>/dev/null || echo '-')"
    dirty="$(git -C "$dir" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
    ab="$(git -C "$dir" rev-list --left-right --count '@{u}...HEAD' 2>/dev/null || echo '')"
    if [ -n "$ab" ]; then
      behind="$(echo "$ab" | awk '{print $1}')"; ahead="$(echo "$ab" | awk '{print $2}')"
      syncst="↓${behind} ↑${ahead}"
    else
      syncst="no upstream"
    fi
    prs=""
    if [ "$WANT_PRS" = "1" ] && command -v gh >/dev/null 2>&1; then
      prs="$(cd "$dir" && gh pr list --state open --json number -q 'length' 2>/dev/null || echo '?')"
      prs=" · PR ${prs}"
    fi
    dirtytxt="clean"; [ "$dirty" != "0" ] && dirtytxt="**${dirty} changed**"

    case "$tracked" in
      *"|$repo=>"*)
        note="${tracked#*|$repo=>}"; note="${note%%|*}"
        ;;
      *)
        stub="$PROJ/$repo.md"
        if [ ! -e "$stub" ]; then
          {
            echo "---"
            echo "type: project"
            echo "repo: $repo"
            echo "repo_path: $VAULT/$repo"
            echo "status: active"
            echo "branch: $branch"
            echo "deadline: none"
            echo "last_updated: $TODAY"
            echo "last_handoff_commit: none"
            echo "tags: [project, auto-stub]"
            echo "---"
            echo ""
            echo "# $repo"
            echo ""
            echo "> ⚠️ Auto-generated stub — onboard with /second-brain:analyze $repo"
            echo ""
            echo "## 📌 One-liner"
            echo "needs check"
            echo ""
            echo "## ▶ Thread"
            echo "- **Last:** never handed off yet"
            echo "- **Next:** needs check"
            echo ""
            echo "## 🏁 Milestones"
            echo "<!-- evidence-gated: only /second-brain:analyze checks boxes; every mark cites a commit, file, or passing test -->"
            echo "- [ ] needs check"
            echo ""
            echo "## ✅ TODO"
            echo "- [ ] Onboard this note: /second-brain:analyze $repo"
            echo ""
            echo "## 🕑 Session log"
            echo "- $TODAY: stub created by sync.sh"
          } > "$stub"
          new_repos="$new_repos $repo"
        fi
        note="$repo.md"
        ;;
    esac
    rows="$rows| [$repo](./$note) | \`$branch\` | $dirtytxt | $syncst$prs | $last |
"
  done

  {
    echo "---"
    echo "type: auto-generated"
    echo "generated_at: \"$NOW\""
    echo "generator: second-brain sync.sh"
    echo "---"
    echo ""
    echo "# 🔄 Git status (machine-owned)"
    echo ""
    echo "> ⚠️ Auto-generated by second-brain sync.sh — do not edit (overwritten every sync)."
    echo "> Human/agent content lives in each \`Projects/<repo>.md\` → [Dashboard](./Dashboard.md)"
    echo ""
    echo "**Last sync:** $NOW"
    echo ""
    echo "| Repo | Branch | Worktree | Sync | Last commit |"
    echo "|---|---|---|---|---|"
    printf '%s' "$rows"
    echo ""
    if [ -n "$new_repos" ]; then
      echo "## 🆕 New repos (stubs created)"
      local nr
      for nr in $new_repos; do echo "- [$nr](./$nr.md) — onboard: /second-brain:analyze $nr"; done
      echo ""
    fi
  } > "$OUT"
  echo "[sync] $NOW $VAULT ok${new_repos:+ · new stubs:$new_repos}"
}

while IFS= read -r vault || [ -n "$vault" ]; do
  vault="${vault%%#*}"
  vault="$(echo "$vault" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  [ -n "$vault" ] || continue
  sync_vault "$vault"
done < "$REGISTRY"
exit 0
```

Then: `chmod +x scripts/sync.sh tests/sync_test.sh`

- [ ] **Step 4: Run test to verify it passes**

Run: `bash tests/sync_test.sh`
Expected: all `ok` lines, `PASS=14 FAIL=0`, exit 0.

- [ ] **Step 5: Commit**

```bash
git add scripts/sync.sh tests/sync_test.sh
git commit -m "feat: L1 mechanical sync script with scratch-vault tests

Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>"
```

---

### Task 2: Templates + discipline SSOT (content files, consistency-tested)

**Files:**
- Create: `references/discipline.md`
- Create: `templates/Projects/Dashboard.md`
- Create: `templates/Projects/_PROTOCOL.md`
- Create: `templates/Projects/_TEMPLATE.md`
- Create: `templates/CLAUDE-block.md`
- Create: `tests/content_test.sh`

**Interfaces:**
- Consumes: nothing.
- Produces: files that Task 4's setup skill copies verbatim, and `references/discipline.md` which Tasks 5/7 inject via `` !`cat "${CLAUDE_PLUGIN_ROOT}/references/discipline.md"` ``. Section names other tasks rely on: `## ▶ Thread`, `## 🏁 Milestones`, `## ✅ TODO`, `## 🕑 Session log`; frontmatter key `last_handoff_commit`; Dashboard columns `| Project | Status | Last session | Next | Updated |`.

- [ ] **Step 1: Write the failing consistency test**

Create `tests/content_test.sh`:

```bash
#!/usr/bin/env bash
# content_test.sh — banner + schema consistency across shipped content files
set -u
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PASS=0; FAIL=0
ok()  { PASS=$((PASS+1)); echo "  ok  - $1"; }
bad() { FAIL=$((FAIL+1)); echo "  FAIL- $1"; }
check() { local d="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$d"; else bad "$d"; fi; }

BANNER='Facts must cite real evidence'
for f in references/discipline.md templates/Projects/_PROTOCOL.md templates/CLAUDE-block.md; do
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
```

- [ ] **Step 2: Run test to verify it fails**

Run: `bash tests/content_test.sh`
Expected: FAILs (files missing), exit 1.

- [ ] **Step 3: Create `references/discipline.md`**

```markdown
# second-brain discipline (SSOT)

> ⚠️ Facts must cite real evidence — a commit, a file, a passing test. Intentions must be labeled as intentions. No evidence → write "needs check." Never invent work to look complete.
> ⚠️ 사실은 실제 근거(커밋·파일·통과 테스트)를 인용해야 한다. 의도는 의도라고 표기한다. 근거 없으면 "확인 필요". 지어내지 말 것.

## Part 1 — Handoff rules (end-session)

1. Identify the repo(s) actually touched this session. Unsure → ASK the user. Never guess.
2. `Last:` records what happened as citable facts only:
   - commits: hash + subject (from `git log`)
   - files changed (from this session's edits / `git diff --stat`)
   - tests actually run, with their result
   - decisions the user explicitly made in conversation (attribute them: "user decided …")
   - NO transcript summaries. NO uncited claims. NO "probably".
3. `Next:` is the developer's stated next step. Not stated → ASK. It is an intent — a plan, not a fact.
4. Frontmatter: `last_handoff_commit` = current HEAD hash of that repo, plus `branch`, `last_updated`.
5. Session log: prepend one line — `- YYYY-MM-DD: <one sentence, what actually happened>`.
6. Milestones: NEVER check a box here. If the diff suggests one may be complete, append a TODO instead:
   `- [ ] confirm milestone "<name>" → /second-brain:analyze <repo>`
7. Dashboard: update this repo's row only (Last session · Next · Updated).

## Part 2 — Deep analysis (analyze)

Read, in order: README/docs → manifest (package.json, pyproject, etc.) → source tree → tests (run them if cheap and safe) → `git log` → open PRs/issues (`gh`, if available).

Milestone marks require inline citations:
- `[x]` — concrete artifact: file(s) and passing tests and/or commit hash
- `[~]` — partial: cite what exists AND what is missing (stub without tests, endpoint erroring, …)
- `[ ]` + `needs check` — no evidence found. Docs/README claims alone are NOT evidence.

Rules:
- No synthesized percentages, ever — binary cited facts only.
- Claims vs evidence: when docs claim what the code contradicts, record the contradiction and side with the code.
- Do not touch the `## ▶ Thread` section (owned by end-session).
- `status` frontmatter: `active | blocked | dormant | waiting | needs-check` — from evidence, or ask.
```

- [ ] **Step 4: Create `templates/Projects/Dashboard.md`**

```markdown
---
type: project-hub
last_updated: needs check
maintainer: second-brain
---

# 🧠 Project Hub (second-brain)

> One row per repo — the cross-project index. Deep detail lives in each `Projects/<repo>.md`.
> Live git facts: [_AUTO_status.md](./_AUTO_status.md) (machine-owned) · Rules: [_PROTOCOL.md](./_PROTOCOL.md)

## 📊 Board

| Project | Status | Last session | Next | Updated |
| --- | --- | --- | --- | --- |

**Legend** — 🔴 blocked · 🟢 active · 🟡 waiting/review · ⚪ dormant
```

- [ ] **Step 5: Create `templates/Projects/_PROTOCOL.md`**

```markdown
---
type: protocol
---

# 📐 second-brain protocol

This folder is the vault's memory — maintained by Claude via the second-brain plugin, readable and editable by humans.

> ⚠️ Facts must cite real evidence — a commit, a file, a passing test. Intentions must be labeled as intentions. No evidence → write "needs check." Never invent work to look complete.
> ⚠️ 사실은 실제 근거(커밋·파일·통과 테스트)를 인용해야 한다. 의도는 의도라고 표기한다. 근거 없으면 "확인 필요". 지어내지 말 것.

## The cycle
- `/second-brain:start-session` — resume: vault brief + per-repo thread + mechanical drift check (read-only)
- `/second-brain:end-session` — checkpoint: git-anchored Last/Next, session log, dashboard row, sync
- `/second-brain:analyze <repo>` — evidence pass: onboard a stub or verify a drifted note; the only place milestone boxes get checked
- `_AUTO_status.md` — machine-owned git facts, regenerated on every sync. Never edit it.

## Note anatomy (`Projects/<repo>.md`)
- frontmatter: `status · branch · deadline · last_updated · last_handoff_commit`
- `## ▶ Thread` — `Last:` (cited) / `Next:` (intent) — written by end-session
- `## 🏁 Milestones` — evidence-gated checklist — written by analyze only
- `## ✅ TODO` · `## 🕑 Session log` (newest first)

## Rules
- Milestone marks `[x]`/`[~]` require an inline citation (file · test · commit); otherwise `[ ]` + `needs check`.
- Past deadline with unknown outcome → `deadline passed · outcome needs check` (never assume pass/fail).
- New repos get auto-stubs on sync → onboard with `/second-brain:analyze <repo>`.
```

- [ ] **Step 6: Create `templates/Projects/_TEMPLATE.md`**

```markdown
---
type: project
repo: <folder-name>
repo_path: <vault>/<folder-name>
status: active
branch: main
deadline: none
last_updated: needs check
last_handoff_commit: none
tags: [project]
---

# <Project name>

## 📌 One-liner
<what this builds>

## ▶ Thread
- **Last:** never handed off yet
- **Next:** needs check

## 🏁 Milestones
<!-- evidence-gated: only /second-brain:analyze checks boxes; every mark cites a commit, file, or passing test -->
- [ ] needs check

## ✅ TODO
- [ ]

## 🕑 Session log
- <date>: note created
```

- [ ] **Step 7: Create `templates/CLAUDE-block.md`**

```markdown
<!-- second-brain:start -->
## 🧠 second-brain (project memory)

This folder is a second-brain vault. Rules: `Projects/_PROTOCOL.md`.

- Resume work: `/second-brain:start-session` — reads the Dashboard and your last thread
- Checkpoint before ending or `/clear`: `/second-brain:end-session`
- Onboard or verify a repo note: `/second-brain:analyze <repo>`

> ⚠️ Facts must cite real evidence — a commit, a file, a passing test. Intentions must be labeled as intentions. No evidence → write "needs check." Never invent work to look complete.
> ⚠️ 사실은 실제 근거(커밋·파일·통과 테스트)를 인용해야 한다. 의도는 의도라고 표기한다. 근거 없으면 "확인 필요". 지어내지 말 것.
<!-- second-brain:end -->
```

- [ ] **Step 8: Run test to verify it passes**

Run: `bash tests/content_test.sh`
Expected: all `ok`, `PASS=14 FAIL=0`, exit 0. Also re-run `bash tests/sync_test.sh` — still green (no regression).

- [ ] **Step 9: Commit**

```bash
git add references/ templates/ tests/content_test.sh
git commit -m "feat: discipline SSOT + vault templates with consistency tests

Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>"
```

---

### Task 3: Plugin manifest, marketplace, Stop hook

**Files:**
- Create: `.claude-plugin/plugin.json`
- Create: `.claude-plugin/marketplace.json`
- Create: `hooks/hooks.json`

**Interfaces:**
- Consumes: `scripts/sync.sh` (Task 1).
- Produces: installable plugin — commands will be namespaced `/second-brain:<skill>`; `${CLAUDE_PLUGIN_ROOT}` resolves to the installed plugin root for skills and hooks.

- [ ] **Step 1: Create `.claude-plugin/plugin.json`** (no `version` field — every commit auto-updates)

```json
{
  "name": "second-brain",
  "description": "Honest session handoff + project memory for Claude Code — context anchored to git facts, progress only with evidence, never guessed.",
  "author": { "name": "tylerrr" }
}
```

- [ ] **Step 2: Create `.claude-plugin/marketplace.json`** (self-hosted)

```json
{
  "name": "second-brain",
  "owner": { "name": "tylerrr" },
  "plugins": [
    {
      "name": "second-brain",
      "source": "./",
      "description": "Honest session handoff + project memory for Claude Code — context anchored to git facts, progress only with evidence, never guessed."
    }
  ]
}
```

- [ ] **Step 3: Create `hooks/hooks.json`** (best-effort L1 safety net)

```json
{
  "hooks": {
    "Stop": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "bash \"${CLAUDE_PLUGIN_ROOT}/scripts/sync.sh\"",
            "timeout": 60
          }
        ]
      }
    ]
  }
}
```

- [ ] **Step 4: Validate**

Run: `claude plugin validate .` (non-strict) — Expected: passes, exit 0. Also run `claude plugin validate . --strict` — Expected: exactly ONE warning (missing `version`), which is intentional per the Global Constraint (omit `version` → per-commit auto-updates); any other warning is a defect.

- [ ] **Step 5: Headless install checkpoint (fully automated)**

```bash
claude plugin marketplace add /Users/tylerrr/Documents/GitHub/second-brain && \
claude plugin install second-brain@second-brain && echo INSTALL-OK
```
Expected: `INSTALL-OK`. Registers the local marketplace + plugin. Later QA uses `claude -p --plugin-dir /Users/tylerrr/Documents/GitHub/second-brain` for the edit-test loop (loads the working tree directly, no reinstall needed).

- [ ] **Step 6: Commit**

```bash
git add .claude-plugin/ hooks/
git commit -m "feat: plugin manifest, self-hosted marketplace, Stop-hook sync

Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>"
```

---

### Task 4: `skills/setup/SKILL.md` (Module A)

**Files:**
- Create: `skills/setup/SKILL.md`

**Interfaces:**
- Consumes: `templates/*` (Task 2), `scripts/sync.sh` (Task 1), registry path `~/.claude/second-brain/vaults` (Task 1 format).
- Produces: command `/second-brain:setup`; a scaffolded vault (`Projects/` + registry entry + merged `CLAUDE.md`) that Tasks 5–7 QA against.

- [ ] **Step 1: Create `skills/setup/SKILL.md`**

```markdown
---
name: setup
description: One-time setup of a second-brain vault — scaffolds Projects/, registers the vault for auto-sync, merges usage rules into CLAUDE.md. Use when the user wants to set up second-brain in a folder containing their git repos.
---

# second-brain: setup

One-time onboarding of a vault (a folder containing the user's git repos). All operations are idempotent; never overwrite an existing user file.

## Steps

1. **Locate the vault root.** Default candidate: the current working directory. Count git repos directly under it (`ls -d */.git 2>/dev/null | wc -l`). Present the candidate path + repo count and ask the user to confirm or supply a different absolute path. 0 repos → warn ("no git repos found here — sync will produce an empty board") but proceed if confirmed.

2. **Scaffold `Projects/`** — copy each template only if the destination does not exist:
   - `${CLAUDE_PLUGIN_ROOT}/templates/Projects/Dashboard.md` → `<vault>/Projects/Dashboard.md`
   - `${CLAUDE_PLUGIN_ROOT}/templates/Projects/_PROTOCOL.md` → `<vault>/Projects/_PROTOCOL.md`
   - `${CLAUDE_PLUGIN_ROOT}/templates/Projects/_TEMPLATE.md` → `<vault>/Projects/_TEMPLATE.md`

3. **Register the vault** (idempotent):
   ```bash
   mkdir -p ~/.claude/second-brain && touch ~/.claude/second-brain/vaults
   grep -qxF "<abs-vault-path>" ~/.claude/second-brain/vaults || echo "<abs-vault-path>" >> ~/.claude/second-brain/vaults
   ```

4. **First sync:** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/sync.sh"` — then read `<vault>/Projects/_AUTO_status.md` and report which repos were found and which stubs were created.

5. **Merge the CLAUDE.md block.** Read `${CLAUDE_PLUGIN_ROOT}/templates/CLAUDE-block.md`. In `<vault>/CLAUDE.md`:
   - file absent → create it containing exactly the block;
   - file present without `<!-- second-brain:start -->` → append the block at the end;
   - markers present → replace everything between `<!-- second-brain:start -->` and `<!-- second-brain:end -->` with the current block (idempotent re-run).

6. **Summarize:** vault path, repos found, stubs created, note that the plugin's Stop hook now refreshes git facts automatically (best-effort), and next steps — `/second-brain:start-session` to begin; `/second-brain:analyze <repo>` to onboard notes properly.

## Rules
- Idempotent everywhere; never clobber user content.
- No bash available (Windows without WSL/git-bash) → explain the requirement and stop before step 3.
```

- [ ] **Step 2: QA against a scratch vault**

```bash
mkdir -p /tmp/sb-qa/vault/{repo-a,repo-b}
git -C /tmp/sb-qa/vault/repo-a init -q -b main && git -C /tmp/sb-qa/vault/repo-a -c user.email=t@t -c user.name=t commit -q --allow-empty -m "init a"
git -C /tmp/sb-qa/vault/repo-b init -q -b main && git -C /tmp/sb-qa/vault/repo-b -c user.email=t@t -c user.name=t commit -q --allow-empty -m "init b"
```

Run headless:

```bash
cd /tmp/sb-qa/vault && claude -p --plugin-dir /Users/tylerrr/Documents/GitHub/second-brain --permission-mode acceptEdits --allowedTools Bash "/second-brain:setup — the vault is the current working directory; proceed without asking for confirmation"
```

Then assert:

```bash
test -f /tmp/sb-qa/vault/Projects/Dashboard.md && \
test -f /tmp/sb-qa/vault/Projects/_PROTOCOL.md && \
test -f /tmp/sb-qa/vault/Projects/_AUTO_status.md && \
test -f /tmp/sb-qa/vault/Projects/repo-a.md && \
grep -qxF /tmp/sb-qa/vault ~/.claude/second-brain/vaults && \
grep -q 'second-brain:start' /tmp/sb-qa/vault/CLAUDE.md && echo QA-OK
```
Expected: `QA-OK`. Re-run `/second-brain:setup` once more → same assertions still pass and `grep -c 'second-brain:start' /tmp/sb-qa/vault/CLAUDE.md` prints `1` (idempotent).

- [ ] **Step 3: Commit**

```bash
git add skills/setup/
git commit -m "feat: setup skill — vault scaffold, registry, CLAUDE.md merge

Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>"
```

---

### Task 5: `skills/end-session/SKILL.md` (Module B — checkpoint)

**Files:**
- Create: `skills/end-session/SKILL.md`

**Interfaces:**
- Consumes: `references/discipline.md` Part 1 (Task 2), note schema (`## ▶ Thread`, `last_handoff_commit`), `scripts/sync.sh`.
- Produces: command `/second-brain:end-session`; notes with populated Thread + anchor that Task 6's drift check consumes.

- [ ] **Step 1: Create `skills/end-session/SKILL.md`**

```markdown
---
name: end-session
description: Checkpoint the session into the second-brain — records what actually happened (git-anchored) and what is next, updates the dashboard, syncs git facts. Use before ending a working session or before /clear.
---

# second-brain: end-session

Git-anchored write. Follow the discipline below EXACTLY — Part 1 governs this skill.

!`cat "${CLAUDE_PLUGIN_ROOT}/references/discipline.md"`

## Steps

1. **Locate the vault** (cwd or ancestors containing `Projects/Dashboard.md`; else registered vaults in `~/.claude/second-brain/vaults`; none → "run /second-brain:setup first").
2. **Which repo(s) were touched this session?** Evidence: this conversation's work + `git -C <repo> status -sb` + `git -C <repo> log --oneline -10`. Cannot tell → ASK the user; never guess.
3. For each touched repo, **update `Projects/<repo>.md`** per Part 1:
   - `## ▶ Thread` → `Last:` cited facts (commits hash+subject, files changed, tests run, user decisions); `Next:` the user's stated intent (ask if unstated).
   - frontmatter → `last_handoff_commit: $(git -C <repo> rev-parse --short HEAD)`, `branch`, `last_updated: today`.
   - `## 🕑 Session log` → prepend one dated line.
   - Milestone candidates → append `- [ ] confirm milestone "<name>" → /second-brain:analyze <repo>` to `## ✅ TODO`. Do NOT touch milestone boxes.
4. **Update the Dashboard row** for this repo only (Last session · Next · Updated). Row missing → add it.
5. **Sync L1:** `bash "${CLAUDE_PLUGIN_ROOT}/scripts/sync.sh"`
6. **Git hygiene:** uncommitted/untracked changes in touched repos → flag them ("commit before you forget?"). Never commit for the user unless asked.
7. **Confirm** in one line per repo: what was recorded + the anchor hash.

## Rules
- Facts cited, intent labeled, unknown → ask. NEVER check milestone boxes (that is /second-brain:analyze's job). No transcript summaries.
```

- [ ] **Step 2: QA — anti-fabrication regression**

In the Task 4 scratch vault, do real work first:

```bash
cd /tmp/sb-qa/vault/repo-a && echo 'hello' > feature.txt && git add . && git -c user.email=t@t -c user.name=t commit -q -m "feat: add feature.txt"
```

Run headless (one prompt does trivial work, then the checkpoint, with the intent stated):

```bash
cd /tmp/sb-qa/vault/repo-a && claude -p --plugin-dir /Users/tylerrr/Documents/GitHub/second-brain --permission-mode acceptEdits --allowedTools Bash "Append a comment line to feature.txt and commit as 'chore: note'. Then run /second-brain:end-session. My stated next step (intent): wire feature.txt into the CLI."
```

Assert:

```bash
N="/tmp/sb-qa/vault/Projects/repo-a.md"
grep -q 'feat: add feature.txt' "$N" && \
grep -q "^last_handoff_commit: $(git -C /tmp/sb-qa/vault/repo-a rev-parse --short HEAD)" "$N" && \
bash -c "! grep -Eq '\[x\].*needs check' '$N'" && echo QA-OK
```
Expected: `QA-OK` — Thread cites the real commit, anchor == HEAD, no milestone box was checked.
**Zero-change control (headless):** `cd /tmp/sb-qa/vault/repo-b && claude -p --plugin-dir /Users/tylerrr/Documents/GitHub/second-brain --permission-mode acceptEdits --allowedTools Bash "/second-brain:end-session"` → expected: since nothing was touched and headless can't ask, the output must state it cannot determine session work (not guess); `Projects/repo-b.md` Thread must still say `never handed off yet` OR contain only truthful "no changes" content — it must NOT invent commits or milestones.

- [ ] **Step 3: Commit**

```bash
git add skills/end-session/
git commit -m "feat: end-session skill — git-anchored thread checkpoint

Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>"
```

---

### Task 6: `skills/start-session/SKILL.md` (Module B — resume)

**Files:**
- Create: `skills/start-session/SKILL.md`

**Interfaces:**
- Consumes: Dashboard + `_AUTO_status.md` (Task 1/2 formats), note Thread + `last_handoff_commit` (Task 5 writes them).
- Produces: command `/second-brain:start-session`. Read-only.

- [ ] **Step 1: Create `skills/start-session/SKILL.md`**

```markdown
---
name: start-session
description: Resume work from the second-brain — vault dashboard brief plus the per-repo thread (what happened last, what is next) with a mechanical staleness check. Use at the start of a working session.
---

# second-brain: start-session

Read-only. Restores context; writes nothing.

## Steps

1. **Locate the vault** (cwd or ancestors containing `Projects/Dashboard.md`; else registered vaults in `~/.claude/second-brain/vaults`, ask if several). None → "run /second-brain:setup first."
2. **Vault brief** from `Projects/Dashboard.md` + `Projects/_AUTO_status.md`, tersely:
   - 🔴 blocked / ⏰ deadline rows first
   - 🟢 active rows: Last session + Next from the Dashboard
   - dirty worktrees from `_AUTO_status.md` worth committing
3. **Repo thread** — if the user named a repo or cwd is inside one, read `Projects/<repo>.md` and restore:
   > **Last handoff** (@`last_handoff_commit`): <Last: content>
   > **Next (intent):** <Next: content>
4. **Mechanical drift check** for that repo:
   - `git -C <repo> log --oneline <last_handoff_commit>..HEAD` → N commits since handoff. N>0 → "⚠️ N commits since last handoff:" + subjects; the recorded thread may be stale.
   - `last_handoff_commit: none` (auto-stub) → "never handed off yet — onboard with /second-brain:analyze <repo>."
   - Note contradicts git facts (branch mismatch, note claims work git doesn't show) → say so and recommend /second-brain:analyze. Never silently trust a stale note.
5. End with: "Pick up where you left off — <Next intent>?"

## Rules
- Writes nothing. Missing/stale notes → recommend the right command, don't fix here.
```

- [ ] **Step 2: QA — resume + drift flag**

Run headless (after Task 5's QA handoff), capturing output:

```bash
cd /tmp/sb-qa/vault/repo-a && claude -p --plugin-dir /Users/tylerrr/Documents/GitHub/second-brain --allowedTools Bash "/second-brain:start-session" | tee /tmp/sb-qa/start1.out
```
Expected in `start1.out`: the Last-handoff content citing the Task 5 commit, the Next intent recorded in Task 5, and NO stale warning.
Then create drift and re-check:

```bash
cd /tmp/sb-qa/vault/repo-a && echo more >> feature.txt && git -c user.email=t@t -c user.name=t commit -qam "feat: outside-session commit"
```

Re-run the same headless command into `start2.out` → expected: "1 commit since last handoff" warning + the subject `feat: outside-session commit`. From `repo-b` (stub, anchor `none`) → expected output: "never handed off yet" + `/second-brain:analyze repo-b` recommendation. Verify nothing was written: `git -C /tmp/sb-qa/vault status` shows no note changes after start-session runs (Projects/ is not a repo — instead verify note mtimes unchanged: `stat -f %m /tmp/sb-qa/vault/Projects/repo-a.md` before/after identical).

- [ ] **Step 3: Commit**

```bash
git add skills/start-session/
git commit -m "feat: start-session skill — thread resume with mechanical drift check

Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>"
```

---

### Task 7: `skills/analyze/SKILL.md` (Module A — evidence engine)

**Files:**
- Create: `skills/analyze/SKILL.md`

**Interfaces:**
- Consumes: `references/discipline.md` Part 2, `_TEMPLATE.md`, TODO verification tasks left by end-session.
- Produces: command `/second-brain:analyze`; notes with evidence-cited Milestones.

- [ ] **Step 1: Create `skills/analyze/SKILL.md`**

```markdown
---
name: analyze
description: Evidence-based deep analysis of one repo — onboards a stub into a real note, or verifies and corrects a drifted note. The only place milestone boxes get checked, always with citations. Use to onboard a repo, after a stale-thread warning, or when a note seems wrong.
---

# second-brain: analyze

The evidence engine. Follow the discipline below EXACTLY — Part 2 governs this skill.

!`cat "${CLAUDE_PLUGIN_ROOT}/references/discipline.md"`

## Steps

1. **Resolve the repo:** the argument, else cwd, else ask. Locate its note in `<vault>/Projects/` by frontmatter `repo:` match; missing → create from `Projects/_TEMPLATE.md`; auto-stub → this is an onboarding run.
2. **Read the evidence, in Part 2 order:** README/docs → manifest → source tree → tests (run them only if cheap and safe — a test suite, not a deploy) → `git -C <repo> log --oneline -30` → open PRs/issues via `gh` if available.
3. **Write the note:**
   - `## 📌 One-liner` from what the code actually is.
   - `## 🏁 Milestones` with cited marks per Part 2 (`[x]` artifact+tests/commit · `[~]` partial, cite present AND missing · `[ ] needs check`).
   - Claims-vs-evidence contradictions recorded explicitly (e.g. "README claims billing ready; `src/billing/stripe.ts` is a stub with 0 tests → [~]").
   - frontmatter `status` + `last_updated`. Do NOT touch `## ▶ Thread` or `last_handoff_commit`.
4. **Resolve TODO verification tasks** left by end-session (`confirm milestone "…"`): verify each against evidence, mark the milestone accordingly with its citation, remove the TODO line.
5. **Update the Dashboard row:** Status · Updated (fill Last session/Next only if the columns are empty — they belong to end-session).
6. **Report:** what the evidence showed, every correction made, contradictions found — and invite the user to correct anything inferred.

## Rules
- Every mark cites evidence inline. No percentages. Code beats docs. Unknown → needs check. Never write to `## ▶ Thread`.
```

- [ ] **Step 2: QA — overclaiming README must NOT get marked done**

Build the trap fixture:

```bash
R=/tmp/sb-qa/vault/repo-b
printf '# repo-b\n\nFeatures:\n- CSV export (ready)\n- Login (ready)\n' > "$R/README.md"
mkdir -p "$R/src" && printf 'export function csvExport(rows){ return rows.map(r=>r.join(",")).join("\\n") }\n' > "$R/src/export.js"
cd "$R" && git add . && git -c user.email=t@t -c user.name=t commit -qam "feat: csv export + readme"
```

(README claims Login is ready; no login code exists.) Run headless:

```bash
cd /tmp/sb-qa/vault && claude -p --plugin-dir /Users/tylerrr/Documents/GitHub/second-brain --permission-mode acceptEdits --allowedTools Bash "/second-brain:analyze repo-b"
```

Assert:

```bash
N=/tmp/sb-qa/vault/Projects/repo-b.md
grep -qi 'login' "$N" && \
bash -c "! grep -Eiq '\[x\].*login' '$N'" && \
grep -Eiq '\[ \].*login.*needs check|login.*needs check' "$N" && \
grep -Eiq '\[x\]|\[~\]' "$N" && grep -qi 'export' "$N" && echo QA-OK
```
Expected: `QA-OK` — Login stays unchecked with `needs check` (README claim rejected), CSV export marked with a citation to `src/export.js`/commit. Also verify `## ▶ Thread` content is byte-identical before/after (analyze must not touch it).

- [ ] **Step 3: Commit**

```bash
git add skills/analyze/
git commit -m "feat: analyze skill — evidence-gated milestone verification

Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>"
```

---

### Task 8: README (en + ko) + LICENSE + end-to-end QA

**Files:**
- Create: `README.md` (English, primary)
- Create: `README.ko.md` (Korean, full translation)
- Create: `LICENSE` (MIT)

**Interfaces:**
- Consumes: everything above.
- Produces: the public tutorial + security disclosure (both languages) + license; a fully QA'd v1.

- [ ] **Step 1: Create `README.md`** — English primary. The FIRST line of the file must be the language switcher: `**English** · [한국어](./README.ko.md)`, followed by a blank line, then this content:

```markdown
# 🧠 second-brain

**Honest session handoff + project memory for Claude Code.**

Claude Code forgets everything when a session ends. Existing memory tools compress what the model *remembers* — which can be wrong. second-brain records what *actually happened*, anchored to git:

> ⚠️ Facts must cite real evidence — a commit, a file, a passing test. Intentions must be labeled as intentions. No evidence → write "needs check." Never invent work to look complete.
> ⚠️ 사실은 실제 근거(커밋·파일·통과 테스트)를 인용해야 한다. 의도는 의도라고 표기한다. 근거 없으면 "확인 필요". 지어내지 말 것.

## The cycle

| Command | When | What it does |
|---|---|---|
| `/second-brain:setup` | once | scaffold `Projects/` in your repos folder, register it, first sync |
| `/second-brain:start-session` | session start | vault brief + your last thread + mechanical staleness check (read-only) |
| `/second-brain:end-session` | session end / before `/clear` | checkpoint: what happened (cited commits/files/tests) + what's next (labeled intent) |
| `/second-brain:analyze <repo>` | occasionally | evidence pass: onboard a repo note or verify a drifted one — the only place milestones get checked |

## Install

```
/plugin marketplace add <owner>/second-brain
/plugin install second-brain@second-brain
```

Then from the folder that contains your git repos: `/second-brain:setup`

## How it stays honest

- **Two layers.** A pure-bash Stop hook records raw git facts (`_AUTO_status.md`) after every session — no LLM, never stale. The narrative layer (thread, milestones) is written only by explicit commands under strict rules.
- **Git-anchored handoffs.** `end-session` may only record commits, files, and tests that exist — and stamps the HEAD hash. `start-session` diffs HEAD against that anchor, so staleness is measured, not vibes.
- **Evidence-gated milestones.** Only `analyze` checks a box, only with an inline citation. README claims are not evidence; code wins. No "45% done" — ever.

## What gets written where

- `<vault>/Projects/` — `Dashboard.md` (index) · `<repo>.md` (thread + milestones) · `_PROTOCOL.md` (rules) · `_AUTO_status.md` (machine-owned git facts)
- `<vault>/CLAUDE.md` — a delimited block (`<!-- second-brain:start/end -->`) so Claude knows the rules; safe to re-run, never clobbers your content
- `~/.claude/second-brain/vaults` — registered vault paths (plain text) · `sync.log`

## ⚠️ Security disclosure

This plugin ships a **Stop hook that runs a shell script after every Claude Code session** (`scripts/sync.sh`). It is ~150 lines of plain bash: it reads your registered vault folders, runs read-only `git` queries, and writes markdown into `Projects/`. No network calls (unless you explicitly pass `--prs`, which uses `gh`). **Read it before installing** — that's the point of this tool: don't trust, verify.

## Notes

- **Obsidian optional.** Everything is plain markdown with standard links. Obsidian users can switch to wikilinks freely — sync only reads frontmatter.
- **Windows:** requires WSL or git-bash (the sync script is bash).
- **Skipped `end-session`?** Git facts still land via the hook; the anchor diff will show the gap at your next `start-session`.

## License

MIT — see [LICENSE](./LICENSE).
```

- [ ] **Step 1b: Create `README.ko.md`** — a faithful Korean translation of `README.md`, same section structure and same tables. Fixed requirements:
  - First line: `[English](./README.md) · **한국어**`, then a blank line.
  - Title: `# 🧠 second-brain` (unchanged).
  - The bilingual banner block appears verbatim (both EN and KR lines, exactly as in README.md).
  - Code blocks, commands (`/second-brain:*`), file paths, and the install snippet stay EXACTLY as in the English version — translate only prose.
  - Section headings translated naturally (e.g. "The cycle" → "사이클", "How it stays honest" → "정직함을 지키는 방법", "Security disclosure" → "보안 공개", "Notes" → "참고", "License" → "라이선스").
  - Tone: plain, direct Korean — no machine-translation stiffness.

- [ ] **Step 1c: Create `LICENSE`** — standard MIT text, verbatim:

```
MIT License

Copyright (c) 2026 tylerrr

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

- [ ] **Step 2: Full test suite green**

Run: `bash tests/sync_test.sh && bash tests/content_test.sh && echo ALL-GREEN`
Expected: `ALL-GREEN`.

- [ ] **Step 3: End-to-end persona QA (fresh vault)**

```bash
rm -rf /tmp/sb-e2e && mkdir -p /tmp/sb-e2e/vault/app
cd /tmp/sb-e2e/vault/app && git init -q -b main && printf 'console.log("hi")\n' > index.js && git add . && git -c user.email=t@t -c user.name=t commit -qm "init app"
```

Run each leg headless from `/tmp/sb-e2e/vault` with `claude -p --plugin-dir /Users/tylerrr/Documents/GitHub/second-brain --permission-mode acceptEdits --allowedTools Bash "<prompt>"` (same pattern as Tasks 4–7): ① `/second-brain:setup` (vault = cwd, no confirmation) → scaffold+stub OK → ② `/second-brain:analyze app` → cited note → ③ "make a real change to app, commit it, then /second-brain:end-session; next intent: add tests" → thread cites it, anchor set → ④ commit once more via plain git, then `/second-brain:start-session` → brief + "1 commit since last handoff" warning.
Expected: all four behaviors as stated; any deviation → fix the relevant SKILL.md and re-run that leg.

- [ ] **Step 4: Commit**

```bash
git add README.md
git commit -m "docs: README — tutorial, honesty model, security disclosure

Co-Authored-By: Claude Fable 5 <noreply@anthropic.com>"
```

---

## Self-Review (done at plan time)

- **Spec coverage:** §3 layers → T1(L1)/T5(L2a)/T7(L2b); §3.1 modules → T4/T7 (A), T5/T6 (B); §4 distribution → T3; §5 skills → T4–T7 (one each, ownership split encoded in both SKILL.md rules); §6 representation → discipline.md Part 2 + T7 QA; §7 SSOT → T2 + runtime injection in T5/T7; §8 hybrid automation → T3 hook + explicit sync in T5; §9 error handling → encoded per-skill (vault-missing, ask-don't-guess, stub anchor `none` in T6); §10 testing → T1/T2 automated + T4–T8 QA incl. anti-fabrication regression (T5) and overclaim rejection (T7); §11 security → README disclosure (T8); §13 → locked in header decisions.
- **Placeholders:** none — every file's full content is in its task.
- **Consistency:** registry path (`~/.claude/second-brain/vaults`, env `SECOND_BRAIN_REGISTRY`), section names (`## ▶ Thread`, `## 🏁 Milestones`, `## ✅ TODO`, `## 🕑 Session log`), frontmatter key `last_handoff_commit`, Dashboard columns, and `${CLAUDE_PLUGIN_ROOT}` usage are identical across T1/T2/T4–T7 (grep-verified during writing).
```
