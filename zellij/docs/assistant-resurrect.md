# Zellij assistant resurrect

Experimental script-first assistant resurrection for Zellij.

This is the Zellij counterpart to `tmux/plugins/tmux-assistant-resurrect`, adapted to Zellij's primitives:

- Zellij provides pane/tab/layout inspection.
- The scripts add assistant-native resume metadata for Claude, OpenCode, Codex, and Pi.
- A future Zellij plugin can be a UI wrapper, but process inspection and session extraction live in host scripts.

## Scripts

```text
zellij/scripts/lib-assistant-detect.sh
zellij/scripts/save-assistant-sessions.sh
zellij/scripts/restore-assistant-sessions.sh
zellij/scripts/run-pi-session.sh
zellij/scripts/test-assistant-detect.sh
```

## Save

For Pi panes, the preferred path is now native: `pi-active-session-publisher` writes `zellij-pane-<id>.json` records from inside the running Pi process whenever `ZELLIJ_PANE_ID` is present. This is more reliable than process/cwd inference and works when you open a tab and type plain `pi`.

`zellij/scripts/run-pi-session.sh` is kept as a fallback/test helper. Normal usage should not need it once the Pi publisher extension is installed.

Inside a running Zellij session:

```bash
zellij/scripts/save-assistant-sessions.sh
zellij action save-session
```

The save script writes:

```text
${XDG_STATE_HOME:-~/.local/state}/zellij/assistant-resurrect/assistant-sessions.json
${XDG_STATE_HOME:-~/.local/state}/zellij/assistant-resurrect/assistant-sessions.last-good.json
${XDG_STATE_HOME:-~/.local/state}/zellij/assistant-resurrect/layout.kdl
```

The state directory is created with `0700` permissions.

## Restore

Preview first:

```bash
zellij/scripts/restore-assistant-sessions.sh --dry-run
```

Then execute:

```bash
zellij/scripts/restore-assistant-sessions.sh
```

Restore behavior:

1. If the saved pane still exists and matches tab/cwd/command, focus it.
2. Run the assistant resume command in place:
   ```bash
   zellij run --in-place --close-replaced-pane --cwd <cwd> -- <assistant resume command>
   ```
3. If the pane is missing but the tab exists, create a new pane in that tab.
4. If the tab is missing, create a new tab.

## Supported resume commands

| Tool | Restore command |
|---|---|
| Claude | `claude --resume <session_id>` |
| OpenCode | `opencode -s <session_id>` |
| Codex | `codex resume <session_id>` |
| Pi | `zsh -lic 'exec pi --session <session_jsonl>'` or `zsh -lic 'exec pi --session-id <session_id>'` |

## Current limitations

Zellij's `list-panes` output does not expose the OS PID of each pane. Because of this, matching a running assistant process to a Zellij pane is less exact than tmux.

For Pi, the save script first reads `zellij-pane-<id>.json` records published by Pi itself from the active-session publisher. It validates pane id, cwd, live pid when present, and non-empty session metadata before trusting the record. If a `sessionFile` is present but missing, it falls back to `sessionId` when available. Only when no valid publisher record exists does it fall back to process/cwd heuristics.

Pi restore commands intentionally run through `zsh -lic 'exec pi ...'` so resurrection uses the same `pi` shell function/config that an interactive Zsh session uses, including the configured Pi harness, extensions, MCP, and skills. When a saved `sessionFile` still exists, restore uses `--session <file>`. When only a bare Pi session id is available, restore uses `--session-id <id>` so fresh/no-turn sessions can be recreated instead of failing a file lookup.

For other tools, and as a Pi fallback, the save script matches using:

- pane command/title;
- pane cwd;
- detected assistant process cwd;
- tool-native session stores.

If multiple process candidates match a pane and no publisher record is available, the script only uses a pane-only fallback for tools with cwd-based session stores. Otherwise it skips the pane and logs the ambiguity.

## Test

```bash
bash -n zellij/scripts/*.sh
zellij/scripts/test-assistant-detect.sh
zellij/scripts/test-assistant-resurrect-fixture.sh
zellij/scripts/save-assistant-sessions.sh
zellij/scripts/restore-assistant-sessions.sh --dry-run
```

Manual validation on 2026-06-21:

- launched 10 test Zellij tabs with user's interactive Zsh Pi function via `zsh -lic 'exec pi'` across projects under `~/c`;
- confirmed 10/10 active Pi panes wrote `zellij-pane-<id>.json` publisher records;
- `save-assistant-sessions.sh` saved 11 Pi sessions total, including the 10 test panes, all sourced from `pi-active-session-publisher`;
- `restore-assistant-sessions.sh --dry-run` emitted 11 in-place restore commands using `zsh -lic 'exec pi --session ...'` and skipped 0 sessions.

