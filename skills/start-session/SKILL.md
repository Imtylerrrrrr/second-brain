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
