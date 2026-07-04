**English** · [한국어](./README.ko.md)

# 🧠 second-brain

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/LICENSE-MIT-97CA00?style=for-the-badge&labelColor=3C3C3C" alt="License: MIT"></a>&nbsp;
  <a href="https://claude.com/claude-code"><img src="https://img.shields.io/badge/PLUGIN-CLAUDE_CODE-D97757?style=for-the-badge&labelColor=3C3C3C" alt="Claude Code plugin"></a>
</p>

**Honest session handoff + project memory for Claude Code.**

Claude Code forgets everything when a session ends. Existing memory tools compress what the model *remembers* — which can be wrong. second-brain records what *actually happened*, anchored to git.

**The rule it holds itself to — the exact text the skills follow at runtime:**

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
/plugin marketplace add Imtylerrrrrr/second-brain
/plugin install second-brain@second-brain
```

Then from the folder that contains your git repos: `/second-brain:setup`

## How it stays honest

- **Two layers.** A pure-bash Stop hook records raw git facts (`_AUTO_status.md`) after every session (best-effort — `end-session` always syncs explicitly) — no LLM, never stale. The narrative layer (thread, milestones) is written only by explicit commands under strict rules.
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
- **Skipped `end-session`?** Git facts still land via the best-effort hook; the anchor diff will show the gap at your next `start-session`.

## License

MIT — see [LICENSE](./LICENSE).
