# How h-edit Works

A diagram-first map of the app: `~3.5k` lines of Swift + `~1.45k` lines of bundled web assets.

**Core idea in one line:** an `NSDocument`-based native AppKit shell that keeps one plain `String` as the single source of truth, and projects it into two views — an `NSTextView` editor and an offline `WKWebView` Markdown reader — while a filesystem watcher writes *into* that same `String` when agents rewrite files on disk.

---

## 1. The Stack

```mermaid
flowchart TB
    subgraph native["Native shell — AppKit (Swift 6, macOS 14+)"]
        direction LR
        N1["NSDocument<br/>document model"]
        N2["NSWindowController<br/>+ NSSplitViewController"]
        N3["NSTextView<br/>editor"]
        N4["NSOutlineView<br/>file tree"]
        N5["NSTableView<br/>outline/TOC"]
    end
    subgraph web["Reader — WKWebView (offline, bundled)"]
        direction LR
        W1["marked.min.js<br/>MD → HTML"]
        W2["highlight.min.js<br/>code blocks"]
        W3["mermaid.min.js<br/>+ ELK layout"]
        W4["reader.js / reader.css"]
    end
    native <-->|"evaluateJavaScript ↓<br/>WKScriptMessage ↑"| web
    style native fill:#eef4fb,stroke:#4b6fa2
    style web fill:#fdf2ec,stroke:#b44d2e
```

Zero runtime dependencies, zero network. Everything ships inside the `.app` bundle.

---

## 2. Boot Sequence

```mermaid
sequenceDiagram
    autonumber
    participant OS as macOS / CLI
    participant M as main.swift
    participant DC as DocumentController
    participant AD as AppDelegate
    participant D as Document
    participant W as DocumentWindowController

    OS->>M: launch (args, file paths, or open event)
    M->>DC: instantiate (registers NSDocumentController subclass)
    M->>AD: NSApplication.delegate = AppDelegate
    AD->>AD: buildMainMenu() — all menus built in code, no nibs
    alt args contain --set-default
        AD->>AD: DefaultAppManager.setDefault(markdown) → exit
    else file paths or open urls
        AD->>DC: openDocument(withContentsOf:)
        DC->>DC: reusableUntitledDocument() — close empty "Untitled.md"
        DC->>D: read(from data:) → decodeText()
        D->>W: makeWindowControllers()
        W->>W: build split hierarchy + toolbar
        W->>W: applyMode(initial mode)
        D->>D: restartWatcher() → FileWatcher(url:)
    end
```

Initial mode is **chosen per document**, not per app:

| Document | Initial mode |
| --- | --- |
| Non-Markdown (`.txt`, `.swift`, …) | `editor` |
| Markdown with content / on disk | `reader` |
| New empty Markdown | `split` |

---

## 3. Object Graph & View Hierarchy

```mermaid
flowchart TB
    App["NSApplication"]
    App --> DCtrl["DocumentController<br/>subclass of NSDocumentController"]
    DCtrl --> Doc["HEditDocument<br/>text: String<br/>SINGLE SOURCE OF TRUTH"]
    Doc -->|"owns 1"| Watch["FileWatcher"]
    Doc -->|"makeWindowControllers()"| DWC["DocumentWindowController"]

    DWC --> Root["RootContentViewController<br/>banner + split hosted here"]
    Root --> Banner["externalChangeBanner<br/>height 0 ↔ 36"]
    Root --> Outer["NSSplitViewController (outer)"]

    Outer --> Side["SidebarViewController<br/>min 200 · max 340 · collapsible"]
    Outer --> Inner["NSSplitViewController (inner)"]

    Side --> FT["FileTreeViewController<br/>NSOutlineView"]
    Side --> Ol["OutlineViewController<br/>NSTableView"]

    Inner --> Ed["EditorViewController<br/>NSTextView"]
    Inner --> Rd["ReaderViewController<br/>WKWebView"]

    Toolbar["NSToolbar<br/>Files · Outline · Breadcrumb · Badge · ModeSwitcher"]
    DWC --> Toolbar
    style Doc fill:#fff3cd,stroke:#a67a17,stroke-width:2px
```

