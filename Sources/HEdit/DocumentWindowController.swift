import AppKit

enum ViewMode: Int {
    case reader = 0
    case split = 1
    case editor = 2
}

private final class TitleBreadcrumbView: NSView {
    private let iconView = NSImageView()
    private let nameLabel = NSTextField(labelWithString: "")
    private let folderLabel = NSTextField(labelWithString: "")
    private let stack = NSStackView()
    var onClick: (() -> Void)?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false

        let cfg = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        iconView.image = NSImage(systemSymbolName: "doc.plaintext", accessibilityDescription: nil)?
            .withSymbolConfiguration(cfg)
        iconView.contentTintColor = Theme.secondaryInk
        iconView.setContentHuggingPriority(.required, for: .horizontal)

        nameLabel.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        nameLabel.textColor = Theme.ink
        nameLabel.lineBreakMode = .byTruncatingMiddle
        nameLabel.maximumNumberOfLines = 1
        nameLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        folderLabel.font = NSFont.systemFont(ofSize: 12, weight: .regular)
        folderLabel.textColor = Theme.mutedInk
        folderLabel.lineBreakMode = .byTruncatingTail
        folderLabel.maximumNumberOfLines = 1
        folderLabel.setContentCompressionResistancePriority(.fittingSizeCompression, for: .horizontal)

        stack.orientation = .horizontal
        stack.alignment = .centerY
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.addArrangedSubview(iconView)
        stack.addArrangedSubview(nameLabel)
        stack.addArrangedSubview(folderLabel)

        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            widthAnchor.constraint(lessThanOrEqualToConstant: 460)
        ])

        let click = NSClickGestureRecognizer(target: self, action: #selector(handleClick))
        addGestureRecognizer(click)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(filename: String, folder: String?, isMarkdown: Bool) {
        let symbol = isMarkdown ? "book.pages" : "doc.plaintext"
        let cfg = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        iconView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
            .withSymbolConfiguration(cfg)
        nameLabel.stringValue = filename
        if let folder, !folder.isEmpty {
            folderLabel.stringValue = "—  \(folder)"
            folderLabel.isHidden = false
            toolTip = "Click to browse \(folder) in h-edit"
        } else {
            folderLabel.stringValue = ""
            folderLabel.isHidden = true
            toolTip = nil
        }
        invalidateIntrinsicContentSize()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshColors()
    }

    func refreshColors() {
        let appearance = effectiveAppearance
        iconView.contentTintColor = Theme.secondaryInk.resolvedColor(for: appearance)
        nameLabel.textColor = Theme.ink.resolvedColor(for: appearance)
        folderLabel.textColor = Theme.mutedInk.resolvedColor(for: appearance)
    }

    @objc private func handleClick() {
        onClick?()
    }
}

private final class AppearanceAwareView: NSView {
    var onAppearanceChange: ((NSView) -> Void)?

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        onAppearanceChange?(self)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        onAppearanceChange?(self)
    }
}

private final class RootContentViewController: NSViewController {
    let splitController: NSSplitViewController
    let externalChangeBanner = NSView()
    let bannerLabel = NSTextField(labelWithString: "This file changed on disk.")
    let bannerReloadBtn = NSButton(title: "Reload", target: nil, action: nil)
    let bannerKeepBtn = NSButton(title: "Keep Mine", target: nil, action: nil)
    var bannerHeightConstraint: NSLayoutConstraint!

