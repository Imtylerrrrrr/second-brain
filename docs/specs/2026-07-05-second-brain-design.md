# second-brain — Design Spec

- **Date:** 2026-07-05 (rev 2 — context-first redesign)
- **Status:** Draft (pending user review)
- **Author:** tylerrr + Claudian agent
- **One-liner:** An honest session handoff + project memory for Claude Code — context anchored to real git facts, progress only with evidence, never guessed.

> ⚠️ **Core rule (repeated throughout the product):** Facts must cite real evidence — a commit, a file, a passing test. Intentions must be labeled as intentions. No evidence → write "needs check." Never invent work to look complete.
> ⚠️ 사실은 실제 근거(커밋·파일·통과 테스트)를 인용해야 한다. 의도는 의도라고 표기한다. 근거 없으면 "확인 필요". 완성돼 보이려고 지어내지 말 것.

---

## 1. Purpose & positioning

**Target user: agent-native developers** — people who already drive their work through Claude Code and deliberately manage session boundaries (`/compact`, `/clear`). For them the daily pain is not "% complete" — it's **thread continuity**: *what was I doing, what did I decide, what's next* when they return to a repo.

`second-brain` replaces the compact-and-pray cycle with an **intentional, per-repo session handoff**: `/end-session` checkpoints the thread, `/start-session` resumes it — plus a lightweight cross-repo dashboard, and an optional deep evidence pass for when the notes must be verified against code reality.

**Positioning is deliberate.** Research (2026-07) shows session-memory *storage* is crowded — claude-mem (46K★), built-in Auto Memory, `/compact`, dozens of handoff plugins. Those are **automatic, fuzzy, and global** (the model compresses what it remembers — which can be wrong). Our differentiator is the **discipline layer applied to handoff**:

1. **Git-anchored context** — "what happened" cites commits/diffs, not the model's recollection.
2. **Intent labeling** — "what's next" is recorded as *stated intent*, never dressed up as fact.
3. **Evidence-gated progress** (optional deep pass) — milestones are only marked from real code/tests/git.
4. **User-controlled** — handoffs happen when the developer says so, per repo, not ambient magic.

In short: **the only handoff that doesn't lie about what you did.**

## 2. Non-goals (YAGNI)

- **No transcript dump / conversation compression** — that's `/compact` and claude-mem's job. We persist *work state*, not chat.
- **No synthesized "% complete" or "done" judgments.** LLMs are systematically overconfident at completion estimates; we emit binary, cited facts only (§6), and only in the deep pass.
- **No ambient auto-injection.** A SessionStart auto-brief was considered and rejected: the target user installed this *to* manage sessions intentionally; ceremony here is a feature, not friction.
- Not an MCP server / vector DB / graph memory (no infra).
- The unit is a **vault of repos** (multi-project); single-repo users point the vault at the parent folder.
- No Windows-native support in v1 (bash script → requires WSL/git-bash; documented).

## 3. Architecture

### 3.1 Layers

| Layer | What it produces | LLM? | Written by | Staleness |
|-------|------------------|------|------------|-----------|
| **L1 — Mechanical sync** | Raw git facts: branch, last commit, dirty count, ahead/behind | No | `sync.sh` (Stop hook best-effort + explicit) | Never stale (regenerated) |
| **L2a — Session handoff** | Git-anchored thread context: what happened (cited) + next (labeled intent) | Yes | `/end-session` | Anchored to a commit hash → drift is *measurable* |
| **L2b — Deep evidence pass** | Evidence-gated, binary milestone facts | Yes | `/analyze` | Can drift → surfaced by `/start-session` |

The Dashboard is a **lightweight index** over all three: per repo, one row = branch · last-thread one-liner · next step · git facts. Deep detail lives in each `<repo>.md`.

### 3.2 Module structure — 2 modules, 1 plugin

```
  ┌── MODULE A: DASHBOARD ──────┐      ┌── MODULE B: SESSION CONTEXT ────┐
  │  (build + verify the board) │      │  (the daily cycle — the core)   │
  │   /setup    (once)          │      │   /start-session  resume thread │
  │   /analyze  (occasional)    │      │   /end-session    checkpoint    │
  └───────────┬─────────────────┘      └───────────────┬─────────────────┘
              │ scaffold / evidence-verify              │ read + git-anchored write
              ▼                                         ▼
  ┌───────────────────────────────────────────────────────────────────────┐
  │   SHARED STORE  =  Projects/  (markdown, in the vault)                 │
  │   Dashboard.md (index) · <repo>.md (thread + milestones) ·             │
  │   _PROTOCOL.md · _TEMPLATE.md                                          │
  │   ────────────────────────────────────────────────────────────────    │
  │   _AUTO_status.md  ◄──  sync.sh   (Stop hook, best-effort, L1)        │
  └───────────────────────────────────────────────────────────────────────┘
```

