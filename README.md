# h-edit

A dead-simple, native macOS text and Markdown editor designed for reading and editing agent-generated reports without bloat.

![h-edit reading a Markdown report in dark mode, with the outline sidebar and an inline Mermaid diagram](docs/screenshot.png)

> [!TIP]
> Markdown files open in **Reader** mode by default. Press `⌘E` anytime to toggle into **Split** or **Editor** mode, or `⌘\` to toggle the table-of-contents outline.

## Highlights

- **100% Native macOS** — Pure Swift & AppKit shell, native window tabs (`⌘T`), instant launch, zero Electron.
- **Inline Mermaid Diagrams** — Bundled offline Mermaid renderer with Light/Dark theme sync, click-to-zoom lightbox, pan/zoom, and one-click SVG/code copy.
- **Live Auto-Reload** — Automatically updates in-place (preserving scroll position) when coding agents edit or atomically rewrite files on disk.
- **Editorial Craft** — Generous reading width, crisp typography, GitHub callout blocks, syntax-highlighted code blocks, local image rendering, and clickable `file://` links.

## Architecture

```mermaid
flowchart LR
    A["Finder / Agent Link / hedit CLI"] --> B["HEditDocument (NSDocument)"]
    B --> C["FileWatcher (File + Dir FDs)"]
    C -->|"Live Auto-Reload"| B
    B --> D["DocumentWindowController"]
    D --> E["OutlineViewController"]
    D --> F["EditorViewController (NSTextView)"]
    D --> G["ReaderViewController (WKWebView)"]
    G --> H["Offline marked + highlight.js + mermaid"]
```

A deeper walkthrough (live-reload engine, render pipeline, sync loops, theming) lives in [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md).

## Build & Install

```bash
./scripts/bundle.sh --install --set-default
```

This builds `dist/h-edit.app`, copies it to `/Applications/h-edit.app`, installs the `hedit` CLI, and registers `h-edit` as the default macOS handler for Markdown files.

You can also register `h-edit` as the default app from inside the menu bar via **h-edit → Set as Default for Markdown…**.

## Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘E` | Toggle Reader / Edit mode |
| `⌘1` / `⌘2` / `⌘3` | Reader / Split / Editor mode |
| `⌘B` | Toggle Directory Viewer |
| `⌘\` | Toggle Outline sidebar |
| `⌘F` | Find in document |
| `⌘R` | Reload from disk |
| `⌘+` / `⌘-` / `⌘0` | Adjust / reset font size |
| `⌘T` / `⇧⌘[` / `⇧⌘]` | New tab / Switch tabs |

## CLI Usage

```bash
hedit report.md
hedit notes.txt plan.md
cat output.md | hedit
hedit --set-default
```