The **toolbar** and the **sidebar segments** are two independent controls writing to the same state (`applyMode`, `sidebarItem.isCollapsed`, `sidebarVC.selectTab`).

---

## 4. The Live-Reload Engine (the interesting part)

`FileWatcher.swift` watches **two file descriptors** and compares **stat fingerprints** — this is what makes it survive the atomic-rewrite pattern used by coding agents (`write temp → rename over target`), which breaks naive single-FD watchers.

```mermaid
flowchart LR
    subgraph fds["Watched FDs (kqueue via DispatchSource)"]
        FD1["file FD<br/>.write .extend .attrib .rename .delete"]
        FD2["parent dir FD<br/>.write .rename"]
    end

    FD1 -->|"event"| Rename{"rename /<br/>delete?"}
    Rename -->|"yes"| Kill["cancel file FD"]
    Kill --> Deb
    Rename -->|"no"| Deb
    FD2 --> Deb

    Deb["debounce 120 ms<br/>(reset on each new event)"] --> FP

    FP{"stat fingerprint changed?<br/>inode · size · mtime-ns"}
    FP -->|"no"| Drop["drop (phantom event)"]
    FP -->|"inode differs"| Reopen["re-open file FD<br/>atomic replace"]
    Reopen --> Emit
    FP -->|"yes"| Emit

    Emit["DispatchQueue.main → onChange()"] --> Decide

    Decide{"isDocumentEdited?"}
    Decide -->|"no — clean"| Auto["adopt disk text<br/>Updated badge flashes 2s"]
    Decide -->|"yes — user has<br/>unsaved edits"| Banner2["show banner: Reload or Keep Mine"]
```

### Loop-breaking (anti-feedback)

Every save path opens a **0.6 s suppression window** so the app's own writes don't bounce back as "external changes", and explicitly re-baselines the fingerprint.

```mermaid
flowchart TB
    subgraph outbound["App → disk"]
        S1["user hits ⌘S"] --> S2["Document.data(ofType:) / write(to:)"]
        S2 --> S3["suppressReloadUntil = now + 0.6 s"]
        S3 --> S4["fileWatcher.refreshFingerprint()"]
    end
    subgraph inbound["disk → App"]
        I1["watcher fires"] --> I2{"now > suppressUntil?"}
        I2 -->|"no"| I3["ignore (own write)"]
        I2 -->|"yes"| I4["compare text; reload or banner"]
    end
```

### Two independent reload paths

| Trigger | Method | Behaviour |
| --- | --- | --- |
| Automatic (watcher) | `handleExternalFileChange()` | silent adopt + green badge, preserves scroll |
| Manual (`⌘R`, banner **Reload**) | `forceReloadFromDisk()` | adopt + `changeCount` cleared + badge |

Both end at `DocumentWindowController.applyExternalReload(text:showBadge:)`, which pushes the new string into **both** editor and reader while preserving position.

---

## 5. Scroll Preservation Strategy

Each surface preserves its own notion of "where I was":

```mermaid
flowchart LR
    T["new text from disk<br/>or from debounced edit"] --> E
    T --> R
    subgraph E["EditorViewController.setText(_:preserveScroll:)"]
        E1["save contentView.bounds.origin"]
        E2["save selectedRange"]
        E3["set string → re-apply typing style"]
        E4["clamp selection to new length<br/>scroll(to: savedOrigin)"]
        E1 --> E2 --> E3 --> E4
    end
    subgraph R["reader.js renderMarkdown(preserveScroll)"]
        R1["save window.scrollY"]
        R2["innerHTML rebuild (full replace)"]
        R3["await mermaid jobs<br/>generation guard"]
        R4["window.scrollTo(savedScrollY, instant)"]
        R1 --> R2 --> R3 --> R4
    end
```

