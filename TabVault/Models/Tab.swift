import Foundation
import GRDB

enum TabStatus: String, Codable, DatabaseValueConvertible {
    case parked
    case resumed
}

struct Tab: Codable, FetchableRecord, PersistableRecord, Identifiable {
    var id: Int64?
    var workspaceId: Int64
    var url: String
    var title: String
    var browser: String
    var status: TabStatus
    var createdAt: Date
    var lastVisitedAt: Date?
    /// Position inside the workspace, lowest first.
    var sortOrder: Int64
    var isArchived: Bool
    /// The user's own name for the link. The page's title stays in `title`.
    var customTitle: String?

    init(id: Int64? = nil, workspaceId: Int64, url: String, title: String, browser: String, status: TabStatus = .parked, createdAt: Date = Date(), lastVisitedAt: Date? = nil, sortOrder: Int64 = 0, isArchived: Bool = false, customTitle: String? = nil) {
        self.id = id
        self.workspaceId = workspaceId
        self.url = url
        self.title = title
        self.browser = browser
        self.status = status
        self.createdAt = createdAt
        self.lastVisitedAt = lastVisitedAt
        self.sortOrder = sortOrder
        self.isArchived = isArchived
        self.customTitle = customTitle
    }

    var pageTitle: String { title.isEmpty ? url : title }
    var displayTitle: String { customTitle ?? pageTitle }

    /// The site without "www.", or the whole URL when it has no host.
    var site: String {
        guard let host = URLComponents(string: url)?.host, !host.isEmpty else { return url }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    func matches(_ query: String) -> Bool {
        displayTitle.localizedCaseInsensitiveContains(query)
            || title.localizedCaseInsensitiveContains(query)
            || url.localizedCaseInsensitiveContains(query)
    }
}
