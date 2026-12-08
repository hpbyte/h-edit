import AppKit

final class DocumentController: NSDocumentController {
    override var defaultType: String? {
        "net.daringfireball.markdown"
    }

    override func documentClass(forType typeName: String) -> AnyClass? {
        Document.self
    }

    override func typeForContents(of url: URL) throws -> String {
        if Document.markdownExtensions.contains(url.pathExtension.lowercased()) {
            return "net.daringfireball.markdown"
        }
        return "public.plain-text"
    }

    override func openDocument(
        withContentsOf url: URL,
        display displayDocument: Bool,
        completionHandler: @escaping (NSDocument?, Bool, Error?) -> Void
    ) {
        let untitledToClose = reusableUntitledDocument()
        super.openDocument(withContentsOf: url, display: displayDocument) { document, alreadyOpen, error in
            if document != nil, let untitled = untitledToClose {
                untitled.close()
            }
            completionHandler(document, alreadyOpen, error)
        }
    }

    private func reusableUntitledDocument() -> Document? {
        guard documents.count == 1,
              let only = documents.first as? Document,
              only.fileURL == nil,
              !only.isDocumentEdited,
              only.text.isEmpty else {
            return nil
        }
        return only
    }
}
