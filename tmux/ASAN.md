# tmux ASAN crash lab

This lab diagnoses the recurring macOS tmux crash when entering copy-mode:

```text
grid_free_line -> grid_clear_lines -> screen_reinit -> window_copy_clone_screen -> window_copy_init -> window_pane_set_mode -> cmd_copy_mode_exec
```

It uses a separate tmux binary compiled with AddressSanitizer (ASAN) and a separate tmux socket. It does **not** replace or attach to the normal tmux server.

## Binaries

Primary reproducibility binary, matching the production version:

```bash
~/code/_lab/tmux-3.6b-asan/build-asan/tmux -V
# tmux 3.6b
```

A `next-3.7` ASAN build also exists for upstream comparison:

```bash
~/code/_lab/tmux-asan/build-asan/tmux -V
# tmux next-3.7
```

ASAN reports are written to:

```bash
~/.local/state/tmux-asan/asan*
~/.local/state/tmux-asan/asan-realistic*
```

## Realistic lab

Open a separate ASAN server with windows based on recent production copy-mode logs:

```bash
~/.config/tmux/scripts/tmux-asan-realistic-lab.sh --reset
```

By default this opens shells in the same directories as recent suspect panes. To launch `pi` in each suspect directory for a more realistic reproduction:

```bash
~/.config/tmux/scripts/tmux-asan-realistic-lab.sh --reset --with-pi
```

Then use the lab normally and try to reproduce with wheel scroll into copy-mode. If ASAN detects the real bug, inspect:

```bash
ls -lt ~/.local/state/tmux-asan/asan-realistic.*
```

## Replay lab

To replay the current scrollback from a production pane into the ASAN server and repeatedly enter copy-mode:

```bash
TMUX_ASAN_ITERATIONS=30 ~/.config/tmux/scripts/tmux-asan-repro-from-pane.sh work:4.0
```

Useful targets from observed crashes/logs:

```bash
work:2.0  # j12z-content-os-lab
work:3.0  # pkm/content
work:4.0  # book-sprout
work:8.0  # lk-list
```

Replay reports and captured scrollback are saved in:

```bash
~/.local/state/tmux-asan/repro-*.log
~/.local/state/tmux-asan/captures/*.capture
```

Current replay result: copying from captured panes has not reproduced the crash yet. This suggests the bug may depend on live tmux grid state, resize/client state, or ongoing process output rather than capture contents alone.

## Rebuild 3.6b ASAN

```bash
cd ~/code/_lab/tmux-3.6b-asan
cd build-asan
LE=$(brew --prefix libevent)
NC=$(brew --prefix ncurses)
UTF=$(brew --prefix utf8proc)
export PKG_CONFIG_PATH="$LE/lib/pkgconfig:$NC/lib/pkgconfig:$UTF/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
../configure \
  CPPFLAGS="-I$LE/include -I$NC/include -I$UTF/include" \
  LDFLAGS="-L$LE/lib -L$NC/lib -L$UTF/lib -fsanitize=address" \
  CFLAGS="-g3 -O1 -fsanitize=address -fno-omit-frame-pointer -fno-optimize-sibling-calls" \
  --enable-debug --enable-utf8proc
make -j"$(sysctl -n hw.ncpu)"
```
