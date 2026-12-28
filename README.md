# Omanotes

> Minimalist translucent sticky notes pinned over your [Omarchy](https://omarchy.org/) wallpaper across every workspace.

[![Platform](https://img.shields.io/badge/platform-Omarchy%20Shell%20%2F%20Hyprland-1793D1?style=flat-square)](#install)
[![Stack](https://img.shields.io/badge/stack-Quickshell%20%2B%20QML-41CD52?style=flat-square)](#project-structure)
[![License](https://img.shields.io/badge/license-MIT-blue?style=flat-square)](LICENSE)

Omanotes runs natively inside `omarchy-shell` as a lightweight `service` plugin. Your notes sit on the Wayland `Bottom` layer—right above your wallpaper and beneath all windows—so you see them naturally every time you switch through your workspaces, without cluttering your bar or running an extra daemon.

## Features

- **Pinned to the wallpaper across workspaces** — Renders on `WlrLayer.Bottom` so notes stay visible on every workspace and never interfere with tiled or floating windows.
- **Click-through desktop** — Precise `Region` input masking keeps every pixel outside note cards transparent to pointer events, preserving Omarchy's wallpaper and theme double-clicks.
- **Instant peek overlay (`Super+N`)** — Lifts all sticky notes to `WlrLayer.Overlay` over your active workspace so you can read, edit, move, or add notes from anywhere, then drop them straight back to the wallpaper with `Esc`.
- **Multiple independent sticky notes** — Drag from the header to place anywhere on screen, resize from the bottom-right corner, or collapse to a compact title bar.
- **Theme-native translucency** — Five subtle accent tints derived live from `Commons.Color`, following your active Omarchy theme (dark or light), Hyprland `decoration:rounding`, font family, text scaling, and animation toggles.
- **Safe persistence & undo** — Debounced atomic auto-save to `~/.local/state/omarchy/desktop-notes.json`, plus a 5-second **Undo** (`Ctrl+Z`) banner whenever you delete a non-empty note.
- **Multilingual** — Ships with English (`en`) and Portuguese (`pt`, `pt-BR`) catalogs loaded live via `Commons.Translations`.

## Install

Install and enable directly with the Omarchy plugin manager:

```bash
omarchy plugin add https://github.com/maaure/omanotes.git --enable
```

To update later:

```bash
omarchy plugin update maure.notes
```

To disable or remove:

```bash
omarchy plugin disable maure.notes
omarchy plugin remove maure.notes
```

## Recommended Hyprland Keybindings

Add these bindings to `~/.config/hypr/bindings.lua`:

```lua
o.bind("SUPER + N", "Quick notes", "omarchy-shell maure.notes toggle")
o.bind("SUPER + ALT + N", "New quick note", "omarchy-shell maure.notes add")
```

Reload and verify your Hyprland config:

```bash
hyprctl reload && hyprctl configerrors
```

## Shortcuts & Card Controls

### Keyboard

| Key | Action |
| --- | --- |
| `Super+N` | Lift all notes over the current workspace / pin back to wallpaper |
| `Super+Alt+N` | Lift notes and immediately create & focus a new sticky note |
| `Ctrl+N` | Create a new sticky note (while editing a card or in peek mode) |
| `Ctrl+Z` | Undo deleting the last non-empty note (within 5 seconds) |
| `Enter` | Move focus from the note title straight into the body |
| `Esc` | Unfocus note / exit peek mode back to wallpaper |

### Card Header

- **Color dot** — Cycle through 5 theme-harmonized accent tints (`neutral`, `accent`, `warning`, `urgent`, `muted`).
- **Title click / header drag** — Click the title to rename; drag anywhere on the header to move the note smoothly.
- **`▾` / `▸` (or double-click header)** — Collapse or expand the note body.
- **`+`** — Spawn a new sticky note cleanly beside the current one.
- **`×`** — Delete the note (with instant undo if it contains text).
- **Bottom-right grip** — Drag to resize width and height.

## IPC Commands

Drive Omanotes from scripts, hooks, or custom keybindings via `omarchy-shell`:

```bash
omarchy-shell maure.notes toggle                      # Toggle foreground peek overlay
omarchy-shell maure.notes add                         # Open overlay and create a new note
omarchy-shell maure.notes addText "Title" "Body"      # Create a note programmatically
omarchy-shell maure.notes show                        # Show notes on wallpaper
omarchy-shell maure.notes hide                        # Hide all notes
omarchy-shell maure.notes toggleVisible               # Toggle wallpaper visibility
omarchy-shell maure.notes close                       # Exit peek overlay
```

## Storage

Notes are saved automatically as formatted JSON in:

```text
~/.local/state/omarchy/desktop-notes.json
```

## Project Structure

```text
├── manifest.json        # Omarchy shell plugin manifest (id: maure.notes)
├── Service.qml          # Layer-shell canvas, peek overlay, FileView storage, IPC
├── StickyCard.qml       # Translucent draggable/resizable sticky note component
├── NoteStore.js         # Sanitization, clamping, cascading spawn layout, serialization
└── i18n/
    ├── en.json          # English strings
    ├── pt-BR.json       # Brazilian Portuguese strings
    └── pt.json          # Portuguese strings
```

## Development

Validate the plugin manifest locally:

```bash
omarchy plugin validate .
```

When developing inside `~/.config/omarchy/plugins/maure.notes/`, `omarchy-shell` hot-reloads changes on save (or force a reload with `omarchy-shell shell reloadPlugins`).

## License

[MIT](LICENSE)
