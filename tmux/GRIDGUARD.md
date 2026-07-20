# tmux gridguard local build

`gridguard` is a local tmux 3.6a hardening build for recurring macOS grid
allocation crashes. The failures appear while copy mode, history trimming, pane
reflow, or `CSI ED 3` (`ESC[3J`) releases `grid_line.celldata` or
`grid_line.extddata`.

Typical stacks include:

```text
window_copy_clone_screen / grid_clear_history
grid_trim_history
grid_free_line
libmalloc: invalid chunk / double-free
```

## Runtime status

The active wrapper still defaults to the original gridguard build:

```bash
~/.local/opt/tmux-3.6a-gridguard/bin/tmux
```

Gridguard v2 is built separately and is not activated automatically:

```bash
~/.local/opt/tmux-3.6a-gridguard-v2/bin/tmux
```

Verify the running server without changing it:

```bash
ps -p "$(tmux display-message -p '#{pid}')" -o command=
tmux -V
```

## Build gridguard v2

```bash
~/dotfiles/tmux/scripts/build-tmux-gridguard.sh --install-deps
```

After dependencies are installed:

```bash
~/dotfiles/tmux/scripts/build-tmux-gridguard.sh
```

The build script clones tmux `3.6a`, applies:

```bash
~/dotfiles/tmux/patches/tmux-3.6a-gridguard-invalid-free.patch
```

and installs the candidate under the v2 prefix. It never replaces or restarts
the active server.

## What gridguard v2 changes

The original patch called `malloc_zone_from_ptr()` before `free()`. That can
reject pointers outside malloc, but it cannot identify a stale pointer to an
allocation that has already been freed. It can also abort while examining
corrupted allocator metadata.

Gridguard v2 does not use allocator introspection. It:

- tracks every nested grid `celldata` and `extddata` allocation in an RB tree;
- assigns an allocation generation to each live pointer;
- stores the matching generations in `struct grid_line` so they follow line
  moves and copies;
- validates pointer, kind, generation, and live ownership before `free()` or
  `realloc()`;
- quarantines unknown, duplicated, or stale pointers rather than passing them
  to malloc;
- logs `duplicate_free`, `unknown_pointer`, `stale_generation`, and
  `invalid_realloc` evidence;
- clears moved-from history lines after trimming so stale pointer aliases are
  not left in the tail of the line array.

If an invalid realloc is detected, gridguard allocates a clean replacement
buffer instead of reading from the untrusted pointer. This may cause a local
visual defect, but keeps allocator corruption away from the server process.

## Isolated validation

Run the stress suite against the candidate binary:

```bash
TMUX_GRIDGUARD_BIN=~/.local/opt/tmux-3.6a-gridguard-v2/bin/tmux \
  ~/dotfiles/tmux/scripts/test-gridguard-v2.sh
```

A larger run can be requested with:

```bash
TMUX_GRIDGUARD_TEST_ITERATIONS=500 \
TMUX_GRIDGUARD_TEST_LINES=50000 \
TMUX_GRIDGUARD_BIN=~/.local/opt/tmux-3.6a-gridguard-v2/bin/tmux \
  ~/dotfiles/tmux/scripts/test-gridguard-v2.sh
```

The test uses a unique `-L` socket and exercises:

- repeated copy-mode entry, scrolling, and cancellation;
- the exact `ESC[3J` clear-history crash path;
- explicit `clear-history`;
- history at the configured 50,000-line limit;
- repeated window resize and high-volume pane output.

Logs are written under:

```text
~/.local/state/tmux-gridguard-v2/
```

## Performance and limitations

This is not ASAN and does not replace malloc. Registry operations are
`O(log n)` and run only when nested grid buffers are allocated, reallocated, or
released.

The guard prevents stale-pointer and double-free calls that pass through the
grid allocation wrappers. It cannot guarantee recovery from arbitrary writes
directly into unrelated allocator metadata. Quarantined pointers can create a
small leak; the diagnostic counters make those events visible.

## Rollout and rollback

Do not change the active wrapper or restart tmux without explicit approval.
After approval, rollout consists of pointing `scripts/tmux-audit-wrap.sh` at:

```bash
~/.local/opt/tmux-3.6a-gridguard-v2/bin/tmux
```

Rollback remains:

```bash
~/.local/opt/tmux-3.6a-gridguard/bin/tmux
```

or the unpatched local build:

```bash
~/.local/opt/tmux-3.6a/bin/tmux
```