    init(splitController: NSSplitViewController) {
        self.splitController = splitController
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func loadView() {
        let root = AppearanceAwareView(frame: NSRect(x: 0, y: 0, width: 1120, height: 780))
        root.wantsLayer = true
        root.onAppearanceChange = { [weak self] view in
            guard let self else { return }
            let appearance = view.effectiveAppearance
            view.layer?.backgroundColor = Theme.sidebar.resolvedCGColor(for: appearance)
            view.window?.backgroundColor = Theme.sidebar.resolvedColor(for: appearance)
            self.externalChangeBanner.layer?.backgroundColor = Theme.bannerBackground.resolvedCGColor(for: appearance)
            self.bannerLabel.textColor = Theme.ink.resolvedColor(for: appearance)
        }
        self.view = root
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        addChild(splitController)

        externalChangeBanner.translatesAutoresizingMaskIntoConstraints = false
        externalChangeBanner.wantsLayer = true
        externalChangeBanner.isHidden = true

        bannerLabel.translatesAutoresizingMaskIntoConstraints = false
        bannerLabel.font = NSFont.systemFont(ofSize: 12.5, weight: .medium)

        bannerReloadBtn.translatesAutoresizingMaskIntoConstraints = false
        bannerReloadBtn.bezelStyle = .rounded
        bannerReloadBtn.controlSize = .small

        bannerKeepBtn.translatesAutoresizingMaskIntoConstraints = false
        bannerKeepBtn.bezelStyle = .rounded
        bannerKeepBtn.controlSize = .small

        externalChangeBanner.addSubview(bannerLabel)
        externalChangeBanner.addSubview(bannerReloadBtn)
        externalChangeBanner.addSubview(bannerKeepBtn)

        splitController.view.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(externalChangeBanner)
        view.addSubview(splitController.view)

        bannerHeightConstraint = externalChangeBanner.heightAnchor.constraint(equalToConstant: 0)

        NSLayoutConstraint.activate([
            bannerLabel.leadingAnchor.constraint(equalTo: externalChangeBanner.leadingAnchor, constant: 16),
            bannerLabel.centerYAnchor.constraint(equalTo: externalChangeBanner.centerYAnchor),

            bannerKeepBtn.trailingAnchor.constraint(equalTo: externalChangeBanner.trailingAnchor, constant: -14),
            bannerKeepBtn.centerYAnchor.constraint(equalTo: externalChangeBanner.centerYAnchor),

            bannerReloadBtn.trailingAnchor.constraint(equalTo: bannerKeepBtn.leadingAnchor, constant: -8),
            bannerReloadBtn.centerYAnchor.constraint(equalTo: externalChangeBanner.centerYAnchor),

            externalChangeBanner.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            externalChangeBanner.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            externalChangeBanner.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bannerHeightConstraint,

            splitController.view.topAnchor.constraint(equalTo: externalChangeBanner.bottomAnchor),
            splitController.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            splitController.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            splitController.view.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }
}

final class DocumentWindowController: NSWindowController, NSToolbarDelegate, NSWindowDelegate {
    private static let toolbarFilesId = NSToolbarItem.Identifier("files")
    private static let toolbarOutlineId = NSToolbarItem.Identifier("outline")
    private static let toolbarTitleId = NSToolbarItem.Identifier("docTitle")
    private static let toolbarBadgeId = NSToolbarItem.Identifier("statusBadge")
    private static let toolbarModeId = NSToolbarItem.Identifier("modeSwitch")

    private let splitController = NSSplitViewController()
    private let sidebarVC = SidebarViewController()
    private let contentSplitController = NSSplitViewController()
    private let editorVC = EditorViewController()
    private let readerVC = ReaderViewController()
    private var rootVC: RootContentViewController!

    private var sidebarItem: NSSplitViewItem!
    private var editorItem: NSSplitViewItem!
    private var readerItem: NSSplitViewItem!

    private var outlineVC: OutlineViewController { sidebarVC.outlineVC }
    private var fileTreeVC: FileTreeViewController { sidebarVC.fileTreeVC }

    private let titleView = TitleBreadcrumbView()
    private let updatedBadge = NSTextField(labelWithString: "Updated")
    private let modeControl = NSSegmentedControl(labels: ["Read", "Split", "Edit"], trackingMode: .selectOne, target: nil, action: nil)

    private var currentMode: ViewMode = .reader
    private var lastEditingMode: ViewMode = .split
    private var previewDebounceWorkItem: DispatchWorkItem?
    private var badgeHideWorkItem: DispatchWorkItem?
    private var appearanceObservation: NSKeyValueObservation?

    private var typedDocument: Document? {
        document as? Document
    }

    override var document: AnyObject? {
        didSet {
            updateDocumentMetadata()
        }
    }

    init(document: Document) {
        let initialFrame = NSRect(x: 0, y: 0, width: 1120, height: 780)
        let window = NSWindow(
            contentRect: initialFrame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.minSize = NSSize(width: 600, height: 440)
        window.tabbingMode = .preferred
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.toolbarStyle = .unified
        window.backgroundColor = Theme.canvas

        super.init(window: window)
        window.delegate = self

        setupSplitHierarchy()
        rootVC = RootContentViewController(splitController: splitController)
        window.contentViewController = rootVC

        rootVC.bannerReloadBtn.target = self
        rootVC.bannerReloadBtn.action = #selector(reloadFromDisk(_:))
        rootVC.bannerKeepBtn.target = self
        rootVC.bannerKeepBtn.action = #selector(dismissExternalChangeBanner(_:))

        setupToolbar(for: window)
        bindCallbacks()

        let initialText = document.text
        editorVC.isMarkdown = document.isMarkdown
        editorVC.fileURL = document.fileURL
        editorVC.setText(initialText)

        let headings = document.isMarkdown ? MarkdownHeading.extract(from: initialText) : []
        outlineVC.update(headings: headings)

        if !document.isMarkdown {
            currentMode = .editor
            lastEditingMode = .editor
        } else if document.fileURL == nil && initialText.isEmpty {
            currentMode = .split
            lastEditingMode = .split
        } else {
            currentMode = .reader
            lastEditingMode = .split
        }

        applyMode(currentMode, animated: false)
        sidebarItem.isCollapsed = true
        fileTreeVC.setActiveFile(document.fileURL)

        if document.isMarkdown {
            readerVC.render(markdown: initialText, baseDirectory: document.fileURL?.deletingLastPathComponent(), preserveScroll: false)
        }

        updateDocumentMetadata(for: document)
        window.setContentSize(NSSize(width: 1120, height: 780))
        window.center()

        appearanceObservation = window.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.refreshChromeColors()
            }
        }
        refreshChromeColors()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        appearanceObservation?.invalidate()
    }

    private func setupSplitHierarchy() {
        editorItem = NSSplitViewItem(viewController: editorVC)
        editorItem.minimumThickness = 280
        readerItem = NSSplitViewItem(viewController: readerVC)
        readerItem.minimumThickness = 360

        contentSplitController.splitView.isVertical = true
        contentSplitController.splitView.dividerStyle = .thin
        contentSplitController.addSplitViewItem(editorItem)
        contentSplitController.addSplitViewItem(readerItem)

        sidebarItem = NSSplitViewItem(sidebarWithViewController: sidebarVC)
        sidebarItem.minimumThickness = 200
        sidebarItem.maximumThickness = 340
        sidebarItem.canCollapse = true

        let mainContentItem = NSSplitViewItem(viewController: contentSplitController)
        mainContentItem.minimumThickness = 400

        splitController.splitView.isVertical = true
        splitController.splitView.dividerStyle = .thin
        splitController.addSplitViewItem(sidebarItem)
        splitController.addSplitViewItem(mainContentItem)
    }

    private func setupToolbar(for window: NSWindow) {
        let toolbar = NSToolbar(identifier: "HEditMainToolbar")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        window.toolbar = toolbar

        titleView.onClick = { [weak self] in
            self?.toggleDirectoryViewer(nil)
        }

        updatedBadge.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        updatedBadge.alignment = .center
        updatedBadge.wantsLayer = true
        updatedBadge.layer?.cornerRadius = 10
        updatedBadge.layer?.masksToBounds = true
        updatedBadge.isHidden = true
        updatedBadge.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            updatedBadge.widthAnchor.constraint(greaterThanOrEqualToConstant: 66),
            updatedBadge.heightAnchor.constraint(equalToConstant: 20)
        ])

        modeControl.segmentStyle = .automatic
        modeControl.controlSize = .regular
        modeControl.target = self
        modeControl.action = #selector(modeSegmentedChanged(_:))
    }

