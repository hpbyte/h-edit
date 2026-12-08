import AppKit

private final class FileTreeNode: NSObject {
    let url: URL
    let name: String
    let isDirectory: Bool
    private var loadedChildren: [FileTreeNode]?

    init(url: URL, isDirectory: Bool) {
        self.url = url.standardizedFileURL
        self.name = url.lastPathComponent
        self.isDirectory = isDirectory
    }

    func children(showHidden: Bool) -> [FileTreeNode] {
        if let loadedChildren {
            return loadedChildren
        }
        guard isDirectory else { return [] }
        let items = Self.loadDirectory(url, showHidden: showHidden)
        loadedChildren = items
        return items
    }

    func invalidateChildren() {
        loadedChildren = nil
    }

    private static let ignoredDirectories: Set<String> = [
        ".git", "node_modules", ".build", ".next", "__pycache__", ".venv", ".DS_Store"
    ]

    static func loadDirectory(_ dirURL: URL, showHidden: Bool) -> [FileTreeNode] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isHiddenKey, .isPackageKey]
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: dirURL,
            includingPropertiesForKeys: keys,
            options: []
        ) else {
            return []
        }

        var nodes: [FileTreeNode] = []
        for itemURL in urls {
            let name = itemURL.lastPathComponent
            if name == ".DS_Store" { continue }
            if !showHidden {
                if name.hasPrefix(".") || ignoredDirectories.contains(name) {
                    continue
                }
            }
            let values = try? itemURL.resourceValues(forKeys: Set(keys))
            let isDir = (values?.isDirectory == true) && (values?.isPackage != true)
            nodes.append(FileTreeNode(url: itemURL, isDirectory: isDir))
        }

        nodes.sort { lhs, rhs in
            if lhs.isDirectory != rhs.isDirectory {
                return lhs.isDirectory
            }
            return lhs.name.localizedStandardCompare(rhs.name) == .orderedAscending
        }
        return nodes
    }
}

final class FileTreeViewController: NSViewController, NSOutlineViewDataSource, NSOutlineViewDelegate {
    var onOpenFile: ((URL) -> Void)?

    private var rootURL: URL?
    private var activeFileURL: URL?
    private var rootNodes: [FileTreeNode] = []
    private var showHiddenFiles = false

    private let headerBar = NSView()
    private let upButton = NSButton()
    private let folderLabel = NSTextField(labelWithString: "No Folder")
    private let refreshButton = NSButton()
    private let emptyLabel = NSTextField(labelWithString: "Unsaved file")
    private let scrollView = NSScrollView()
    private let outlineView = NSOutlineView()
    private var appearanceObservation: NSKeyValueObservation?

