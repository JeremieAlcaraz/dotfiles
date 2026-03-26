# SketchyBar WM Provider Contract

This folder defines window-manager provider primitives used by shared UI modules
like `items/spaces.lua`.

Current providers:
- `aerospace` (implemented)
- `paperwm` (stub safe)

## Required provider functions

Every provider must expose the following global functions:

- `get_workspaces() -> table<string>`
- `get_current_workspace() -> string|nil`
- `get_monitors() -> table<string>`
- `get_workspaces_on_monitor(monitor) -> table<string>`
- `get_visible_workspace_on_monitor(monitor) -> string|nil`
- `is_workspace_selected(workspace) -> boolean`
- `list_workspace_windows(workspace, callback)`
  - async callback receives an array of app objects
  - app object should expose `app-name` key when available
- `focus_workspace(workspace)`
  - request focus/switch on a workspace

## Rules

- Provider functions must not crash when data is unavailable.
- Stub providers must return safe defaults (empty tables, `nil`, `false`).
- Shared UI code (`items/*`) must call provider functions only and avoid direct WM shell commands.
