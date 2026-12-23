import SwiftUI

struct TabRowView: View {
    static let height: CGFloat = 46

    let tab: Tab
    @ObservedObject var viewModel: VaultViewModel
    let canMoveToTop: Bool
    let isEditing: Bool
    let onEdit: () -> Void
    let onEndEdit: () -> Void
    let onDelete: () -> Void

    @State private var isHovered = false

    var body: some View {
        if isEditing {
            TitleEditor(tab: tab, onSave: { title in
                viewModel.setTitle(title, for: tab)
                onEndEdit()
            }, onCancel: onEndEdit)
        } else {
            row
        }
    }

    private var row: some View {
        HStack(spacing: 8) {
            Text(String(Browser.name(for: tab.browser).prefix(1)))
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Theme.secondary)
                .frame(width: 24, height: 24)
                .background(Theme.fill)
                .cornerRadius(6)
                .help("Parked from \(Browser.name(for: tab.browser))")
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(tab.displayTitle)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Theme.text)
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.secondary)
            }
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .help("\(tab.displayTitle)\n\(tab.url)")

            Button(tab.status == .resumed ? "Re-open" : "Resume") {
                viewModel.resumeTab(tab)
            }
            .buttonStyle(PillButtonStyle())

            MoreMenu(label: "More options for \(tab.displayTitle)") { menuItems }
        }
        .padding(.horizontal, 6)
        .frame(height: Self.height)
        .background(isHighlighted ? Theme.accentTint : isHovered ? Theme.fill.opacity(0.6) : .clear)
        .cornerRadius(8)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
        .contextMenu { menuItems }
        .animation(.easeInOut(duration: 0.3), value: isHighlighted)
    }

    private var isHighlighted: Bool {
        viewModel.highlightedTabId == tab.id
    }

    private var detail: String {
        var parts = [tab.site, Browser.name(for: tab.browser)]
        if tab.status == .resumed { parts.append("opened") }
        return parts.joined(separator: " · ")
    }

    @ViewBuilder
    private var menuItems: some View {
        ForEach(Browser.installed.filter { $0.id != tab.browser }) { browser in
            Button {
                viewModel.openTab(tab, in: browser)
            } label: {
                Label("Open in \(browser.name)", systemImage: "globe")
            }
        }
        Divider()
        Button(action: onEdit) { Label("Edit Title", systemImage: "pencil") }
        if canMoveToTop {
            Button { viewModel.moveTab(tab, to: 0) } label: { Label("Move to Top", systemImage: "arrow.up.to.line") }
        }
        Button { copy(tab.url, "Link copied") } label: { Label("Copy Link", systemImage: "doc.on.doc") }
        Button { copy(tab.displayTitle, "Title copied") } label: { Label("Copy Title", systemImage: "text.quote") }
        Divider()
        if tab.isArchived {
            Button { viewModel.unarchiveTab(tab) } label: { Label("Unarchive", systemImage: "tray.and.arrow.up") }
        } else {
            Button { viewModel.archiveTab(tab) } label: { Label("Archive", systemImage: "archivebox") }
        }
        Button(role: .destructive, action: onDelete) { Label("Delete…", systemImage: "trash") }
    }

    private func copy(_ text: String, _ message: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        viewModel.showStatus(message)
    }
}

private struct TitleEditor: View {
    let tab: Tab
    let onSave: (String) -> Void
    let onCancel: () -> Void

    @State private var draft: String
    @FocusState private var isFocused: Bool

    init(tab: Tab, onSave: @escaping (String) -> Void, onCancel: @escaping () -> Void) {
        self.tab = tab
        self.onSave = onSave
        self.onCancel = onCancel
        _draft = State(initialValue: tab.displayTitle)
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                TextField("Link title", text: $draft)
                    .fieldStyle(border: Theme.accentText)
                    .focused($isFocused)
                    .onSubmit { onSave(draft) }
                Button("Save") { onSave(draft) }
                    .buttonStyle(PillButtonStyle(kind: .accent))
                Button("Cancel", action: onCancel)
                    .buttonStyle(PillButtonStyle())
                    .keyboardShortcut(.cancelAction)
            }
            HStack(spacing: 8) {
                Text("Page title: \(tab.pageTitle)")
                    .foregroundColor(Theme.secondary)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button("Use page title") { onSave(tab.pageTitle) }
                    .buttonStyle(.plain)
                    .foregroundColor(Theme.accentText)
            }
            .font(.system(size: 12))
        }
        .padding(10)
        .background(Theme.accentTint)
        .cornerRadius(8)
        .onAppear { DispatchQueue.main.async { isFocused = true } }
    }
}