    private func bindCallbacks() {
        editorVC.onTextChange = { [weak self] newText in
            guard let self, let doc = self.typedDocument else { return }
            doc.updateTextFromEditor(newText)
            self.schedulePreviewAndOutlineUpdate(text: newText)
        }

        fileTreeVC.onOpenFile = { url in
            NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, _ in }
        }

        outlineVC.onSelectHeading = { [weak self] heading in
            guard let self else { return }
            if self.currentMode == .reader || self.currentMode == .split {
                self.readerVC.scrollToHeading(id: heading.id)
            }
            if self.currentMode == .editor || self.currentMode == .split {
                self.editorVC.scrollToUTF16Offset(heading.utf16Offset)
            }
        }

        readerVC.onActiveHeadingChange = { [weak self] id in
            self?.outlineVC.setActiveHeading(id: id)
        }

        readerVC.onOpenLink = { [weak self] href in
            self?.handleLinkOpen(href)
        }
    }

    private func refreshChromeColors() {
        guard let window else { return }
        let appearance = window.effectiveAppearance
        appearance.performAsCurrentDrawingAppearance {
            window.backgroundColor = Theme.sidebar.resolvedColor(for: appearance)
            rootVC.view.layer?.backgroundColor = Theme.sidebar.resolvedCGColor(for: appearance)
            titleView.refreshColors()
            rootVC.externalChangeBanner.layer?.backgroundColor = Theme.bannerBackground.resolvedCGColor(for: appearance)
            rootVC.bannerLabel.textColor = Theme.ink.resolvedColor(for: appearance)
            updatedBadge.layer?.backgroundColor = Theme.updatedBadgeBackground.resolvedCGColor(for: appearance)
            updatedBadge.textColor = Theme.updatedBadgeInk.resolvedColor(for: appearance)
        }
    }

    func updateDocumentMetadata(for explicitDoc: Document? = nil) {
        guard let doc = explicitDoc ?? typedDocument else { return }
        let name = doc.fileURL?.lastPathComponent ?? doc.displayName ?? "Untitled.md"
        window?.title = name

        let rawFolder = doc.fileURL?.deletingLastPathComponent().lastPathComponent
        let folder: String?
        if let rawFolder, rawFolder.count == 36, rawFolder.contains("-") {
            folder = String(rawFolder.prefix(8))
        } else {
            folder = rawFolder
        }
        titleView.update(filename: name, folder: folder, isMarkdown: doc.isMarkdown)
        editorVC.isMarkdown = doc.isMarkdown
        editorVC.fileURL = doc.fileURL
        fileTreeVC.setActiveFile(doc.fileURL)
    }

    func applyExternalReload(text: String, showBadge: Bool) {
        dismissExternalChangeBanner(nil)
        editorVC.setText(text, preserveScroll: true)
        if typedDocument?.isMarkdown == true || currentMode != .editor {
            outlineVC.update(headings: MarkdownHeading.extract(from: text))
            readerVC.render(
                markdown: text,
                baseDirectory: typedDocument?.fileURL?.deletingLastPathComponent(),
                preserveScroll: true
            )
        }
        if showBadge {
            flashUpdatedBadge()
        }
    }

    func showExternalChangeBanner() {
        rootVC.externalChangeBanner.isHidden = false
        rootVC.bannerHeightConstraint.constant = 36
    }

    @objc private func dismissExternalChangeBanner(_ sender: Any?) {
        rootVC.bannerHeightConstraint.constant = 0
        rootVC.externalChangeBanner.isHidden = true
    }

    private func flashUpdatedBadge() {
        badgeHideWorkItem?.cancel()
        updatedBadge.isHidden = false
        updatedBadge.alphaValue = 1
        let work = DispatchWorkItem { [weak self] in
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.35
                self?.updatedBadge.animator().alphaValue = 0
            } completionHandler: {
                self?.updatedBadge.isHidden = true
            }
        }
        badgeHideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: work)
    }

    private func schedulePreviewAndOutlineUpdate(text: String) {
        previewDebounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            if self.currentMode == .split || self.currentMode == .reader {
                self.readerVC.render(
                    markdown: text,
                    baseDirectory: self.typedDocument?.fileURL?.deletingLastPathComponent(),
                    preserveScroll: true
                )
            }
            if self.typedDocument?.isMarkdown == true {
                self.outlineVC.update(headings: MarkdownHeading.extract(from: text))
            }
        }
        previewDebounceWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(140), execute: work)
    }

    private func applyMode(_ mode: ViewMode, animated: Bool) {
        currentMode = mode
        if mode == .split || mode == .editor {
            lastEditingMode = mode
        }
        modeControl.selectedSegment = mode.rawValue

        switch mode {
        case .reader:
            editorItem.isCollapsed = true
            readerItem.isCollapsed = false
            if let doc = typedDocument {
                readerVC.render(
                    markdown: doc.text,
                    baseDirectory: doc.fileURL?.deletingLastPathComponent(),
                    preserveScroll: true
                )
            }
        case .split:
            editorItem.isCollapsed = false
            readerItem.isCollapsed = false
            if let doc = typedDocument {
                readerVC.render(
                    markdown: doc.text,
                    baseDirectory: doc.fileURL?.deletingLastPathComponent(),
                    preserveScroll: true
                )
            }
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                let total = self.contentSplitController.splitView.bounds.width
                if total > 0 {
                    self.contentSplitController.splitView.setPosition(floor(total * 0.48), ofDividerAt: 0)
                }
                self.editorVC.focusEditor()
            }
        case .editor:
            editorItem.isCollapsed = false
            readerItem.isCollapsed = true
            editorVC.focusEditor()
        }
    }

    private func handleLinkOpen(_ href: String) {
        if href.hasPrefix("http://") || href.hasPrefix("https://") || href.hasPrefix("mailto:") {
            if let url = URL(string: href) {
                NSWorkspace.shared.open(url)
            }
            return
        }

        let parts = href.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)
        let rawTarget = String(parts[0])
        let fragment = parts.count > 1 ? String(parts[1]) : nil

        let targetURL: URL?
        if rawTarget.hasPrefix("file://") {
            targetURL = URL(string: rawTarget)
        } else if rawTarget.hasPrefix("/") {
            targetURL = URL(fileURLWithPath: rawTarget)
        } else if let baseDir = typedDocument?.fileURL?.deletingLastPathComponent() {
            let decoded = rawTarget.removingPercentEncoding ?? rawTarget
            targetURL = baseDir.appendingPathComponent(decoded).standardizedFileURL
        } else {
            targetURL = nil
        }

        guard let url = targetURL, FileManager.default.fileExists(atPath: url.path) else {
            return
        }

        NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { doc, _, _ in
            guard let line = Self.parseLineNumber(from: fragment),
                  let openedDoc = doc as? Document,
                  let controller = openedDoc.documentWindowController else {
                return
            }
            controller.jumpToLine(line)
        }
    }

    func jumpToLine(_ line: Int) {
        if currentMode == .reader {
            applyMode(.editor, animated: false)
        }
        DispatchQueue.main.async { [weak self] in
            self?.editorVC.scrollToLine(line)
        }
    }

    private static func parseLineNumber(from fragment: String?) -> Int? {
        guard let fragment else { return nil }
        let upper = fragment.uppercased()
        guard upper.hasPrefix("L") else { return nil }
        let digits = upper.dropFirst().prefix(while: { $0.isNumber })
        return Int(digits)
    }

    @objc private func modeSegmentedChanged(_ sender: NSSegmentedControl) {
        guard let mode = ViewMode(rawValue: sender.selectedSegment) else { return }
        applyMode(mode, animated: true)
    }

    @objc func toggleEditMode(_ sender: Any?) {
        if currentMode == .reader {
            applyMode(lastEditingMode, animated: true)
        } else {
            applyMode(.reader, animated: true)
        }
    }

    @objc func selectReaderMode(_ sender: Any?) {
        applyMode(.reader, animated: true)
    }

    @objc func selectSplitMode(_ sender: Any?) {
        applyMode(.split, animated: true)
    }

    @objc func selectEditorMode(_ sender: Any?) {
        applyMode(.editor, animated: true)
    }

    @objc func toggleDirectoryViewer(_ sender: Any?) {
        if sidebarItem.isCollapsed {
            sidebarVC.selectTab(.files)
            fileTreeVC.setActiveFile(typedDocument?.fileURL)
            sidebarItem.animator().isCollapsed = false
        } else if sidebarVC.activeTab != .files {
            sidebarVC.selectTab(.files)
            fileTreeVC.setActiveFile(typedDocument?.fileURL)
        } else {
            sidebarItem.animator().isCollapsed = true
        }
    }

    @objc func toggleOutline(_ sender: Any?) {
        if sidebarItem.isCollapsed {
            sidebarVC.selectTab(.outline)
            if let text = typedDocument?.text {
                outlineVC.update(headings: MarkdownHeading.extract(from: text))
            }
            sidebarItem.animator().isCollapsed = false
        } else if sidebarVC.activeTab != .outline {
            sidebarVC.selectTab(.outline)
            if let text = typedDocument?.text {
                outlineVC.update(headings: MarkdownHeading.extract(from: text))
            }
        } else {
            sidebarItem.animator().isCollapsed = true
        }
    }

    @objc func reloadFromDisk(_ sender: Any?) {
        typedDocument?.forceReloadFromDisk()
    }

    @objc func revealInFinder(_ sender: Any?) {
        guard let url = typedDocument?.fileURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    @objc func showFind(_ sender: Any?) {
        if currentMode == .reader {
            readerVC.openFind()
        } else {
            editorVC.performFindAction(.showFindInterface)
        }
    }

    @objc func findNext(_ sender: Any?) {
        if currentMode == .reader {
            readerVC.findNext()
        } else {
            editorVC.performFindAction(.nextMatch)
        }
    }

    @objc func findPrevious(_ sender: Any?) {
        if currentMode == .reader {
            readerVC.findPrevious()
        } else {
            editorVC.performFindAction(.previousMatch)
        }
    }

    @objc func printDocumentView(_ sender: Any?) {
        guard let window else { return }
        if currentMode == .reader || currentMode == .split {
            readerVC.printReader(in: window)
        } else {
            editorVC.textView.printView(sender)
        }
    }

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [
            Self.toolbarFilesId,
            Self.toolbarOutlineId,
            Self.toolbarTitleId,
            .flexibleSpace,
            Self.toolbarBadgeId,
            Self.toolbarModeId
        ]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        switch itemIdentifier {
        case Self.toolbarFilesId:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = "Files"
            item.toolTip = "Toggle Directory Viewer (⌘B)"
            item.isBordered = true
            item.image = NSImage(systemSymbolName: "folder", accessibilityDescription: "Toggle Directory Viewer")
            item.target = self
            item.action = #selector(toggleDirectoryViewer(_:))
            return item

        case Self.toolbarOutlineId:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.label = "Outline"
            item.toolTip = "Toggle Outline (⌘\\)"
            item.isBordered = true
            item.image = NSImage(systemSymbolName: "list.bullet.indent", accessibilityDescription: "Toggle Outline")
            item.target = self
            item.action = #selector(toggleOutline(_:))
            return item

        case Self.toolbarTitleId:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.view = titleView
            return item

        case Self.toolbarBadgeId:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.view = updatedBadge
            return item

        case Self.toolbarModeId:
            let item = NSToolbarItem(itemIdentifier: itemIdentifier)
            item.view = modeControl
            item.toolTip = "Switch Mode (⌘1 Read · ⌘2 Split · ⌘3 Edit)"
            return item

        default:
            return nil
        }
    }
}
