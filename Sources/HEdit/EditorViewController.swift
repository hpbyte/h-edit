import AppKit

final class EditorialTextView: NSTextView {
    override func insertTab(_ sender: Any?) {
        insertText("  ", replacementRange: selectedRange())
    }

    override func insertBacktab(_ sender: Any?) {
        guard let storage = textStorage else { return }
        let ns = storage.string as NSString
        let lineRange = ns.lineRange(for: selectedRange())
        let line = ns.substring(with: lineRange)
        if line.hasPrefix("  ") {
            let removeRange = NSRange(location: lineRange.location, length: 2)
            if shouldChangeText(in: removeRange, replacementString: "") {
                replaceCharacters(in: removeRange, with: "")
                didChangeText()
            }
        } else if line.hasPrefix("\t") || line.hasPrefix(" ") {
            let removeRange = NSRange(location: lineRange.location, length: 1)
            if shouldChangeText(in: removeRange, replacementString: "") {
                replaceCharacters(in: removeRange, with: "")
                didChangeText()
            }
        }
    }
}

final class EditorViewController: NSViewController, NSTextViewDelegate {
    var onTextChange: ((String) -> Void)?
    var isMarkdown: Bool = true {
        didSet {
            updateResponsiveInsets()
            scheduleHighlight()
        }
    }
    var fileURL: URL? {
        didSet { scheduleHighlight() }
    }

    private let scrollView = NSScrollView()
    let textView = EditorialTextView()
    private let markdownHighlighter = MarkdownHighlighter()
    private let codeHighlighter = CodeHighlighter()
    private var highlightWorkItem: DispatchWorkItem?
    private var isApplyingProgrammaticChange = false
    private var appearanceObservation: NSKeyValueObservation?

    override func loadView() {
        let container = NSView()
        container.wantsLayer = true
        self.view = container
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        configureEditor()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleFontSizeChange),
            name: .heditFontSizeChanged,
            object: nil
        )
        appearanceObservation = view.observe(\.effectiveAppearance, options: [.new]) { [weak self] _, _ in
            DispatchQueue.main.async {
                self?.refreshColors()
            }
        }
    }

    override func viewDidLayout() {
        super.viewDidLayout()
        updateResponsiveInsets()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        appearanceObservation?.invalidate()
    }

    private func configureEditor() {
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.drawsBackground = true
        scrollView.backgroundColor = Theme.canvas
        scrollView.borderType = .noBorder
        scrollView.findBarPosition = .aboveContent

        textView.delegate = self
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.drawsBackground = true
        textView.backgroundColor = Theme.canvas
        textView.textColor = Theme.ink
        textView.insertionPointColor = Theme.accent
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.textContainer?.containerSize = NSSize(width: 0, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.lineFragmentPadding = 0

        applyTypingStyle()

        scrollView.documentView = textView
        view.addSubview(scrollView)

        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
    }

    func setText(_ text: String, preserveScroll: Bool = false) {
        guard textView.string != text else { return }
        let savedOrigin = scrollView.contentView.bounds.origin
        let savedSelection = textView.selectedRange()

        isApplyingProgrammaticChange = true
        textView.string = text
        applyTypingStyle()
        isApplyingProgrammaticChange = false

        if preserveScroll {
            let maxLen = (text as NSString).length
            let clampedLoc = min(savedSelection.location, maxLen)
            textView.setSelectedRange(NSRange(location: clampedLoc, length: 0))
            scrollView.contentView.scroll(to: savedOrigin)
            scrollView.reflectScrolledClipView(scrollView.contentView)
        }

        runHighlightNow()
    }

    func focusEditor() {
        view.window?.makeFirstResponder(textView)
    }

    func scrollToUTF16Offset(_ offset: Int) {
        let len = (textView.string as NSString).length
        let clamped = min(max(offset, 0), len)
        let range = NSRange(location: clamped, length: 0)
        textView.setSelectedRange(range)
        textView.scrollRangeToVisible(range)
    }

    func scrollToLine(_ line: Int) {
        guard line >= 1 else { return }
        let ns = textView.string as NSString
        var currentLine = 1
        var offset = 0
        while offset < ns.length && currentLine < line {
            let r = ns.lineRange(for: NSRange(location: offset, length: 0))
            offset = NSMaxRange(r)
            currentLine += 1
        }
        scrollToUTF16Offset(offset)
    }

    func performFindAction(_ action: NSTextFinder.Action) {
        let item = NSMenuItem()
        item.tag = Int(action.rawValue)
        textView.performFindPanelAction(item)
    }

    func textDidChange(_ notification: Notification) {
        guard !isApplyingProgrammaticChange else { return }
        onTextChange?(textView.string)
        scheduleHighlight()
    }

    @objc private func handleFontSizeChange() {
        applyTypingStyle()
        runHighlightNow()
    }

    private func editorFont() -> NSFont {
        let size = max(Theme.fontSize, 11)
        return NSFont(name: "Menlo-Regular", size: size)
            ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    }

    private func applyTypingStyle() {
        let font = editorFont()
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineHeightMultiple = 1.54

        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: Theme.ink,
            .paragraphStyle: paragraph
        ]
        textView.typingAttributes = attrs
        textView.font = font
        if let storage = textView.textStorage, storage.length > 0 {
            let fullRange = NSRange(location: 0, length: storage.length)
            storage.beginEditing()
            storage.addAttributes(attrs, range: fullRange)
            storage.endEditing()
        }
    }

    private func refreshColors() {
        let appearance = view.effectiveAppearance
        appearance.performAsCurrentDrawingAppearance {
            scrollView.backgroundColor = Theme.canvas.resolvedColor(for: appearance)
            textView.backgroundColor = Theme.canvas.resolvedColor(for: appearance)
            textView.textColor = Theme.ink.resolvedColor(for: appearance)
            textView.insertionPointColor = Theme.accent.resolvedColor(for: appearance)
            applyTypingStyle()
            runHighlightNow()
        }
    }

    private func updateResponsiveInsets() {
        let width = scrollView.bounds.width
        let horizontal: CGFloat
        if isMarkdown {
            let maxContentWidth: CGFloat = 860
            horizontal = max(32, floor((width - maxContentWidth) / 2))
        } else {
            horizontal = 40
        }
        textView.textContainerInset = NSSize(width: horizontal, height: 28)
    }

    private func scheduleHighlight() {
        highlightWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.runHighlightNow()
        }
        highlightWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(80), execute: work)
    }

    private func runHighlightNow() {
        let font = editorFont()
        markdownHighlighter.highlight(textView: textView, isMarkdown: isMarkdown, baseFont: font)
        if !isMarkdown {
            codeHighlighter.highlight(
                textView: textView,
                fileExtension: fileURL?.pathExtension,
                filename: fileURL?.lastPathComponent,
                baseFont: font
            )
        }
    }
}