    override func loadView() {
        let container = NSView()
        container.wantsLayer = true
        self.view = container
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupViews()
        refreshColors()
        appearanceObservation = view.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.refreshColors()
                self?.outlineView.reloadData()
            }
        }
    }

    deinit {
        appearanceObservation?.invalidate()
    }

    private func setupViews() {
        headerBar.translatesAutoresizingMaskIntoConstraints = false

        let btnCfg = NSImage.SymbolConfiguration(pointSize: 11.5, weight: .medium)
        upButton.translatesAutoresizingMaskIntoConstraints = false
        upButton.isBordered = false
        upButton.image = NSImage(systemSymbolName: "arrow.up", accessibilityDescription: "Parent Folder")?
            .withSymbolConfiguration(btnCfg)
        upButton.toolTip = "Go to Parent Folder"
        upButton.target = self
        upButton.action = #selector(goToParentFolder)

        refreshButton.translatesAutoresizingMaskIntoConstraints = false
        refreshButton.isBordered = false
        refreshButton.image = NSImage(systemSymbolName: "arrow.clockwise", accessibilityDescription: "Refresh")?
            .withSymbolConfiguration(btnCfg)
        refreshButton.toolTip = "Refresh Directory"
        refreshButton.target = self
        refreshButton.action = #selector(refreshTree)

        folderLabel.translatesAutoresizingMaskIntoConstraints = false
        folderLabel.font = NSFont.systemFont(ofSize: 11.5, weight: .semibold)
        folderLabel.lineBreakMode = .byTruncatingMiddle
        folderLabel.maximumNumberOfLines = 1

        headerBar.addSubview(upButton)
        headerBar.addSubview(folderLabel)
        headerBar.addSubview(refreshButton)

        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.font = NSFont.systemFont(ofSize: 12, weight: .regular)
        emptyLabel.alignment = .center

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("FileColumn"))
        column.resizingMask = .autoresizingMask
        outlineView.addTableColumn(column)
        outlineView.outlineTableColumn = column
        outlineView.headerView = nil
        outlineView.backgroundColor = .clear
        outlineView.rowHeight = 26
        outlineView.intercellSpacing = NSSize(width: 0, height: 1)
        outlineView.indentationPerLevel = 14
        outlineView.selectionHighlightStyle = .none
        outlineView.focusRingType = .none
        outlineView.dataSource = self
        outlineView.delegate = self
        outlineView.target = self
        outlineView.action = #selector(handleRowClick)
        outlineView.menu = buildContextMenu()

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.documentView = outlineView

        view.addSubview(headerBar)
        view.addSubview(scrollView)
        view.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            headerBar.topAnchor.constraint(equalTo: view.topAnchor, constant: 6),
            headerBar.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
            headerBar.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),
            headerBar.heightAnchor.constraint(equalToConstant: 24),

            upButton.leadingAnchor.constraint(equalTo: headerBar.leadingAnchor),
            upButton.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            upButton.widthAnchor.constraint(equalToConstant: 22),
            upButton.heightAnchor.constraint(equalToConstant: 22),

            refreshButton.trailingAnchor.constraint(equalTo: headerBar.trailingAnchor),
            refreshButton.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),
            refreshButton.widthAnchor.constraint(equalToConstant: 22),
            refreshButton.heightAnchor.constraint(equalToConstant: 22),

            folderLabel.leadingAnchor.constraint(equalTo: upButton.trailingAnchor, constant: 4),
            folderLabel.trailingAnchor.constraint(equalTo: refreshButton.leadingAnchor, constant: -4),
            folderLabel.centerYAnchor.constraint(equalTo: headerBar.centerYAnchor),

            scrollView.topAnchor.constraint(equalTo: headerBar.bottomAnchor, constant: 4),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 6),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -6),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8),

            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.topAnchor.constraint(equalTo: headerBar.bottomAnchor, constant: 28)
        ])
    }

    private func buildContextMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "Open", action: #selector(contextOpenItem), keyEquivalent: "")
        menu.addItem(withTitle: "Open Folder as Root", action: #selector(contextSetAsRoot), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Reveal in Finder", action: #selector(contextRevealInFinder), keyEquivalent: "")
        menu.addItem(withTitle: "Copy Path", action: #selector(contextCopyPath), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Toggle Hidden Files", action: #selector(toggleHiddenFiles), keyEquivalent: "")
        return menu
    }

    private func refreshColors() {
        let appearance = view.effectiveAppearance
        appearance.performAsCurrentDrawingAppearance {
            view.layer?.backgroundColor = Theme.sidebar.resolvedCGColor(for: appearance)
            folderLabel.textColor = Theme.secondaryInk.resolvedColor(for: appearance)
            upButton.contentTintColor = Theme.secondaryInk.resolvedColor(for: appearance)
            refreshButton.contentTintColor = Theme.secondaryInk.resolvedColor(for: appearance)
            emptyLabel.textColor = Theme.mutedInk.resolvedColor(for: appearance)
        }
    }

    func setActiveFile(_ fileURL: URL?) {
        let standardized = fileURL?.standardizedFileURL
        activeFileURL = standardized

        if let file = standardized {
            let parent = file.deletingLastPathComponent().standardizedFileURL
            if let existingRoot = rootURL, file.path.hasPrefix(existingRoot.path + "/") {
                outlineView.reloadData()
            } else {
                setRootDirectory(parent)
            }
        } else if rootURL == nil {
            folderLabel.stringValue = "No Folder"
            folderLabel.toolTip = nil
            upButton.isEnabled = false
            rootNodes = []
            emptyLabel.isHidden = false
            outlineView.reloadData()
        }
    }

    func setRootDirectory(_ dirURL: URL) {
        let standardized = dirURL.standardizedFileURL
        rootURL = standardized
        let name = standardized.lastPathComponent
        if name.count == 36 && name.contains("-") {
            folderLabel.stringValue = String(name.prefix(8)) + "…"
        } else {
            folderLabel.stringValue = name.isEmpty ? "/" : name
        }
        folderLabel.toolTip = standardized.path
        upButton.isEnabled = standardized.path != "/"
        reloadFromDisk()
    }

    private func reloadFromDisk() {
        guard let rootURL else { return }
        rootNodes = FileTreeNode.loadDirectory(rootURL, showHidden: showHiddenFiles)
        emptyLabel.stringValue = "Empty folder"
        emptyLabel.isHidden = !rootNodes.isEmpty
        outlineView.reloadData()
    }

    @objc private func goToParentFolder() {
        guard let rootURL, rootURL.path != "/" else { return }
        setRootDirectory(rootURL.deletingLastPathComponent())
    }

    @objc private func refreshTree() {
        reloadFromDisk()
    }

    @objc private func toggleHiddenFiles() {
        showHiddenFiles.toggle()
        reloadFromDisk()
    }

    @objc private func handleRowClick() {
        let row = outlineView.clickedRow
        guard row >= 0, let node = outlineView.item(atRow: row) as? FileTreeNode else { return }
        if node.isDirectory {
            if outlineView.isItemExpanded(node) {
                outlineView.collapseItem(node)
            } else {
                outlineView.expandItem(node)
            }
        } else {
            onOpenFile?(node.url)
        }
    }

    private func clickedNode() -> FileTreeNode? {
        let row = outlineView.clickedRow
        guard row >= 0 else { return nil }
        return outlineView.item(atRow: row) as? FileTreeNode
    }

    @objc private func contextOpenItem() {
        guard let node = clickedNode() else { return }
        if node.isDirectory {
            outlineView.expandItem(node)
        } else {
            onOpenFile?(node.url)
        }
    }

    @objc private func contextSetAsRoot() {
        guard let node = clickedNode() else { return }
        if node.isDirectory {
            setRootDirectory(node.url)
        } else {
            setRootDirectory(node.url.deletingLastPathComponent())
        }
    }

    @objc private func contextRevealInFinder() {
        guard let url = clickedNode()?.url ?? rootURL else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    @objc private func contextCopyPath() {
        guard let url = clickedNode()?.url ?? rootURL else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.path, forType: .string)
    }

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        if let node = item as? FileTreeNode {
            return node.children(showHidden: showHiddenFiles).count
        }
        return rootNodes.count
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        (item as? FileTreeNode)?.isDirectory ?? false
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        if let node = item as? FileTreeNode {
            return node.children(showHidden: showHiddenFiles)[index]
        }
        return rootNodes[index]
    }

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let node = item as? FileTreeNode else { return nil }
        let cellId = NSUserInterfaceItemIdentifier("FileTreeCell")
        let cell = (outlineView.makeView(withIdentifier: cellId, owner: self) as? FileTreeCellView)
            ?? FileTreeCellView(identifier: cellId)
        let isActive = activeFileURL == node.url
        cell.configure(node: node, isActive: isActive)
        return cell
    }
}