Notes that matter for behaviour:
- Reader is **full-replace re-render** (`contentEl.innerHTML = ""` then re-append). Correctness comes from scroll restore + a monotonic `renderGeneration` counter that aborts stale async Mermaid renders.
- The editor never re-reads from disk mid-typing; the preview is the only thing regenerated (debounced **140 ms**).

---

## 6. Bidirectional Sync Loops

```mermaid
flowchart LR
    Disk[("file on disk")]
    Doc["Document.text"]
    Ed["Editor NSTextView"]
    Pre["Reader WKWebView"]
    Ol["Outline table"]

    Ed -->|"textDidChange<br/>(not programmatic)"| Doc
    Doc -->|"updateChangeCount(.changeDone)"| Doc
    Doc -.->|"debounce 140 ms"| Pre
    Doc -.->|"debounce 140 ms"| Ol

    Ol -->|"click heading id h-N"| Pre
    Ol -->|"click → utf16Offset"| Ed
    Pre -->|"scroll → activeHeading<br/>(WKScriptMessage)"| Ol
    Pre -->|"click link → openLink"| Nav["NSDocumentController.openDocument"]
    Ed -->|"debounce 80 ms → temp attributes"| Ed

    Disk <-->|"FileWatcher"| Doc
    style Doc fill:#fff3cd,stroke:#a67a17,stroke-width:2px
```

**Heading identity contract:** `MarkdownHeading.extract()` (Swift) and `assignHeadingIds()` (JS) both walk the document in order and emit `h-0, h-1, h-2…`. That positional ID is the only thing shared between the TOC, the editor offset and the DOM. The Swift extractor is fence-aware so `#` inside code blocks is not a heading.

---

## 7. Editor Highlighting — Non-Destructive by Design

```mermaid
flowchart TB
    A["keystroke"] --> B["debounce 80 ms"]
    B --> C{"isMarkdown?"}
    C -->|"yes"| D["MarkdownHighlighter<br/>· fences → tinted block bg<br/>· hash heading to accent + bold font<br/>· > callout badge<br/>· list markers, bold, links, inline code"]
    C -->|"no"| E["CodeHighlighter<br/>14 language families<br/>+ diff / yaml / json / html / css special cases"]
    D --> F
    E --> F
    F["layoutManager.addTemporaryAttributes"] --> G["Rendered only -- textStorage is never mutated<br/>save stays byte-identical<br/>undo stack stays clean"]
```

Both highlighters first **wipe all temporary attributes** on the full range, then re-apply — so it is stateless, idempotent re-skinning. Guarded by length caps (250 k chars Markdown / 300 k code) to keep large reports responsive.

---

## 8. Reader Internals

```mermaid
flowchart LR
    subgraph swift["Swift side"]
        RV["ReaderViewController"]
        S1["AppResourceSchemeHandler<br/>hedit-app://"]
        S2["LocalFileSchemeHandler<br/>hedit-file://"]
        RV --> S1
        RV --> S2
    end

    subgraph js["reader.js pipeline"]
        P0["marked.parse(gfm)"] --> P1["assignHeadingIds"]
        P1 --> P2["transformCallouts<br/>blockquote NOTE/TIP/WARNING to cards"]
        P2 --> P3["wrapTables / rewriteImages<br/>/ markTaskLists"]
        P3 --> P4["decorateCodeBlocks"]
        P4 --> P5["mermaid jobs (async, cached)"]
    end

    S1 -->|"reader.html + js/css"| A1["hedit-app://reader/reader.html"]
    S2 -->|"local images"| A2["img src rewritten to hedit-file://"]
    RV -->|"window.hedit.render(md, baseDir, preserve)"| js
    js -->|"postMessage {ready, activeHeading, openLink, copy}"| RV
```