- **Module B — Session Context** (`start-session`, `end-session`): the product's core loop, used every session. Owns the note's **Thread section** and session log.
- **Module A — Dashboard** (`setup`, `analyze`): scaffolding (once) and the evidence engine (occasional — onboarding a repo properly, or verifying a note that drifted). Owns the note's **Milestones section**.
- Write ownership is disjoint: `end-session` never judges milestones; `analyze` never fabricates thread context. Both follow the discipline SSOT (§7).

### 3.3 Data flow — end-to-end

| # | When | Command | Module | Reads | Writes |
|---|------|---------|--------|-------|--------|
| 0 | install | `/plugin install second-brain` | — | — | hooks auto-registered |
| 1 | first run | `/setup` | A | scan vault | `Projects/` skeleton, vault registry, `CLAUDE.md` block, first sync |
| 2 | onboard (optional) | `/analyze acme-client` | A | code·tests·git·PRs | note Milestones (cited), Dashboard row |
| 3 | day 1 start | `/start-session` | B | Dashboard, `_AUTO_status`, note Thread | — |
| 4 | (work) | — | — | — | — |
| 5 | day 1 end | `/end-session` | B | session diff, git log | note Thread (`Last:` cited commits · `Next:` intent), session log, `last_handoff_commit`, Dashboard row, sync. May flag milestone *candidates* → `/analyze` |
| 6 | session stop | *(Stop hook, auto)* | — | git | `_AUTO_status.md` |
| 7 | day 8 start | `/start-session` | B | Dashboard, `_AUTO_status` | — → flags **"4 commits since last handoff @a1b2 ⚠️ thread may be stale"** |
| 8 | when suspicious | `/analyze recipe-app` | A | code·git reality | Milestones corrected against evidence, Dashboard row |

**The staleness-defense loop:** every handoff records the HEAD hash (`last_handoff_commit`). `/start-session` mechanically diffs HEAD against it — drift detection is **exact, not vibes**. L1 stays fresh via hook + explicit sync; L2b drift is handed to `/analyze`.

## 4. Distribution — Claude Code plugin

Chosen after research overturned the "setup skill registers the hook" assumption (a skill **cannot** reliably edit `settings.json` mid-session; that is an anti-pattern).

- Shipped as a **plugin** (`.claude-plugin/plugin.json`), installable via a marketplace: `/plugin marketplace add <owner>/second-brain` → `/plugin install second-brain@second-brain`.
- **Plugin benefits used:** namespaced commands (`/second-brain:*`, no collisions), auto-update on new commits (omit `version` in `plugin.json`), native hook registration (`hooks/hooks.json`).
- English-primary docs, Korean secondary.

### Repo / plugin layout
```
second-brain/
  .claude-plugin/plugin.json      # metadata; omit `version` → every commit auto-updates users
  hooks/hooks.json                # Stop hook (best-effort) → scripts/sync.sh
  scripts/sync.sh                 # reads vault registry, writes each vault's _AUTO_status.md (git facts only)
  skills/                         # 4 skills = 2 modules
    setup/SKILL.md                # /second-brain:setup          ┐ Module A: Dashboard
    analyze/SKILL.md              # /second-brain:analyze        ┘ (build + evidence-verify)
    start-session/SKILL.md        # /second-brain:start-session  ┐ Module B: Session Context
    end-session/SKILL.md          # /second-brain:end-session    ┘ (daily thread cycle)
  references/
    discipline.md                 # SSOT: handoff rules + deep-analysis methodology (§7)
  templates/
    Projects/{Dashboard,_PROTOCOL,_TEMPLATE}.md
    CLAUDE-block.md               # delimited block merged into the vault CLAUDE.md
  docs/specs/                     # this spec
  README.md                       # tutorial + security disclosure (English, primary)
  README.ko.md                    # Korean translation
  LICENSE                         # MIT
```

## 5. Components — the 4 skills (2 modules)

Namespaced under `/second-brain:`. **Module B is the daily core; Module A is setup + occasional verification.**

