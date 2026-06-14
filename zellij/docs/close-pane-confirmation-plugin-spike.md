# Zellij close-pane confirmation plugin spike

Issue: `dotfiles-3ak.2`
Date: 2026-06-14
Zellij version inspected: `0.44.3`

## Why a plugin instead of the helper script

The helper-script approach was intentionally removed: it opened a floating command pane, felt non-native, and could not reliably close the pane that was focused before the popup stole focus.

A Zellij plugin is a better fit because plugins are first-class panes. They can render UI through Zellij's plugin renderer, receive key events directly, inspect application state, and close panes through the plugin API.

## Relevant Zellij plugin model

Zellij plugins are WebAssembly/WASI modules. Rust is the officially supported path via the `zellij-tile` crate.

Minimal Rust shape:

```rust
use zellij_tile::prelude::*;

#[derive(Default)]
struct CloseConfirmPlugin;

impl ZellijPlugin for CloseConfirmPlugin {
    fn load(&mut self, _config: BTreeMap<String, String>) {
        // subscribe/request permissions here
    }

    fn update(&mut self, event: Event) -> bool {
        // handle Key, PaneUpdate, PermissionRequestResult, etc.
        true
    }

    fn pipe(&mut self, pipe_message: PipeMessage) -> bool {
        // keybindings can send pipe messages to plugins
        true
    }

    fn render(&mut self, rows: usize, cols: usize) {
        // print ANSI or Zellij UI components to stdout
    }
}

register_plugin!(CloseConfirmPlugin);
```

Build/load pattern from docs:

```bash
cargo build --target wasm32-wasi
zellij action start-or-reload-plugin file:target/wasm32-wasi/debug/<plugin>.wasm
```

Prototype update: this machine has Homebrew `cargo`/`rustc`, and `rustup-init` was available. Rustup was installed without modifying shell PATH, with the `wasm32-wasip1` target. Build scripts should prefer `$HOME/.cargo/bin/cargo` plus `$HOME/.cargo/bin/rustc` because Homebrew `rustc` cannot see rustup-installed WASI targets. New Rust toolchains call the target `wasm32-wasip1`; Zellij docs still show `wasm32-wasi`.

## API capabilities we need

### Render centered confirmation UI

Supported. Plugin `render(rows, cols)` prints ANSI or uses Zellij's built-in UI components. Zellij clears the plugin pane on each render. Built-in components such as `Text`, `Table`, `Ribbon`, and related coordinate helpers can follow the active Zellij theme better than a shell prompt.

### Receive `y` / `n` / `Esc`

Supported. `Event::Key(KeyWithModifier)` is delivered when the plugin pane is focused. No permission is required for key events in the plugin's own pane.

There is also `InterceptedKeyPress`, but it requires the `InterceptInput` permission. For this use case, prefer focusing a small floating plugin pane and handling normal `Key` events; avoid global interception unless the prototype proves it is necessary.

### Read focused pane / track pane identity

Supported with caveats.

- `get_focused_pane_info() -> Result<(usize, PaneId), String>` exists, gated by `ReadApplicationState`.
- `PaneUpdate(PaneManifest)` exists and includes pane focus state, also gated by `ReadApplicationState`.

Important design constraint: if the plugin is launched only after `Ctrl-a x`, it may see itself as focused. To avoid the same focus problem as the helper, the recommended design is to run a small background/controller plugin that tracks the last focused terminal pane from `PaneUpdate`, then shows itself when asked to confirm.

### Close pane by ID

Supported. `close_pane_with_id(pane_id: PaneId)` exists and is gated by `ChangeApplicationState`. There are also specific helpers: `close_terminal_pane(u32)`, `close_plugin_pane(u32)`, and `close_focus()`.

For safety, do **not** use `close_focus()` for this feature. Use the captured `PaneId` and call `close_pane_with_id`.

### Close/hide the plugin after decision

Supported.

- `hide_self()` hides/suppresses the plugin pane while keeping it running.
- `show_self(should_float_if_hidden: bool)` shows it again.
- `close_self()` fully closes the plugin pane.