private final class FileTreeCellView: NSTableCellView {
    private let iconView = NSImageView()
    private let label = NSTextField(labelWithString: "")

    init(identifier: NSUserInterfaceItemIdentifier) {
        super.init(frame: .zero)
        self.identifier = identifier
        wantsLayer = true
        layer?.cornerRadius = 6

        iconView.translatesAutoresizingMaskIntoConstraints = false
        label.translatesAutoresizingMaskIntoConstraints = false
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        label.font = NSFont.systemFont(ofSize: 12.5, weight: .regular)

        addSubview(iconView)
        addSubview(label)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 6),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 15),
            iconView.heightAnchor.constraint(equalToConstant: 15),

            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 6),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -6),
            label.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(node: FileTreeNode, isActive: Bool) {
        label.stringValue = node.name
        label.toolTip = node.url.path

        let cfg = NSImage.SymbolConfiguration(pointSize: 12, weight: .regular)
        let symbolName: String
        let iconTint: NSColor

        if node.isDirectory {
            symbolName = "folder.fill"
            iconTint = Theme.syntaxAttribute
        } else if Document.markdownExtensions.contains(node.url.pathExtension.lowercased()) {
            symbolName = "doc.richtext"
            iconTint = Theme.accent
        } else if Self.codeExtensions.contains(node.url.pathExtension.lowercased()) {
            symbolName = "chevron.left.forwardslash.chevron.right"
            iconTint = Theme.syntaxFunction
        } else {
            symbolName = "doc.plaintext"
            iconTint = Theme.secondaryInk
        }

        iconView.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(cfg)
        iconView.contentTintColor = isActive ? Theme.accent : iconTint

        let appearance = effectiveAppearance
        if isActive {
            label.font = NSFont.systemFont(ofSize: 12.5, weight: .semibold)
            label.textColor = Theme.accent.resolvedColor(for: appearance)
            layer?.backgroundColor = Theme.accent.withAlphaComponent(0.14).resolvedCGColor(for: appearance)
        } else {
            label.font = NSFont.systemFont(ofSize: 12.5, weight: .regular)
            label.textColor = Theme.ink.resolvedColor(for: appearance)
            layer?.backgroundColor = NSColor.clear.cgColor
        }
    }

    private static let codeExtensions: Set<String> = [
        "ts", "tsx", "js", "jsx", "swift", "py", "rs", "go", "json", "yaml", "yml",
        "toml", "sql", "sh", "zsh", "css", "html", "xml", "c", "cpp", "h", "java", "kt"
    ]
}