### Module B — Session Context (the core loop)

#### 5.1 `/second-brain:start-session` — resume the thread (read-only)
- Read `Dashboard.md` + `_AUTO_status.md`; brief: what's hot / blocked / has deadlines across the vault.
- If the user named a repo (or cwd is a repo), load its note **Thread**: last handoff (cited commits) + recorded next intent → "you left off at X, next was Y."
- **Drift flagging:** diff current HEAD against `last_handoff_commit`. Commits since handoff → "N commits outside recorded sessions ⚠️"; old note + heavy drift → recommend `/analyze <repo>`. Never silently trust a stale note.
- Writes nothing.

#### 5.2 `/second-brain:end-session` — checkpoint the thread (git-anchored write)
- Determine which repo(s) were touched this session (context + git). **If it can't tell, it asks — never guesses.**
- Update the note's **Thread**:
  - `Last:` what happened, **citing real artifacts** — commits (hash + subject), files changed, tests run. No transcript summary, no uncited claims.
  - `Next:` the developer's stated next step, **labeled as intent** (confirm with the user if ambiguous).
  - Record `last_handoff_commit: <HEAD>` in frontmatter; add one session-log line; bump `last_updated`.
- **Milestone candidates, not judgments:** if the diff suggests a milestone may be complete, it does **not** check the box — it appends a verification task to `## TODO` ("confirm milestone 'checkout works E2E' → `/analyze`") and says so in its output. A task to verify is not a fabricated fact; the candidate survives the session without polluting the Milestones section.
- Sync the Dashboard row (thread one-liner + next); run `sync.sh` (explicit, in addition to the best-effort hook); flag git hygiene (uncommitted/untracked).

### Module A — Dashboard (build + evidence-verify)

