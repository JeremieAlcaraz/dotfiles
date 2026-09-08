# tmux gridguard local builds

`gridguard` provides two reproducible tmux 3.6a hardening builds for recurring
macOS grid allocation crashes seen during copy mode, history trimming, pane
reflow, and `CSI ED 3` (`ESC[3J`).

Typical stacks include:

```text
window_copy_clone_screen / grid_clear_history
grid_trim_history
grid_free_line
libmalloc: invalid chunk / double-free
```

## Canonical inputs

Both variants are rebuilt from immutable, verified inputs in this repository:

```text
tmux upstream commit: cc117b5048f77a4842820f8ebbe3a86e5c077224
v1 patch: tmux/patches/tmux-3.6a-gridguard-v1-malloc-zone.patch
v2 patch: tmux/patches/tmux-3.6a-gridguard-invalid-free.patch
build:    tmux/scripts/build-tmux-gridguard.sh
stress:   tmux/scripts/test-gridguard-v2.sh
```

The build script verifies the source commit and patch SHA-256, strips
non-deterministic debug tables from the installed runtime, normalizes the Mach-O
UUID from the immutable inputs, applies a stable ad-hoc signature identifier,
and refuses installation unless the final binary matches the expected SHA-256.
The unstripped binary remains under the generated source tree for debugging.

Expected arm64 macOS runtime hashes for the recorded toolchain are:

```text
v1  203c62f0738d69332eb3e1bf7634ad599d74c0a9cf5640aa1e4011ffd0558e92
v2  558fecf7c551a00d095dc64ebba5e67395455b89cfc8df6c7efb867ed5279a9f
```

Each installation writes `BUILD-MANIFEST.txt` with the compiler, macOS, Homebrew
dependency versions, source commit, patch digest, and runtime digest. Toolchain
drift therefore fails closed instead of silently replacing the working binary.

## Build both variants

```bash
~/dotfiles/tmux/scripts/build-tmux-gridguard.sh --install-deps --variant all
```

Subsequent rebuilds do not need dependency installation:

```bash
~/dotfiles/tmux/scripts/build-tmux-gridguard.sh --variant all
```

Outputs:

```text
v1 source: ~/.local/src/tmux-3.6a-gridguard-v1-src
v1 binary: ~/.local/opt/tmux-3.6a-gridguard/bin/tmux
v2 source: ~/.local/src/tmux-3.6a-gridguard-src
v2 binary: ~/.local/opt/tmux-3.6a-gridguard-v2/bin/tmux
```

The script never restarts the active tmux server.

## Variant behavior

### v1 — preserved fallback

The original patch calls `malloc_zone_from_ptr()` before freeing nested grid
buffers. It avoids some invalid frees but cannot reliably distinguish a stale
pointer from a currently live allocation at the same address. It is preserved
as a reproducible rollback target.

### v2 — recommended runtime

The v2 patch does not inspect allocator internals. It:

- tracks nested grid `celldata` and `extddata` allocations in an RB tree;
- assigns and validates an allocation generation for each live pointer;
- validates pointer, kind, generation, and ownership before free/realloc;
- quarantines unknown, duplicated, or stale pointers;
- logs duplicate-free, unknown-pointer, stale-generation, and invalid-realloc evidence;
- clears moved-from history lines so stale aliases are not retained.

An invalid realloc receives a clean replacement buffer rather than reading from
an untrusted pointer. This favors server survival over preserving a potentially
corrupted visual line.

## Isolated validation

Validate v1:

```bash
TMUX_GRIDGUARD_BIN=~/.local/opt/tmux-3.6a-gridguard/bin/tmux \
  ~/dotfiles/tmux/scripts/test-gridguard-v2.sh
```

Validate v2:

```bash
TMUX_GRIDGUARD_BIN=~/.local/opt/tmux-3.6a-gridguard-v2/bin/tmux \
  ~/dotfiles/tmux/scripts/test-gridguard-v2.sh
```

The test uses an isolated socket and exercises repeated copy mode, scrolling,
`ESC[3J`, explicit history clearing, large history, resizing, and high-volume
pane output. It does not touch the default server. Logs are stored under:

```text
~/.local/state/tmux-gridguard-v2/
```

## Runtime selection

The command wrapper is:

```text
~/.local/bin/tmux -> ~/dotfiles/scripts/tmux-audit-wrap.sh
```

Its default runtime is v2:

```text
~/.local/opt/tmux-3.6a-gridguard-v2/bin/tmux
```

Override one invocation for rollback or diagnosis:

```bash
TMUX_REAL=~/.local/opt/tmux-3.6a-gridguard/bin/tmux tmux -V
```

Changing the wrapper affects new clients immediately, but an existing server
continues executing the binary with which it started. Activating v2 for the
server therefore requires an intentional save and restart. Never restart the
server without first preserving the session state.

## Rollback

The reproducible v1 fallback is:

```text
~/.local/opt/tmux-3.6a-gridguard/bin/tmux
```

The unpatched local fallback, when present, is:

```text
~/.local/opt/tmux-3.6a/bin/tmux
```

The former orphaned Homebrew worktree at `~/code/tmux-3.6a-gridguard` is not a
runtime dependency. It may be deleted only after v1 and v2 rebuilds, digest
checks, and isolated stress tests all pass from the versioned inputs above.
