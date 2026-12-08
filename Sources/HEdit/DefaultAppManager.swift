import AppKit
import UniformTypeIdentifiers

enum DefaultAppManager {
    static let markdownTypes: [UTType] = {
        var types: [UTType] = []
        if let md = UTType("net.daringfireball.markdown") {
            types.append(md)
        }
        if let extMd = UTType(filenameExtension: "md"), !types.contains(extMd) {
            types.append(extMd)
        }
        if let extMarkdown = UTType(filenameExtension: "markdown"), !types.contains(extMarkdown) {
            types.append(extMarkdown)
        }
        return types
    }()

    static let plainTextTypes: [UTType] = [
        .plainText
    ]

    static func setDefault(for types: [UTType], label: String) {
        let appURL = Bundle.main.bundleURL
        guard appURL.pathExtension == "app" else {
            showAlert(
                title: "Install h-edit.app First",
                message: "Run scripts/bundle.sh to install h-edit.app into /Applications, then set it as the default app."
            )
            return
        }

        let group = DispatchGroup()
        var firstError: Error?

        for type in types {
            group.enter()
            NSWorkspace.shared.setDefaultApplication(at: appURL, toOpen: type) { error in
                if let error, firstError == nil {
                    firstError = error
                }
                group.leave()
            }
        }

        group.notify(queue: .main) {
            if let error = firstError {
                showAlert(
                    title: "Could Not Set Default App",
                    message: error.localizedDescription
                )
            } else {
                showAlert(
                    title: "Default App Updated",
                    message: "h-edit is now your default app for \(label) files."
                )
            }
        }
    }

    private static func showAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .informational
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}
