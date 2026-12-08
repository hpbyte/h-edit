import AppKit

enum Theme {
    private static func dynamic(light: NSColor, dark: NSColor) -> NSColor {
        NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        }
    }

    static let canvas = dynamic(
        light: NSColor(srgbRed: 0.973, green: 0.941, blue: 0.898, alpha: 1),
        dark: NSColor(srgbRed: 0.110, green: 0.090, blue: 0.078, alpha: 1)
    )

    static let sidebar = dynamic(
        light: NSColor(srgbRed: 0.945, green: 0.914, blue: 0.875, alpha: 1),
        dark: NSColor(srgbRed: 0.137, green: 0.114, blue: 0.098, alpha: 1)
    )

    static let surface = dynamic(
        light: NSColor(srgbRed: 0.949, green: 0.910, blue: 0.859, alpha: 1),
        dark: NSColor(srgbRed: 0.153, green: 0.125, blue: 0.110, alpha: 1)
    )

    static let border = dynamic(
        light: NSColor(srgbRed: 0.894, green: 0.839, blue: 0.769, alpha: 1),
        dark: NSColor(srgbRed: 0.235, green: 0.192, blue: 0.165, alpha: 1)
    )

    static let ink = dynamic(
        light: NSColor(srgbRed: 0.231, green: 0.180, blue: 0.141, alpha: 1),
        dark: NSColor(srgbRed: 0.941, green: 0.898, blue: 0.847, alpha: 1)
    )

    static let secondaryInk = dynamic(
        light: NSColor(srgbRed: 0.451, green: 0.376, blue: 0.322, alpha: 1),
        dark: NSColor(srgbRed: 0.722, green: 0.651, blue: 0.592, alpha: 1)
    )

    static let mutedInk = dynamic(
        light: NSColor(srgbRed: 0.612, green: 0.533, blue: 0.475, alpha: 1),
        dark: NSColor(srgbRed: 0.525, green: 0.463, blue: 0.416, alpha: 1)
    )

    static let accent = dynamic(
        light: NSColor(srgbRed: 0.706, green: 0.302, blue: 0.180, alpha: 1),
        dark: NSColor(srgbRed: 0.851, green: 0.467, blue: 0.341, alpha: 1)
    )

    static let codeInk = dynamic(
        light: NSColor(srgbRed: 0.282, green: 0.224, blue: 0.176, alpha: 1),
        dark: NSColor(srgbRed: 0.933, green: 0.882, blue: 0.824, alpha: 1)
    )

    static let codeBlockBackground = dynamic(
        light: NSColor(srgbRed: 0.945, green: 0.890, blue: 0.824, alpha: 1),
        dark: NSColor(srgbRed: 0.165, green: 0.133, blue: 0.114, alpha: 1)
    )

    static let bannerBackground = dynamic(
        light: NSColor(srgbRed: 0.933, green: 0.835, blue: 0.714, alpha: 1),
        dark: NSColor(srgbRed: 0.251, green: 0.184, blue: 0.125, alpha: 1)
    )

    static let updatedBadgeBackground = dynamic(
        light: NSColor(srgbRed: 0.898, green: 0.929, blue: 0.847, alpha: 1),
        dark: NSColor(srgbRed: 0.165, green: 0.235, blue: 0.145, alpha: 1)
    )

    static let updatedBadgeInk = dynamic(
        light: NSColor(srgbRed: 0.322, green: 0.463, blue: 0.173, alpha: 1),
        dark: NSColor(srgbRed: 0.620, green: 0.796, blue: 0.427, alpha: 1)
    )

    static let syntaxKeyword = dynamic(
        light: NSColor(srgbRed: 0.580, green: 0.349, blue: 0.494, alpha: 1),
        dark: NSColor(srgbRed: 0.780, green: 0.557, blue: 0.698, alpha: 1)
    )

    static let syntaxString = dynamic(
        light: NSColor(srgbRed: 0.400, green: 0.545, blue: 0.235, alpha: 1),
        dark: NSColor(srgbRed: 0.576, green: 0.722, blue: 0.400, alpha: 1)
    )

    static let syntaxNumber = dynamic(
        light: NSColor(srgbRed: 0.706, green: 0.302, blue: 0.180, alpha: 1),
        dark: NSColor(srgbRed: 0.878, green: 0.537, blue: 0.424, alpha: 1)
    )

    static let syntaxComment = dynamic(
        light: NSColor(srgbRed: 0.588, green: 0.514, blue: 0.451, alpha: 1),
        dark: NSColor(srgbRed: 0.525, green: 0.463, blue: 0.416, alpha: 1)
    )

    static let syntaxFunction = dynamic(
        light: NSColor(srgbRed: 0.294, green: 0.435, blue: 0.635, alpha: 1),
        dark: NSColor(srgbRed: 0.486, green: 0.647, blue: 0.863, alpha: 1)
    )

    static let syntaxAttribute = dynamic(
        light: NSColor(srgbRed: 0.651, green: 0.478, blue: 0.090, alpha: 1),
        dark: NSColor(srgbRed: 0.859, green: 0.678, blue: 0.294, alpha: 1)
    )

    static let syntaxType = dynamic(
        light: NSColor(srgbRed: 0.263, green: 0.525, blue: 0.439, alpha: 1),
        dark: NSColor(srgbRed: 0.427, green: 0.729, blue: 0.627, alpha: 1)
    )

    static let fontSizeKey = "HEditFontSizeV4"
    static let defaultFontSize: CGFloat = 16
    static let minFontSize: CGFloat = 11
    static let maxFontSize: CGFloat = 26

    static var fontSize: CGFloat {
        get {
            let stored = UserDefaults.standard.double(forKey: fontSizeKey)
            return stored > 0 ? CGFloat(stored) : defaultFontSize
        }
        set {
            let clamped = min(max(newValue, minFontSize), maxFontSize)
            UserDefaults.standard.set(Double(clamped), forKey: fontSizeKey)
            NotificationCenter.default.post(name: .heditFontSizeChanged, object: nil)
        }
    }

    static func webResourcesDirectory() -> URL? {
        if let appWeb = Bundle.main.resourceURL?.appendingPathComponent("web"),
           FileManager.default.fileExists(atPath: appWeb.appendingPathComponent("reader.html").path) {
            return appWeb
        }
        if let moduleWeb = Bundle.module.resourceURL?.appendingPathComponent("web"),
           FileManager.default.fileExists(atPath: moduleWeb.appendingPathComponent("reader.html").path) {
            return moduleWeb
        }
        return nil
    }
}

extension Notification.Name {
    static let heditFontSizeChanged = Notification.Name("HEditFontSizeChanged")
}

extension NSColor {
    func resolvedCGColor(for appearance: NSAppearance) -> CGColor {
        var result = cgColor
        appearance.performAsCurrentDrawingAppearance {
            result = self.cgColor
        }
        return result
    }

    func resolvedColor(for appearance: NSAppearance) -> NSColor {
        var result = self
        appearance.performAsCurrentDrawingAppearance {
            if let resolved = NSColor(cgColor: self.cgColor) {
                result = resolved
            }
        }
        return result
    }
}
