---
name: analyze
description: Evidence-based deep analysis of one repo — onboards a stub into a real note, or verifies and corrects a drifted note. The only place milestone boxes get checked, always with citations. Use to onboard a repo, after a stale-thread warning, or when a note seems wrong.
---

# second-brain: analyze

The evidence engine. Follow the discipline below EXACTLY — Part 2 governs this skill.

!`cat "${CLAUDE_PLUGIN_ROOT}/references/discipline.md"`

## Steps

1. **Locate the vault** (cwd or ancestors containing `Projects/Dashboard.md`; else registered vaults in `~/.claude/second-brain/vaults`, ask if several; none → "run /second-brain:setup first"). **Resolve the repo:** the argument, else cwd, else ask. Locate its note in `<vault>/Projects/` by frontmatter `repo:` match; missing → create from `Projects/_TEMPLATE.md`; auto-stub → this is an onboarding run.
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