#### 5.3 `/second-brain:setup` — one-time onboarding
1. Detect vault root (folder containing the user's git repos); confirm or let user override.
2. Scaffold `Projects/` skeleton: `Dashboard.md` (empty index), `_PROTOCOL.md` (rules + banner), `_TEMPLATE.md`.
3. Register the vault's absolute path in a vault registry (e.g. `~/.claude/second-brain/vaults.json`) so the plugin's Stop hook knows where to sync — **resolves the cwd-≠-vault problem**.
4. Run `sync.sh` once → `_AUTO_status.md` + one auto-stub note per detected repo.
5. Merge a delimited block (`<!-- second-brain:start -->…<!-- end -->`) into the vault `CLAUDE.md` (create if absent, idempotent, non-destructive) pointing to the protocol and the 4 commands.
6. Print a summary: repos found + next steps (`/second-brain:start-session`, optionally `/second-brain:analyze <repo>` to onboard notes properly).

#### 5.4 `/second-brain:analyze <repo>` — the evidence engine (occasional power tool)
- **When:** onboarding a repo into a real note; a note flagged stale/drifted; an `end-session` milestone candidate needs confirmation; the user distrusts a note.
- Reads README, manifest, source tree, tests, git log, open PRs/issues → derives **binary, cited** milestone facts (§6). Explicitly contrasts claims vs. evidence (README says "billing ready", webhook 404s → IN PROGRESS with the contradicting evidence).
- Updates the note's Milestones + status and the Dashboard row. Does not touch the Thread section.

## 6. Progress representation — binary, evidence-cited (analyze-owned)

Milestones are stated as verifiable facts with their evidence source. **No percentages.**
```
[x] Auth        src/auth/*.ts · 8 tests passing @3f1a
[~] Billing     src/billing/stripe.ts stubbed (0 tests); webhook → 404      (partial: cited)
[ ] Dashboard   no src/dashboard/*, no route  → needs check (README lists it; code does not)
```
- `[x]` requires a concrete artifact/commit/passing test cited inline; `[~]` requires cited partial evidence; no evidence → `needs check`, never assumed.
- Only `/analyze` checks these boxes. `/end-session` may only nominate candidates.
- Rationale: binary "test X passes / endpoint exists" is defensible; a synthesized "45% done" is itself a hallucination surface (arXiv 2602.06948, 2603.25928).

### Note schema (per `<repo>.md`)
- Frontmatter: `status · branch · deadline · last_updated · last_handoff_commit`
- `## ▶ Thread` — `Last:` (cited) / `Next:` (intent) — **owned by end-session**
- `## Milestones` — evidence-gated checklist (§6) — **owned by analyze**
- `## TODO` / `## Session log` (append-only, newest first)

## 7. Discipline methodology (SSOT: `references/discipline.md`)

Single source of truth read at runtime by both writing skills (via `` !`cat ${CLAUDE_PLUGIN_ROOT}/references/discipline.md` ``), so the rules never diverge. Two parts:
- **Handoff rules** (for `end-session`): facts cite commits/files/tests; next steps are labeled intent; no transcript summaries; ask-don't-guess when the repo or the "next" is unclear.
- **Deep-analysis methodology** (for `analyze`): what to read and in what order; evidence-tagging rules; the ban on synthesized %; claims-vs-evidence contrast.
- The anti-fabrication banner heads the file; `_PROTOCOL.md` in the vault carries the same rules for human readers.

## 8. Automation — hybrid, hook is best-effort

- **Stop hook** (`hooks/hooks.json`, global once plugin enabled): runs `sync.sh` on session end to refresh L1 git facts for every registered vault. **Best-effort safety net** — Stop hooks are documented to fail silently in some versions; if the user skips `/end-session`, git facts still land, only the thread narrative is missing.
- **Explicit path is primary:** `/end-session` always syncs too; correctness never depends on the hook firing.
- `sync.sh` guards against the classic hook bug (non-interactive shells must not emit stray stdout that corrupts hook JSON).
- **No SessionStart injection** (§2 non-goals) — resume is intentional via `/start-session`.

## 9. Error handling

- `setup`: 0 repos found → still scaffold + warn. Existing `CLAUDE.md`/hook → merge idempotently, never clobber. Non-bash environment (Windows) → detect and instruct WSL/git-bash.
- `start-session`: no `Projects/` → "run `/second-brain:setup` first." Note missing for a named repo → offer `/analyze`. Auto-stub note without `last_handoff_commit` → no drift math possible; say "never handed off yet" and offer `/analyze` to onboard.
- `end-session`: can't identify touched repo → **ask**. Ambiguous "next" → **ask**, don't invent an intent.
- `analyze`: repo not found → ask.
- `sync.sh`: per-repo git failures isolated; one bad repo never aborts the sync.

## 10. Testing

- `sync.sh`: pure bash → assertion tests against a scratch vault with 2 fake git repos (branch/dirty/stub-creation correctness; malformed-repo isolation).
- Skills, against the scratch vault (file-effect assertions):
  - `setup` → skeleton + registry entry + stubs created; re-run is idempotent.
  - `end-session` → **anti-fabrication regression**: Thread `Last:` contains only cited commits/files that actually exist; zero-change session → no invented work; milestone boxes untouched (candidates only); `last_handoff_commit` == HEAD.
  - `start-session` → restores Thread verbatim; commits beyond `last_handoff_commit` → drift flagged.
  - `analyze` → milestones carry citations; an overclaiming README is NOT marked done.

## 11. Security & trust (public distribution)

- The plugin ships a Stop hook that **runs arbitrary shell code on every session end** — README discloses this prominently; `sync.sh` is short, readable, git-only, no network (except optional `--prs`).
- No secrets in shipped files. No plugin signing exists in Claude Code; trust is repo-based — submit to the community marketplace for a vetting signal.
- The hook is **optional**: users can decline/disable it and rely solely on the explicit skills.

## 12. Known risks (tracked honestly)

1. **Crowded space** — handoff/memory tools abound; our defensible edge is the *discipline* (git-anchored, intent-labeled, user-controlled). Marketing must lead with that, not "memory."
2. **Skipped ceremony** — the design accepts that a skipped `/end-session` loses that session's narrative (target users chose this workflow deliberately). Mitigation: L1 hook still captures git facts, and the `last_handoff_commit` diff makes the gap visible instead of silent.
3. **Hook reliability** — Stop hooks fail silently in some versions; hence best-effort + explicit primary path.
4. **LLM progress overconfidence** — confined to `/analyze` and mitigated by the no-% / cited-evidence rule (§6); `end-session` never judges completion.
5. **Cross-platform** — bash-only in v1.

## 13. Open questions

- Vault registry location & format (`~/.claude/second-brain/vaults.json`?) — finalize in the plan.
- Dashboard index columns — exact minimal set (branch · thread one-liner · next · updated?).
- Marketplace: self-hosted repo vs. submit to `claude-community`.
- Wikilinks (Obsidian) vs. standard markdown links in scaffolded templates — default standard, document wikilink option.
