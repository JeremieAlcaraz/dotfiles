# Zellij assistant resurrect spike

## Summary

A Zellij equivalent of `tmux-assistant-resurrect` is viable, but it should start as **scripts**, not as a Zellij plugin.

Zellij already persists layouts and can relaunch pane commands, but it does not know assistant-native resume IDs. The missing layer is the same one solved for tmux: detect running assistants, extract their session IDs, and replay the right resume command after Zellij restores or recreates panes.

Recommended MVP:

1. `zellij/scripts/save-assistant-sessions.sh`
   - query Zellij panes/tabs/layout;
   - detect assistant processes by tool/cwd/command;
   - write a sidecar JSON under `~/.config/zellij/assistant-resurrect/`.
2. `zellij/scripts/restore-assistant-sessions.sh`
   - read the sidecar JSON;
   - find matching restored Zellij panes when possible;
   - run assistant resume commands with `zellij run --in-place --close-replaced-pane --cwd ...`;
   - fall back to creating new panes/tabs when a target pane cannot be matched.
3. Add keybindings/manual commands after scripts are stable.
4. Consider a plugin later only as a UI wrapper around the scripts.

## What Zellij already provides

### Session/layout persistence

Zellij exposes:

```bash
zellij action save-session
zellij action dump-layout
```

`dump-layout` can serialize the current layout, tabs, pane commands, cwd, focus state, and suspended command panes. Example observed from a running session:

```kdl
layout {
    cwd "~"
    tab name="Tab #2" focus=true hide_floating_panes=true {
        pane command="pi" cwd="c/dotfiles" focus=true {
            start_suspended true
        }
    }
}
```

This is useful for layout shape, tab names, commands, and cwd, but it is not enough for AI assistants because a plain `pi`, `claude`, `opencode`, or `codex` relaunch creates a new conversation unless we pass the tool's native resume/session arguments.

### Pane and tab inspection

Zellij exposes rich JSON for panes and tabs:

```bash
zellij action list-panes --json --all --state --tab --command
zellij action list-tabs --json --all
```

Useful fields observed in `list-panes`:

```json
{
  "id": 1,
  "is_plugin": false,
  "is_focused": true,
  "is_floating": false,
  "title": "●dotfiles: done",
  "terminal_command": "pi",
  "pane_command": "pi",
  "pane_cwd": "~/dotfiles",
  "tab_id": 1,
  "tab_position": 1,
  "tab_name": "Tab #2"
}
```

This gives enough context to find likely assistant panes. It does **not** expose the OS PID of the pane's shell/foreground command, unlike tmux's `#{pane_pid}`.

### Pane creation/replacement

Zellij can run commands in new panes and replace the current pane:

```bash
zellij run --cwd /path/to/project -- pi --session /path/to/session.jsonl
zellij run --in-place --close-replaced-pane --cwd /path/to/project -- pi --session /path/to/session.jsonl
```

`zellij run` supports `--tab-id`, `--floating`, `--name`, `--cwd`, `--width`, `--height`, `--x`, and `--y`. `--in-place` operates on the currently focused pane, so a restore script can do:

```bash
zellij action focus-pane-id terminal_12
zellij run --in-place --close-replaced-pane --cwd "$cwd" -- "$cmd" ...
```

## Comparison with tmux-assistant-resurrect

| Concern | tmux implementation | Zellij equivalent |
|---|---|---|
| Layout persistence | `tmux-resurrect` | native `save-session` / `dump-layout` |
| Pane enumeration | `tmux list-panes` | `zellij action list-panes --json --all --state --tab --command` |
| Stable pane anchor | tmux pane id + pane pid | Zellij pane id + tab id + geometry + command/cwd/title |
| Process root | `#{pane_pid}` | not exposed by `list-panes`; must infer from process list and cwd/args |
| Command replay | `tmux send-keys` into restored pane | `zellij run --in-place --close-replaced-pane` or new panes |
| Auto hooks | tmux-resurrect hooks | no direct equivalent; use explicit save/restore scripts first |
| UI | tmux keybindings | Zellij keybindings or plugin wrapper later |

