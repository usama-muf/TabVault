import Foundation
import AppKit
import GRDB
import Combine
import UniformTypeIdentifiers

class VaultViewModel: ObservableObject {
    @Published var workspaces: [Workspace] = []
    @Published var tabsByWorkspace: [Int64: [Tab]] = [:]
    
    private let database: DatabaseManager
    private var dbPool: DatabasePool { database.dbPool }
    private let safari = SafariAdapter()
    private let brave = BraveAdapter()
    private let chrome = ChromeAdapter()
    
    @Published var lastActiveBrowser: String? = nil
    @Published var highlightedTabId: Int64? = nil
    
    @Published var searchText: String = ""
    
    /// A short note at the bottom of the popover that clears itself.
    @Published private(set) var statusMessage: String = ""
    private var statusResetTask: DispatchWorkItem?
    
    var isSearching: Bool { !searchText.isEmpty }
    
    var filteredWorkspaces: [Workspace] {
        guard isSearching else { return workspaces }
        return workspaces.filter { workspace in
            guard let id = workspace.id else { return false }
            return !visibleTabs(in: id).isEmpty
        }
    }
    
    func liveTabs(in workspaceId: Int64) -> [Tab] {
        visibleTabs(in: workspaceId).filter { !$0.isArchived }
    }
    
    func archivedTabs(in workspaceId: Int64) -> [Tab] {
        visibleTabs(in: workspaceId).filter { $0.isArchived }
    }
    
    private func visibleTabs(in workspaceId: Int64) -> [Tab] {
        let tabs = tabsByWorkspace[workspaceId] ?? []
        return isSearching ? tabs.filter { $0.matches(searchText) } : tabs
    }
    
