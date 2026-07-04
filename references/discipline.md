# second-brain discipline (SSOT)

> ⚠️ Facts must cite real evidence — a commit, a file, a passing test. Intentions must be labeled as intentions. No evidence → write "needs check." Never invent work to look complete.
> ⚠️ 사실은 실제 근거(커밋·파일·통과 테스트)를 인용해야 한다. 의도는 의도라고 표기한다. 근거 없으면 "확인 필요". 지어내지 말 것.

## Part 1 — Handoff rules (end-session)

1. Identify the repo(s) actually touched this session. Unsure → ASK the user. Never guess.
2. `Last:` records what happened as citable facts only:
   - commits: hash + subject (from `git log`) — ALL commits since `last_handoff_commit`, not just this conversation turn's work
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
