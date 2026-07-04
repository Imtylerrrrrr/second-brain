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
