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