    init(database: DatabaseManager = .shared) {
        self.database = database
        
        // Check current frontmost app on launch
        if let frontApp = NSWorkspace.shared.frontmostApplication {
            setLastActive(from: frontApp)
        }
        
        // Track app switches so we always know which browser was used right before clicking the menu bar
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] notification in
            if let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication {
                self?.setLastActive(from: app)
            }
        }
        
        fetchData()
    }
    
    private func setLastActive(from app: NSRunningApplication) {
        if app.bundleIdentifier == "com.apple.Safari" {
            lastActiveBrowser = "safari"
        } else if app.bundleIdentifier == "com.brave.Browser" {
            lastActiveBrowser = "brave"
        } else if app.bundleIdentifier == "com.google.Chrome" {
            lastActiveBrowser = "chrome"
        }
    }
    
    func showStatus(_ message: String) {
        statusResetTask?.cancel()
        statusMessage = message
        let task = DispatchWorkItem { [weak self] in self?.statusMessage = "" }
        statusResetTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 4, execute: task)
    }
    
    private func report(_ message: String, _ error: Error) {
        print("\(message): \(error)")
        showStatus(message)
    }
    
    func fetchData() {
        do {
            try dbPool.read { db in
                // Sorted here because SQLite would put every capital letter before the lowercase ones
                let fetchedWorkspaces = try Workspace.fetchAll(db)
                    .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                let allTabs = try Tab.order(Column("sortOrder"), Column("id")).fetchAll(db)
                
                DispatchQueue.main.async {
                    self.workspaces = fetchedWorkspaces
                    self.tabsByWorkspace = Dictionary(grouping: allTabs, by: { $0.workspaceId })
                }
            }
        } catch {
            report("Couldn't load your links", error)
        }
    }
    
    @discardableResult
    func createWorkspace(name: String) -> Bool {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return false }
        do {
            try dbPool.write { db in
                let ws = Workspace(name: name)
                try ws.insert(db)
            }
            fetchData()
            return true
        } catch let error as DatabaseError where error.resultCode == .SQLITE_CONSTRAINT {
            showStatus("You already have a workspace with that name")
        } catch {
            report("Couldn't create the workspace", error)
        }
        return false
    }
    
    func deleteWorkspace(_ workspace: Workspace) {
        guard workspace.id != nil else { return }
        do {
            try dbPool.write { db in
                _ = try workspace.delete(db)
            }
            fetchData()
            showStatus("Workspace deleted")
        } catch {
            report("Couldn't delete the workspace", error)
        }
    }
    
    func renameWorkspace(id: Int64, to newName: String) {
        let newName = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !newName.isEmpty else { return }
        do {
            try database.renameWorkspace(id: id, newName: newName)
            fetchData()
        } catch let error as DatabaseError where error.resultCode == .SQLITE_CONSTRAINT {
            showStatus("You already have a workspace with that name")
        } catch {
            report("Couldn't rename the workspace", error)
        }
    }
    
    func parkActiveTab(workspaceId: Int64) {
        do {
            var activeTab: OpenTab? = nil
            var activeBrowser = ""
            
            // Prioritize the browser the user was literally just looking at
            let preferredBrowser = lastActiveBrowser ?? "safari"
            let checkOrder = [preferredBrowser] + ["safari", "brave", "chrome"].filter { $0 != preferredBrowser }
            
            for browser in checkOrder {
                if browser == "safari", let tab = try? safari.getActiveTab() {
                    activeTab = tab
                    activeBrowser = "safari"
                    break
                } else if browser == "brave", let tab = try? brave.getActiveTab() {
                    activeTab = tab
                    activeBrowser = "brave"
                    break
                } else if browser == "chrome", let tab = try? chrome.getActiveTab() {
                    activeTab = tab
                    activeBrowser = "chrome"
                    break
                }
            }
            
            guard let tab = activeTab else {
                showStatus("No browser tab found to park")
                return
            }
            
            // Duplicate Check
            if let existingTab = tabsByWorkspace[workspaceId]?.first(where: { $0.url == tab.url }) {
                DispatchQueue.main.async {
                    self.highlightedTabId = existingTab.id
                    // Auto-remove highlight after 1.5 seconds
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        if self.highlightedTabId == existingTab.id {
                            self.highlightedTabId = nil
                        }
                    }
                }
                
                // Bring it back to the list if it was resumed or archived
                if existingTab.status == .resumed || existingTab.isArchived {
                    try dbPool.write { db in
                        var updated = existingTab
                        updated.status = .parked
                        if updated.isArchived {
                            updated.isArchived = false
                            updated.sortOrder = try self.nextSortOrder(in: workspaceId, db)
                        }
                        try updated.update(db)
                    }
                    fetchData()
                }
                showStatus("Already parked here")
                
                return // Prevent duplication
            }
            
            try dbPool.write { db in
                let newTab = Tab(workspaceId: workspaceId, url: tab.url, title: tab.title, browser: activeBrowser, sortOrder: try self.nextSortOrder(in: workspaceId, db))
                try newTab.insert(db)
            }
            
            // We no longer close the tab automatically per user request.
            // The user will close it manually.
            
            fetchData()
            showStatus("Tab parked")
        } catch {
            report("Couldn't park the tab", error)
        }
    }
    
    private func nextSortOrder(in workspaceId: Int64, _ db: Database) throws -> Int64 {
        let last = try Int64.fetchOne(db, sql: "SELECT MAX(sortOrder) FROM tab WHERE workspaceId = ?", arguments: [workspaceId])
        return (last ?? 0) + 1
    }
    
    func resumeTab(_ tab: Tab) {
        do {
            if tab.browser == "safari" {
                try safari.openTab(url: tab.url)
            } else if tab.browser == "brave" {
                try brave.openTab(url: tab.url)
            } else {
                try chrome.openTab(url: tab.url)
            }
            
            markResumed(tab)
        } catch {
            report("Couldn't open the link in \(Browser.name(for: tab.browser))", error)
        }
    }
    
    /// Opens the link in another browser once. The browser it was parked from stays the same.
    func openTab(_ tab: Tab, in browser: Browser) {
        browser.open(tab.url) { [weak self] opened in
            if opened {
                self?.markResumed(tab)
            } else {
                self?.showStatus("Couldn't open the link in \(browser.name)")
            }
        }
    }
    
    private func markResumed(_ tab: Tab) {
        change(tab, failure: "Couldn't update the link") { $0.status = .resumed }
    }
    
    /// Applies a change to the link's latest saved version, so an older copy held by the interface can't undo other edits.
    @discardableResult
    private func change(_ tab: Tab, failure: String, _ edit: @escaping (inout Tab) -> Void) -> Bool {
        do {
            try dbPool.write { db in
                guard var latest = try Tab.fetchOne(db, key: tab.id) else { return }
                edit(&latest)
                try latest.update(db)
            }
            fetchData()
            return true
        } catch {
            report(failure, error)
            return false
        }
    }
    
    /// Saves the user's own title. An empty title, or the page's own, goes back to the page title.
    func setTitle(_ newTitle: String, for tab: Tab) {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let custom = trimmed.isEmpty || trimmed == tab.pageTitle ? nil : trimmed
        guard custom != tab.customTitle else { return }
        if change(tab, failure: "Couldn't save the title", { $0.customTitle = custom }) {
            showStatus(custom == nil ? "Back to the page title" : "Title saved")
        }
    }
    
    func archiveTab(_ tab: Tab) {
        if change(tab, failure: "Couldn't archive the link", { $0.isArchived = true }) {
            showStatus("Archived")
        }
    }
    
    /// Puts an archived link back at the bottom of the list.
    func unarchiveTab(_ tab: Tab) {
        do {
            try dbPool.write { db in
                guard var latest = try Tab.fetchOne(db, key: tab.id) else { return }
                latest.isArchived = false
                latest.sortOrder = try self.nextSortOrder(in: latest.workspaceId, db)
                try latest.update(db)
            }
            fetchData()
            showStatus("Back in the list")
        } catch {
            report("Couldn't unarchive the link", error)
        }
    }
    
    /// Moves a link to a position among the workspace's unarchived links.
    func moveTab(_ tab: Tab, to index: Int) {
        guard !isSearching, let all = tabsByWorkspace[tab.workspaceId] else { return }
        var live = all.filter { !$0.isArchived }
        guard let from = live.firstIndex(where: { $0.id == tab.id }) else { return }
        let target = min(max(index, 0), live.count - 1)
        guard target != from else { return }
        live.insert(live.remove(at: from), at: target)
        
        // Show the new order right away so the row doesn't jump back while it saves
        tabsByWorkspace[tab.workspaceId] = live + all.filter { $0.isArchived }
        do {
            try dbPool.write { db in
                for (position, item) in live.enumerated() {
                    try db.execute(sql: "UPDATE tab SET sortOrder = ? WHERE id = ?", arguments: [position + 1, item.id])
                }
            }
        } catch {
            report("Couldn't save the new order", error)
        }
        fetchData()
    }
    
    func resumeWorkspace(_ workspace: Workspace) {
        guard let id = workspace.id else { return }
        for tab in liveTabs(in: id) {
            resumeTab(tab)
        }
    }
    
    func deleteTab(_ tab: Tab) {
        do {
            try dbPool.write { db in
                _ = try tab.delete(db)
            }
            fetchData()
            showStatus("Link deleted")
        } catch {
            report("Couldn't delete the link", error)
        }
    }
    
    func generateMarkdownExport() -> String {
        var markdown = ""
        for workspace in workspaces {
            markdown += "## \(workspace.name)\n"
            if let id = workspace.id, let tabs = tabsByWorkspace[id] {
                for tab in tabs where !tab.isArchived {
                    markdown += "- [\(tab.displayTitle)](\(tab.url))\n"
                }
                let archived = tabs.filter { $0.isArchived }
                if !archived.isEmpty {
                    markdown += "\n### Archived\n"
                    for tab in archived {
                        markdown += "- [\(tab.displayTitle)](\(tab.url))\n"
                    }
                }
            }
            markdown += "\n"
        }
        return markdown
    }
    
    func promptExport() {
        let markdown = generateMarkdownExport()
        
        // Post notification so AppDelegate can handle the export
        NotificationCenter.default.post(
            name: NSNotification.Name("TabVaultExport"),
            object: nil,
            userInfo: ["markdown": markdown]
        )
    }
}
