import AppKit

/// A browser that links can be opened in. Parking tabs from a browser also needs a `BrowserAdapter`.
struct Browser: Identifiable, Hashable {
    let id: String
    let name: String
    let bundleIdentifier: String

    // macOS also lists non-browsers (chat apps, editors) as able to open web links, so the menu uses this list instead.
    static let known: [Browser] = [
        Browser(id: "safari", name: "Safari", bundleIdentifier: "com.apple.Safari"),
        Browser(id: "chrome", name: "Chrome", bundleIdentifier: "com.google.Chrome"),
        Browser(id: "brave", name: "Brave", bundleIdentifier: "com.brave.Browser"),
        Browser(id: "edge", name: "Edge", bundleIdentifier: "com.microsoft.edgemac"),
        Browser(id: "firefox", name: "Firefox", bundleIdentifier: "org.mozilla.firefox"),
        Browser(id: "arc", name: "Arc", bundleIdentifier: "company.thebrowser.Browser"),
        Browser(id: "opera", name: "Opera", bundleIdentifier: "com.operasoftware.Opera"),
        Browser(id: "vivaldi", name: "Vivaldi", bundleIdentifier: "com.vivaldi.Vivaldi")
    ]

    static var installed: [Browser] {
        known.filter { $0.applicationURL != nil }
    }

    static func name(for id: String) -> String {
        known.first { $0.id == id }?.name ?? id.capitalized
    }

    private var applicationURL: URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier)
    }

    /// Opens a link in this browser. `completion` runs on the main queue with whether it worked.
    func open(_ link: String, completion: @escaping (Bool) -> Void) {
        guard let applicationURL, let url = URL(string: link) else {
            completion(false)
            return
        }
        NSWorkspace.shared.open([url], withApplicationAt: applicationURL, configuration: NSWorkspace.OpenConfiguration()) { _, error in
            DispatchQueue.main.async { completion(error == nil) }
        }
    }
}