For a persistent controller plugin, prefer `hide_self()` after confirm/cancel so it can keep tracking pane state.

### Trigger from keybinding

Supported through Zellij pipes.

Docs: plugins can implement `pipe(&mut self, PipeMessage) -> bool`; pipes can originate from CLI, another plugin, or a keybinding. The keybinding should send a named pipe such as `confirm-close-pane` to the plugin, and the plugin should render itself.

CLI equivalent discovered:

```bash
zellij action pipe \
  --plugin file:/absolute/path/to/close-pane-confirm.wasm \
  --name confirm-close-pane \
  --force-launch-plugin \
  --floating-plugin true \
  --plugin-title 'Close pane?' \
  -- ''
```

The exact KDL keybind syntax for `Pipe`/`LaunchOrFocusPlugin` should be validated in the prototype, but the CLI confirms the building blocks exist.

## Recommended architecture

Use a persistent background/controller plugin, not a one-shot helper.

1. Load plugin from repo-managed path, likely `zellij/plugins/close-pane-confirm/target/.../close-pane-confirm.wasm` during development and a stable copied artifact later.
2. On `load`:
   - request `ReadApplicationState` and `ChangeApplicationState`;
   - subscribe to `PaneUpdate` and `PermissionRequestResult`;
   - call `hide_self()` once initialized if loaded visibly.
3. Track the last focused non-plugin pane ID from `PaneUpdate`.
4. Bind `Ctrl-a x` to send a pipe named `confirm-close-pane` to this plugin.
5. On pipe:
   - store the currently tracked target pane ID;
   - show the plugin as a small floating pane;
   - render native-feeling confirmation UI.
6. On key event:
   - `y`/`Y`: call `close_pane_with_id(target_pane_id)`, then `hide_self()` and switch/return to locked mode if needed.
   - `n`/`N`/`Esc`/`Ctrl-c`: cancel and `hide_self()`.

This avoids the helper's focus-race because the plugin tracks focus before opening the confirmation UI.

## Proposed repo layout for prototype

```text
zellij/
  config.kdl
  docs/
    close-pane-confirmation-plugin-spike.md
  plugins/
    close-pane-confirm/
      Cargo.toml
      src/main.rs
      README.md
      justfile or build.sh   # optional; use `justile` only if user asks for just integration
```

Potential build artifact choices:

- Development: reference `target/wasm32-wasi/debug/close-pane-confirm.wasm` directly.
- Stable dotfiles: copy built `.wasm` to `zellij/plugins/close-pane-confirm/close-pane-confirm.wasm` if we want config to work without building on every machine.

## Risks / blockers

1. WASI target is not currently installed through `rustup` because `rustup` is absent on this machine. Prototype needs to decide whether to install/use rustup or rely on another toolchain.
2. Exact keybind KDL for piping to a plugin must be validated. CLI support exists; KDL syntax needs a small test.
3. Permission prompts may appear on first plugin load. The plugin should request only:
   - `ReadApplicationState`
   - `ChangeApplicationState`
4. A background plugin must avoid being intrusive: hidden by default, only visible for confirmation.

## Helper vs plugin comparison

| Dimension | Helper script | Zellij plugin |
| --- | --- | --- |
| UI feel | Floating shell pane, not native | Uses plugin render/UI components and Zellij theme |
| Pane identity | Fragile after popup steals focus | Can track pane state before showing UI |
| Key handling | Terminal read loop | Native `Event::Key` handling |
| Complexity | Low | Medium: Rust/WASM/toolchain |
| Maintainability | Easy but brittle | More files, but correct abstraction |
| Safety | Failed in practice | Can close explicit `PaneId` |

## Recommendation for next issue

Proceed with `dotfiles-3ak.3` as a prototype:

- create a minimal Rust/WASM plugin under `zellij/plugins/close-pane-confirm/`;
- first prove it renders and receives keys;
- then add permissions and pane tracking;
- only after that wire `Ctrl-a x` in `dotfiles-3ak.4`.