Custom URL schemes exist because `file://` access from a `WKWebView` is sandboxed/flaky; `AppResourceSchemeHandler` also hard-guards against path traversal (`fileURL.path.hasPrefix(rootDirectory.path)`).

### Mermaid specifics

```mermaid
flowchart LR
    M["mermaid fence"] --> C{"cache hit?<br/>key theme::source<br/>max 60"}
    C -->|"yes"| Use["reuse SVG"]
    C -->|"no"| E1["mermaid.initialize(theme, Elk.loader)"]
    E1 --> R1["mermaid.render()"]
    R1 -->|"fail"| E2["retry with injected<br/>layout: elk"]
    R1 -->|"ok"| Store
    E2 --> Store["cache + inline card"]
    Store --> UI["zoom − / label / + / Fit / 1:1<br/>copy SVG · copy source<br/>click → pan/zoom lightbox"]

    Dark["prefers-color-scheme change"] --> Clear["clear cache, re-init theme"] --> ReRender["full re-render"]
```

---

## 9. Mode State Machine

```mermaid
stateDiagram-v2
    [*] --> reader
    reader --> split: ⌘E / ⌘2 / segment
    reader --> editor: ⌘3 / segment
    split --> reader: ⌘E / ⌘1
    split --> editor: ⌘3 / segment
    editor --> reader: ⌘E / ⌘1
    editor --> split: ⌘2 / segment

    reader: reader — editor collapsed
    split: split — both, divider at 48%
    editor: editor — reader collapsed
```

`lastEditingMode` remembers whether `⌘E` should return to `split` or `editor`, so toggling reader mode is non-destructive to intent. `⌘E` from `reader` goes to `lastEditingMode`; from anything else it goes to `reader`.

---

## 10. Theming — Two Palettes, One Look

```mermaid
flowchart TB
    subgraph swiftTheme["Swift: Theme.swift"]
        T1["NSColor dynamic provider per appearance<br/>canvas sidebar ink accent + 8 syntax colors"]
        T2["resolvedColor(for:) / resolvedCGColor(for:)<br/>performAsCurrentDrawingAppearance helper"]
        T1 --> T2
    end
    subgraph cssTheme["CSS: reader.css :root"]
        C1["light vars in :root"]
        C2["dark vars in @media (prefers-color-scheme: dark)"]
    end
    subgraph bridge["Bridge points"]
        B1["Theme.fontSize to UserDefaults<br/>then .heditFontSizeChanged<br/>then CSS var base-font-size 11-26px"]
        B2["window.effectiveAppearance KVO<br/>refreshChromeColors / refreshColors"]
    end
    swiftTheme --- bridge
    cssTheme --- bridge
```

The two palettes are **manually kept in sync** (same warm-paper light / warm-dark dark values). Every AppKit controller re-resolves its colors on `effectiveAppearance` KVO and on `viewDidChangeEffectiveAppearance`, since dynamic `NSColor` doesn't auto-repaint layer-backed `backgroundColor`s or temporary text attributes.

---

## 11. Link & Line Routing

Reports generated by agents often contain `file:///path/to/thing.swift#L42`.

```mermaid
flowchart LR
    Click["click in reader"] --> JS["contentEl click handler"]
    JS -->|"hash-only anchor"| SelfJump["scrollIntoView, local jump"]
    JS -->|"other href"| Msg["postMessage openLink"]
    Msg --> Classify{"handleLinkOpen(href)"}
    Classify -->|"http / https / mailto"| Ext["NSWorkspace.open"]
    Classify -->|"file:// · /abs · relative"| Resolve["resolve against doc's baseDirectory"]
    Resolve --> Exists{"file exists?"}
    Exists -->|"no"| Ignore["drop silently"]
    Exists -->|"yes"| Open["open as new tab"]
    Open --> Frag{"fragment looks like L-number?"}
    Frag -->|"yes"| Jump["controller.jumpToLine n<br/>forces editor mode, scrolls to line"]
    Frag -->|"no"| Done["stay in reader"]
```

