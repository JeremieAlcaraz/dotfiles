# tmux gridguard local build

`gridguard` is the local tmux build used to avoid the recurring macOS copy-mode crash:

```text
cmd_copy_mode_exec
window_copy_init
window_copy_clone_screen
screen_reinit / grid_clear_lines
grid_free_line
libmalloc: POINTER_BEING_FREED_WAS_NOT_ALLOCATED
```

## Active binary

The tmux wrapper defaults to:

```bash
~/.local/opt/tmux-3.6a-gridguard/bin/tmux
```

Verify the running server:

```bash
ps -p "$(tmux display-message -p '#{pid}')" -o command=
tmux -V
```

Expected command contains:

```text
~/.local/opt/tmux-3.6a-gridguard/bin/tmux
```

## Rebuild

```bash
~/dotfiles/tmux/scripts/build-tmux-gridguard.sh --install-deps
```

After the first successful dependency install, later rebuilds can use:

```bash
~/dotfiles/tmux/scripts/build-tmux-gridguard.sh
```

The script rebuilds tmux `3.6a`, applies:

```bash
~/dotfiles/tmux/patches/tmux-3.6a-gridguard-invalid-free.patch
```

and installs:

```bash
~/.local/opt/tmux-3.6a-gridguard/bin/tmux
```

It does **not** touch the running tmux server. Restart tmux manually when ready.

## What the patch does

On macOS only, before freeing grid line `celldata` or `extddata`, it checks:

```c
malloc_zone_from_ptr(ptr)
```

If macOS says the pointer does not belong to any malloc zone, the patch skips `free(ptr)`, sets the field to `NULL`, and lets tmux continue.

This is a local guard, not a root-cause fix. It trades a tiny leak of already-corrupt pointers for avoiding a full tmux server abort.

## Performance notes

This is **not ASAN**. There is no sanitizer and no allocator replacement.

Cost is limited to `malloc_zone_from_ptr()` calls when tmux frees non-null grid line buffers. That can happen during copy-mode, resizing, history trimming, and pane cleanup, but it is much lighter than ASAN. If performance ever feels worse, rollback is easy.

## Rollback / A-B test

For one command:

```bash
TMUX_REAL=~/.local/opt/tmux-3.6a/bin/tmux tmux -V
```

For daily rollback, edit `scripts/tmux-audit-wrap.sh` and set:

```bash
REAL_TMUX="${TMUX_REAL:-$HOME/.local/opt/tmux-3.6a/bin/tmux}"
```
