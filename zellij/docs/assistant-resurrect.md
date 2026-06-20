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

For new Pi panes that must resurrect even before the first user turn creates a JSONL file, launch Pi through the wrapper:

```bash
zellij action new-tab --name "pi-my-project" --cwd ~/code/my-project -- \
  /path/to/dotfiles/zellij/scripts/run-pi-session.sh
```

The wrapper generates a stable `--session-id`, records it with `ZELLIJ_PANE_ID`, and then execs your configured Pi.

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
| Pi | `pi --session <session_jsonl>` |

## Current limitations

Zellij's `list-panes` output does not expose the OS PID of each pane. Because of this, matching a running assistant process to a Zellij pane is less exact than tmux.

The save script matches using:

- pane command/title;
- pane cwd;
- detected assistant process cwd;
- tool-native session stores.

If multiple process candidates match a pane, the script only uses a pane-only fallback for tools with cwd-based session stores. Otherwise it skips the pane and logs the ambiguity.

For Pi, if the process args do not expose `--session`, the script infers the newest session JSONL matching the pane cwd. This is useful but can be ambiguous when multiple Pi sessions run in the same directory.

## Test

```bash
bash -n zellij/scripts/*.sh
zellij/scripts/test-assistant-detect.sh
zellij/scripts/save-assistant-sessions.sh
zellij/scripts/restore-assistant-sessions.sh --dry-run
```
