import AppKit

enum SidebarTab: Int {
    case files = 0
    case outline = 1
}

final class SidebarViewController: NSViewController {
    let fileTreeVC = FileTreeViewController()
    let outlineVC = OutlineViewController()

    private(set) var activeTab: SidebarTab = .files

    private let switcher = NSSegmentedControl(labels: ["Files", "Outline"], trackingMode: .selectOne, target: nil, action: nil)
    private let contentContainer = NSView()
    private let borderView = NSView()
    private var appearanceObservation: NSKeyValueObservation?

    override func loadView() {
        let container = NSView()
        container.wantsLayer = true
        self.view = container
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupViews()
        selectTab(.files)
        refreshColors()
        appearanceObservation = view.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.refreshColors()
            }
        }
    }

    deinit {
        appearanceObservation?.invalidate()
    }

    private func setupViews() {
        switcher.translatesAutoresizingMaskIntoConstraints = false
        switcher.segmentStyle = .automatic
        switcher.controlSize = .small
        switcher.target = self
        switcher.action = #selector(tabChanged)

        contentContainer.translatesAutoresizingMaskIntoConstraints = false

        borderView.translatesAutoresizingMaskIntoConstraints = false
        borderView.wantsLayer = true

        addChild(fileTreeVC)
        addChild(outlineVC)

        fileTreeVC.view.translatesAutoresizingMaskIntoConstraints = false
        outlineVC.view.translatesAutoresizingMaskIntoConstraints = false

        contentContainer.addSubview(fileTreeVC.view)
        contentContainer.addSubview(outlineVC.view)

        view.addSubview(switcher)
        view.addSubview(contentContainer)
        view.addSubview(borderView)

        NSLayoutConstraint.activate([
            switcher.topAnchor.constraint(equalTo: view.topAnchor, constant: 10),
            switcher.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 10),
            switcher.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -10),

            contentContainer.topAnchor.constraint(equalTo: switcher.bottomAnchor, constant: 4),
            contentContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            contentContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -1),
            contentContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            fileTreeVC.view.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            fileTreeVC.view.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            fileTreeVC.view.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
            fileTreeVC.view.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),

            outlineVC.view.topAnchor.constraint(equalTo: contentContainer.topAnchor),
            outlineVC.view.leadingAnchor.constraint(equalTo: contentContainer.leadingAnchor),
            outlineVC.view.trailingAnchor.constraint(equalTo: contentContainer.trailingAnchor),
            outlineVC.view.bottomAnchor.constraint(equalTo: contentContainer.bottomAnchor),

            borderView.topAnchor.constraint(equalTo: view.topAnchor),
            borderView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            borderView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            borderView.widthAnchor.constraint(equalToConstant: 1)
        ])
    }

    func selectTab(_ tab: SidebarTab) {
        activeTab = tab
        switcher.selectedSegment = tab.rawValue
        fileTreeVC.view.isHidden = (tab != .files)
        outlineVC.view.isHidden = (tab != .outline)
    }

    @objc private func tabChanged() {
        guard let tab = SidebarTab(rawValue: switcher.selectedSegment) else { return }
        selectTab(tab)
    }

    private func refreshColors() {
        let appearance = view.effectiveAppearance
        view.layer?.backgroundColor = Theme.sidebar.resolvedCGColor(for: appearance)
        borderView.layer?.backgroundColor = Theme.border.resolvedCGColor(for: appearance)
    }
}
