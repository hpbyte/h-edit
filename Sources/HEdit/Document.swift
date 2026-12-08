import AppKit
import UniformTypeIdentifiers

@objc(HEditDocument)
final class Document: NSDocument {
    static let markdownExtensions: Set<String> = [
        "md", "markdown", "mdown", "mkd", "mkdn", "mdx"
    ]

    var text: String = ""
    private var fileWatcher: FileWatcher?
    private var suppressReloadUntil: Date = .distantPast

    var documentWindowController: DocumentWindowController? {
        windowControllers.first as? DocumentWindowController
    }

    var isMarkdown: Bool {
        guard let url = fileURL else { return true }
        return Self.markdownExtensions.contains(url.pathExtension.lowercased())
    }

    override class var autosavesInPlace: Bool { false }

    override var fileURL: URL? {
        didSet {
            if fileURL != oldValue {
                restartWatcher()
                documentWindowController?.updateDocumentMetadata()
            }
        }
    }

    override func makeWindowControllers() {
        let controller = DocumentWindowController(document: self)
        addWindowController(controller)
        restartWatcher()
    }

    override func data(ofType typeName: String) throws -> Data {
        suppressReloadUntil = Date().addingTimeInterval(0.6)
        return Data(text.utf8)
    }

    override func write(to url: URL, ofType typeName: String) throws {
        suppressReloadUntil = Date().addingTimeInterval(0.6)
        try super.write(to: url, ofType: typeName)
        fileWatcher?.refreshFingerprint()
    }

    override func read(from data: Data, ofType typeName: String) throws {
        if let decoded = Self.decodeText(from: data) {
            text = decoded
        } else {
            throw NSError(
                domain: NSCocoaErrorDomain,
                code: NSFileReadInapplicableStringEncodingError,
                userInfo: [
                    NSLocalizedDescriptionKey: "This file does not appear to be readable text."
                ]
            )
        }
    }

    override func defaultDraftName() -> String {
        "Untitled.md"
    }

    override func close() {
        fileWatcher?.stop()
        fileWatcher = nil
        super.close()
    }

    func updateTextFromEditor(_ newText: String) {
        guard newText != text else { return }
        text = newText
        updateChangeCount(.changeDone)
    }

    func forceReloadFromDisk() {
        guard let url = fileURL,
              let data = try? Data(contentsOf: url),
              let decoded = Self.decodeText(from: data) else {
            return
        }
        text = decoded
        if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
           let modDate = attrs[.modificationDate] as? Date {
            fileModificationDate = modDate
        }
        updateChangeCount(.changeCleared)
        fileWatcher?.refreshFingerprint()
        documentWindowController?.applyExternalReload(text: decoded, showBadge: true)
    }

    private func restartWatcher() {
        fileWatcher?.stop()
        fileWatcher = nil
        guard let url = fileURL else { return }
        fileWatcher = FileWatcher(url: url) { [weak self] in
            self?.handleExternalFileChange()
        }
    }

    private func handleExternalFileChange() {
        guard Date() > suppressReloadUntil else { return }
        guard let url = fileURL,
              let data = try? Data(contentsOf: url),
              let decoded = Self.decodeText(from: data) else {
            return
        }

        guard decoded != text else {
            if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
               let modDate = attrs[.modificationDate] as? Date {
                fileModificationDate = modDate
            }
            return
        }

        if isDocumentEdited {
            documentWindowController?.showExternalChangeBanner()
        } else {
            text = decoded
            if let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
               let modDate = attrs[.modificationDate] as? Date {
                fileModificationDate = modDate
            }
            documentWindowController?.applyExternalReload(text: decoded, showBadge: true)
        }
    }

    static func decodeText(from data: Data) -> String? {
        if let utf8 = String(data: data, encoding: .utf8) {
            return utf8
        }
        if let utf16 = String(data: data, encoding: .utf16) {
            return utf16
        }
        let sampleCount = min(data.count, 4096)
        if sampleCount > 0 && data.prefix(sampleCount).contains(0) {
            return nil
        }
        if let latin1 = String(data: data, encoding: .isoLatin1) {
            return latin1
        }
        return String(data: data, encoding: .macOSRoman)
    }
}