## Reusable pieces from tmux-assistant-resurrect

High reuse:

- `detect_tool` from `scripts/lib-detect.sh`.
- POSIX quoting helper.
- Tool-specific session extraction strategies:
  - Claude `SessionStart` hook state file and `--resume` arg fallback.
  - OpenCode `-s` / `--session` arg fallback and SQLite/cwd fallback.
  - Codex session tag fallback and `resume` arg fallback.
  - Pi `--session` arg and newest matching session JSONL fallback.
- Last-good sidecar protection to avoid replacing a rich saved state with a partial one.
- Restore locks and recent-restore markers.

Low/no reuse:

- tmux pane IDs and `tmux send-keys` replay.
- tmux-resurrect hook integration.
- tmux-specific environment import.

## Hard part: mapping Zellij panes to processes

The biggest difference from tmux is that Zellij's pane JSON does not expose an OS PID.

Possible matching strategy for the first version:

1. Read Zellij panes with `pane_command`, `pane_cwd`, tab info, geometry, title.
2. Take a single `ps -eo pid=,ppid=,args=` snapshot.
3. Detect all assistant processes with the existing `detect_tool` logic.
4. For each candidate assistant process, determine cwd:
   - macOS: `lsof -a -p "$pid" -d cwd -Fn` or `pwdx` if available elsewhere;
   - Linux: `/proc/$pid/cwd`.
5. Match assistant processes to Zellij panes by:
   - tool name equals `pane_command`/`terminal_command` or appears in title;
   - cwd equals `pane_cwd`;
   - if multiple matches remain, prefer active/foreground process and newest process.
6. Store ambiguity explicitly rather than guessing silently.

This is less precise than tmux's pane PID. The first MVP should warn on ambiguous matches and skip them unless a tool-native session fallback can disambiguate.

## Metadata schema draft

Save to:

```text
~/.config/zellij/assistant-resurrect/assistant-sessions.json
~/.config/zellij/assistant-resurrect/assistant-sessions.last-good.json
```

Draft shape:

```json
{
  "version": 1,
  "saved_at": "2026-06-19T14:00:00Z",
  "zellij_session": "main",
  "layout_file": "assistant-layout.kdl",
  "sessions": [
    {
      "tool": "pi",
      "session_id": "~/.pi/agent/sessions/dotfiles/abc.jsonl",
      "session_source": "process_args",
      "cwd": "~/dotfiles",
      "pane": {
        "id": 1,
        "is_plugin": false,
        "tab_id": 1,
        "tab_position": 1,
        "tab_name": "Tab #2",
        "title": "●dotfiles: done",
        "is_floating": false,
        "geometry": {
          "x": 0,
          "y": 1,
          "rows": 34,
          "columns": 124
        },
        "command": "pi"
      },
      "process": {
        "pid": 12345,
        "args": "pi --session /path/to/session.jsonl"
      },
      "cli_args": "--model ...",
      "env": {
        "ANTHROPIC_BASE_URL": "..."
      },
      "restore": {
        "mode": "in_place",
        "command": ["pi", "--session", "/Users/.../abc.jsonl"]
      }
    }
  ]
}
```

## Restore commands by tool

These mirror the tmux plugin where possible.

### Claude Code

```bash
cd "$cwd"
claude --resume "$session_id"
```

Preserve relevant flags/environment captured from the original process, for example `ANTHROPIC_BASE_URL` and model flags when detectable.

### OpenCode

```bash
cd "$cwd"
opencode -s "$session_id"
```

Accept both `-s` and `--session` extraction. Keep SQLite/cwd fallback from the tmux implementation.

### Codex CLI

```bash
cd "$cwd"
codex resume "$session_id"
```

Preserve automation flags like `--full-auto` when detected.

### Pi coding agent

```bash
cd "$cwd"
pi --session "$session_id"
```

For Pi, the session ID is usually a JSONL path. Preserve custom `PI_CODING_AGENT_*` environment variables if present.

## Proposed MVP architecture

### Save script

`zellij/scripts/save-assistant-sessions.sh`:

1. Ensure `jq` and `python3` availability.
2. Capture:
   - `zellij action list-panes --json --all --state --tab --command`;
   - `zellij action list-tabs --json --all`;
   - `zellij action dump-layout`.
3. Save the layout to a sidecar KDL file.
4. Build candidate assistant process list from `ps`.
5. Match candidates to panes by tool/cwd/command.
6. Extract session IDs using reused tmux logic.
7. Write JSON atomically.
8. Update last-good only when the new state has a non-zero session count and is not a suspicious downgrade.

### Restore script

`zellij/scripts/restore-assistant-sessions.sh`:

1. Acquire a lock.
2. Read current or last-good sidecar.
3. Optionally call `zellij action save-session` first for safety.
4. For each saved assistant:
   - try to find a currently restored placeholder pane by tab id/name + cwd + command + geometry;
   - if found: `focus-pane-id` then `zellij run --in-place --close-replaced-pane --cwd ... -- <resume command>`;
   - if not found: create a new pane in the saved tab with `zellij run --tab-id ... --cwd ... -- <resume command>`;
   - if tab id does not exist, create a new tab and run there.
5. Mark recently restored panes to avoid duplicate replay.

### User workflow

Initial manual workflow:

```bash
zellij/scripts/save-assistant-sessions.sh
zellij action save-session
# restart / recover
zellij attach --create main
zellij/scripts/restore-assistant-sessions.sh
```

Then add keybindings:

```kdl
bind "S" {
    Run "zellij/scripts/save-assistant-sessions.sh"
}
bind "R" {
    Run "zellij/scripts/restore-assistant-sessions.sh"
}
```

A plugin can come later as a nicer dashboard/status surface, but the process inspection and relaunching should stay in scripts because plugins are sandboxed and not ideal for host process inspection.

## Rejected approaches

### Start with a Zellij plugin

Rejected for MVP. A plugin is good for UI, but this feature needs host process inspection, filesystem access to assistant state files, and robust shell quoting/relaunch logic. Scripts are easier to test and can reuse the existing tmux code.

### Rely only on `zellij action save-session`

Rejected. Native session save can preserve pane layout and command, but it does not preserve assistant-specific resume IDs. Relaunching `claude`, `opencode`, `codex`, or `pi` without resume metadata starts fresh sessions.

### Use only pane command/cwd without process inspection

Rejected as insufficient. It can identify likely assistant panes, but it cannot recover session IDs for all tools. It should be a fallback, not the primary mechanism.

### Perfect pane-to-process mapping in v1

Rejected as too risky. Zellij does not expose pane PIDs in the CLI output, so v1 should detect ambiguity and skip or fall back rather than pretending every pane can be mapped perfectly.

## Risks and open questions

- Zellij pane IDs may not be stable across save/restore. Use them as hints, not sole identifiers.
- Multiple assistant panes in the same cwd can be ambiguous without process PID linkage.
- Native saved layouts may restore commands as `start_suspended`; restore script must decide whether to replace them or create new panes.
- Zellij has no tmux-continuum equivalent in this repo yet; automatic periodic save requires a separate scheduler or keybinding.
- Environment capture must be conservative to avoid leaking secrets into world-readable files. State directory should be `0700`.
- Need to test on macOS and Linux separately because process cwd lookup differs.

## Recommended follow-up issues

1. Build `zellij/scripts/lib-assistant-detect.sh` by extracting reusable pieces from the tmux plugin.
2. Implement `zellij/scripts/save-assistant-sessions.sh` with JSON sidecar + last-good protection.
3. Implement `zellij/scripts/restore-assistant-sessions.sh` with in-place replacement and new-pane fallback.
4. Add Zellij keybindings/docs for manual save/restore.
5. Add tests using fake assistant processes and fixture `list-panes` JSON before attempting full live integration.

## Verdict

Build it, but keep the first version boring: shell scripts, JSON sidecar, explicit manual save/restore, and conservative matching. Once the scripts are reliable, a small Zellij plugin can provide a status/trigger UI if desired.
