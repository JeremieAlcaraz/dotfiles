# tmux watchdog LaunchAgent

`com.j12z.tmux-watchdog` keeps `scripts/tmux-watchdog.sh` running under macOS `launchd`.

## Why it exists

The watchdog is a recovery safety net around tmux crashes. It:

- records tmux server lifecycle events;
- snapshots sessions/windows/clients for forensics;
- captures nearby diagnostics when the tmux server disappears;
- forces a serialized `tmux-resurrect` safe-save roughly every 2 minutes.

This complements `tmux-continuum`, which is configured in `tmux/tmux.conf` to save every 5 minutes.

## Files

- Source plist: `tmux/launchd/com.j12z.tmux-watchdog.plist`
- Installed plist: `~/Library/LaunchAgents/com.j12z.tmux-watchdog.plist`
- Program: `scripts/tmux-watchdog.sh`
- Logs/state: `~/.local/state/tmux-audit/`
- Resurrect saves: `~/.tmux/resurrect/`

Dotbot links the plist into `~/Library/LaunchAgents`; `launchd` still needs the agent to be bootstrapped/reloaded when the plist changes.

The plist sets `LC_CTYPE=UTF-8` so background `tmux` format commands preserve tab delimiters used by tmux-resurrect.

## Manage it

Check status:

```bash
launchctl print gui/$(id -u)/com.j12z.tmux-watchdog
launchctl list | grep com.j12z.tmux-watchdog
ps axww | grep '[t]mux-watchdog'
```

Reload after changing the plist:

```bash
launchctl bootout gui/$(id -u)/com.j12z.tmux-watchdog 2>/dev/null || true
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.j12z.tmux-watchdog.plist
launchctl kickstart -k gui/$(id -u)/com.j12z.tmux-watchdog
```

Stop it temporarily:

```bash
launchctl bootout gui/$(id -u)/com.j12z.tmux-watchdog
```

## Validate saves

```bash
~/.config/tmux/scripts/tmux-persistence-doctor.sh
ls -lt ~/.tmux/resurrect/tmux_resurrect_*.txt | head
```

A healthy save has non-zero `window` and `pane` counts. Files containing only `state_*` or `state\t...` are rejected by `tmux-resurrect-save-safe.sh`, and the `last` / `last-good` pointers are restored to the previous good save.
