import AppKit

final class OutlineViewController: NSViewController, NSTableViewDataSource, NSTableViewDelegate {
    var onSelectHeading: ((MarkdownHeading) -> Void)?

    private var headings: [MarkdownHeading] = []
    private var activeHeadingId: String?

    private let headerLabel = NSTextField(labelWithString: "OUTLINE")
    private let emptyLabel = NSTextField(labelWithString: "No headings")
    private let scrollView = NSScrollView()
    private let tableView = NSTableView()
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
                self?.tableView.reloadData()
            }
        }
    }

    deinit {
        appearanceObservation?.invalidate()
    }

    private func setupViews() {
        headerLabel.translatesAutoresizingMaskIntoConstraints = false
        headerLabel.font = NSFont.systemFont(ofSize: 10.5, weight: .semibold)
        headerLabel.textColor = Theme.mutedInk

        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.font = NSFont.systemFont(ofSize: 12, weight: .regular)
        emptyLabel.textColor = Theme.mutedInk
        emptyLabel.alignment = .center

        let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("HeadingColumn"))
        column.resizingMask = .autoresizingMask
        tableView.addTableColumn(column)
        tableView.headerView = nil
        tableView.backgroundColor = .clear
        tableView.rowHeight = 28
        tableView.intercellSpacing = NSSize(width: 0, height: 2)
        tableView.selectionHighlightStyle = .none
        tableView.focusRingType = .none
        tableView.dataSource = self
        tableView.delegate = self
        tableView.target = self
        tableView.action = #selector(handleRowClick)

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder
        scrollView.hasVerticalScroller = true
        scrollView.autohidesScrollers = true
        scrollView.documentView = tableView

        view.addSubview(headerLabel)
        view.addSubview(scrollView)
        view.addSubview(emptyLabel)

        NSLayoutConstraint.activate([
            headerLabel.topAnchor.constraint(equalTo: view.topAnchor, constant: 10),
            headerLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 14),
            headerLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -14),

            scrollView.topAnchor.constraint(equalTo: headerLabel.bottomAnchor, constant: 6),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 6),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -6),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8),

            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.topAnchor.constraint(equalTo: headerLabel.bottomAnchor, constant: 28)
        ])
    }

    private func refreshColors() {
        let appearance = view.effectiveAppearance
        appearance.performAsCurrentDrawingAppearance {
            view.layer?.backgroundColor = Theme.sidebar.resolvedCGColor(for: appearance)
            headerLabel.textColor = Theme.mutedInk.resolvedColor(for: appearance)
            emptyLabel.textColor = Theme.mutedInk.resolvedColor(for: appearance)
        }
    }

    func update(headings: [MarkdownHeading]) {
        guard headings != self.headings else { return }
        self.headings = headings
        emptyLabel.isHidden = !headings.isEmpty
        tableView.reloadData()
    }

    func setActiveHeading(id: String?) {
        guard activeHeadingId != id else { return }
        activeHeadingId = id
        tableView.reloadData()
    }

    @objc private func handleRowClick() {
        let row = tableView.clickedRow
        guard row >= 0, row < headings.count else { return }
        let heading = headings[row]
        activeHeadingId = heading.id
        tableView.reloadData()
        onSelectHeading?(heading)
    }

    func numberOfRows(in tableView: NSTableView) -> Int {
        headings.count
    }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        let heading = headings[row]
        let isActive = heading.id == activeHeadingId
        let cellId = NSUserInterfaceItemIdentifier("OutlineCell")

        let cell = (tableView.makeView(withIdentifier: cellId, owner: self) as? OutlineCellView)
            ?? OutlineCellView(identifier: cellId)
        cell.configure(heading: heading, isActive: isActive)
        return cell
    }
}

private final class OutlineCellView: NSTableCellView {
    private let label = NSTextField(labelWithString: "")
    private var leadingConstraint: NSLayoutConstraint!

    init(identifier: NSUserInterfaceItemIdentifier) {
        super.init(frame: .zero)
        self.identifier = identifier
        wantsLayer = true
        layer?.cornerRadius = 6

        label.translatesAutoresizingMaskIntoConstraints = false
        label.lineBreakMode = .byTruncatingTail
        label.maximumNumberOfLines = 1
        addSubview(label)

        leadingConstraint = label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10)
        NSLayoutConstraint.activate([
            leadingConstraint,
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            label.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(heading: MarkdownHeading, isActive: Bool) {
        let indent = CGFloat(max(heading.level - 1, 0)) * 12
        leadingConstraint.constant = 10 + indent
        label.stringValue = heading.title

        let weight: NSFont.Weight = heading.level == 1 ? .semibold : (heading.level == 2 ? .medium : .regular)
        let size: CGFloat = heading.level == 1 ? 12.5 : 12
        label.font = NSFont.systemFont(ofSize: size, weight: weight)

        let appearance = effectiveAppearance
        if isActive {
            label.textColor = Theme.accent.resolvedColor(for: appearance)
            layer?.backgroundColor = Theme.accent.withAlphaComponent(0.14).resolvedCGColor(for: appearance)
        } else {
            label.textColor = (heading.level <= 2 ? Theme.ink : Theme.secondaryInk).resolvedColor(for: appearance)
            layer?.backgroundColor = NSColor.clear.cgColor
        }
    }
}