---

## 12. Build & Install

```mermaid
flowchart LR
    A["swift build -c release"] --> B["dist/h-edit.app<br/>Contents/MacOS/h-edit"]
    A2["generate_icon.swift"] --> C["AppIcon.icns"]
    D["Resources/Info.plist<br/>HEditDocument + UTIs + doc types"] --> B
    E["Sources/HEdit/Resources/web/"] --> B
    B --> F["codesign - (ad-hoc)"]
    F --> G{"--install?"}
    G -->|"yes"| H["/Applications/h-edit.app"]
    H --> I["scripts/hedit → ~/.local/bin (or /usr/local/bin)"]
    I --> J{"--set-default?"}
    J -->|"yes"| K["LSSetDefaultRoleHandler<br/>net.daringfireball.markdown"]

    subgraph dev["Dev convenience: swift run"]
        R1["Theme.webResourcesDirectory():<br/>Bundle.main first,<br/>then Bundle.module fallback"]
    end
```

Two paths to the same `web/` folder keep `swift run` working without bundling.

---

## 13. Timing Table (all the magic numbers)

| Constant | Value | Where | Why |
| --- | --- | --- | --- |
| watcher debounce | 120 ms | `FileWatcher` | coalesce rename+create bursts |
| save suppression | 0.6 s | `Document` | swallow own writes |
| preview/TOC debounce | 140 ms | `DocumentWindowController` | keep typing smooth |
| highlight debounce | 80 ms | `EditorViewController` | cheap re-skin |
| badge dwell | 2.0 s + 0.35 s fade | `flashUpdatedBadge` | "Updated" hint |
| markdown highlight cap | 250 000 chars | `MarkdownHighlighter` | avoid UI freezes |
| code highlight cap | 300 000 chars | `CodeHighlighter` | same |
| mermaid cache | 60 entries | `reader.js` | theme::source keyed |
| split ratio | 48 % | `applyMode(.split)` | editor slightly narrower |
| editor max content width | 860 pt | `updateResponsiveInsets` | editorial measure |
| font size range | 11–26 px, default 16 | `Theme` | persisted in UserDefaults |

---

## 14. Reading the Source

```mermaid
flowchart LR
    Start["main.swift"] --> AD["AppDelegate<br/>menus & launch args"]
    AD --> DC["DocumentController<br/>type resolution"]
    DC --> Doc["Document<br/>text + save/reload policy"]
    Doc --> FW["FileWatcher<br/>2 FDs + fingerprints"]
    Doc --> DWC["DocumentWindowController<br/>mode/state/toolbar owner"]
    DWC --> Ed["EditorViewController<br/>+ 2 highlighters"]
    DWC --> Rd["ReaderViewController<br/>+ 2 scheme handlers"]
    DWC --> Side["SidebarViewController"]
    Side --> FT["FileTreeViewController"]
    Side --> Ol["OutlineViewController"]
    Rd --> Web["Resources/web<br/>reader.js = the reader"]
    classDef hot fill:#fdf2ec,stroke:#b44d2e
    class FW,DWC hot
```

**Where to change what:**

| Want to… | Touch |
| --- | --- |
| Add a keyboard shortcut | `AppDelegate.buildMainMenu()` + the `@objc` handler on `DocumentWindowController` |
| Change reader typography / callouts | `Resources/web/reader.css` |
| Change Markdown→HTML behaviour | `Resources/web/reader.js` (`renderMarkdown`, `decorateCodeBlocks`) |
| Support a new code language | `CodeHighlighter.Language.detect` + keyword set |
| Change which mode a file opens in | `DocumentWindowController.init` (the `currentMode` branch) |
| Change reload-vs-banner policy | `Document.handleExternalFileChange()` |
| Add a sidebar tab | `SidebarViewController` + `SidebarTab` enum |
