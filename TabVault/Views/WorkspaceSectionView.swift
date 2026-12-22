import SwiftUI

struct WorkspaceSectionView: View {
    static let headerHeight: CGFloat = 30

    let workspace: Workspace
    let workspaceId: Int64
    @ObservedObject var viewModel: VaultViewModel
    @Binding var isExpanded: Bool
    @Binding var editingTabId: Int64?
    let onDelete: (PendingDeletion) -> Void

    @State private var showsArchive = false
    @State private var isHeaderHovered = false
    @State private var isRenaming = false
    @State private var newName = ""
    @FocusState private var isNameFocused: Bool

    // A search opens every section, so matches are never hidden
    private var isOpen: Bool { isExpanded || viewModel.isSearching }
    private var isArchiveOpen: Bool { showsArchive || viewModel.isSearching }

    var body: some View {
        let live = viewModel.liveTabs(in: workspaceId)
        let archived = viewModel.archivedTabs(in: workspaceId)

        VStack(alignment: .leading, spacing: 0) {
            if isRenaming {
                renameField
            } else {
                header(count: live.count)
            }
            if isOpen {
                if live.isEmpty && archived.isEmpty {
                    Text("Park a browser tab to keep it here.")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.secondary)
                        .padding(.leading, 24)
                        .padding(.vertical, 8)
                }
                ReorderableTabList(
                    tabs: live,
                    canReorder: live.count > 1 && !viewModel.isSearching && editingTabId == nil,
                    onMove: { viewModel.moveTab($0, to: $1) }
                ) { tab, index in
                    row(tab, canMoveToTop: index > 0 && !viewModel.isSearching)
                }
                if !archived.isEmpty {
                    archiveHeader(count: archived.count)
                    if isArchiveOpen {
                        ForEach(archived) { tab in
                            row(tab, canMoveToTop: false).padding(.leading, 18)
                        }
                    }
                }
            }
        }
        .padding(.top, 1)
        .padding(.bottom, isOpen ? 10 : 1)
    }

    private func row(_ tab: Tab, canMoveToTop: Bool) -> some View {
        TabRowView(
            tab: tab,
            viewModel: viewModel,
            canMoveToTop: canMoveToTop,
            isEditing: editingTabId != nil && editingTabId == tab.id,
            onEdit: { editingTabId = tab.id },
            onEndEdit: { editingTabId = nil },
            onDelete: { onDelete(.tab(tab, workspaceName: workspace.name)) }
        )
    }

    private func header(count: Int) -> some View {
        HStack(spacing: 6) {
            Button {
                isExpanded.toggle()
            } label: {
                HStack(spacing: 6) {
                    chevron(isOpen)
                    Text(workspace.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Theme.text)
                        .lineLimit(1)
                    Text("\(count)")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.secondary)
                    Spacer(minLength: 0)
                }
                .frame(height: Self.headerHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(workspace.name), \(count) links")
            .accessibilityValue(isOpen ? "Expanded" : "Collapsed")

            if isOpen {
                if count > 0 {
                    Button("Resume all") { viewModel.resumeWorkspace(workspace) }
                        .buttonStyle(PillButtonStyle())
                }
                Button("Park this tab") { viewModel.parkActiveTab(workspaceId: workspaceId) }
                    .buttonStyle(PillButtonStyle(kind: .accent))
            }
            // "Unsorted" is the built-in workspace and can't be renamed or deleted
            if workspace.name != "Unsorted" {
                MoreMenu(label: "Options for \(workspace.name)") {
                    Button {
                        newName = workspace.name
                        isRenaming = true
                    } label: { Label("Rename", systemImage: "pencil") }
                    Divider()
                    Button(role: .destructive) {
                        let count = viewModel.tabsByWorkspace[workspaceId]?.count ?? 0
                        onDelete(.workspace(workspace, linkCount: count))
                    } label: { Label("Delete…", systemImage: "trash") }
                }
            } else {
                Color.clear.frame(width: 28, height: 28)
            }
        }
        .padding(.leading, 4)
        .padding(.trailing, 6)
        .background(isHeaderHovered ? Theme.fill.opacity(0.6) : .clear)
        .cornerRadius(6)
        .onHover { isHeaderHovered = $0 }
    }

    private var renameField: some View {
        HStack(spacing: 6) {
            TextField("Workspace name", text: $newName)
                .fieldStyle(border: Theme.accentText)
                .focused($isNameFocused)
                .onSubmit(rename)
            Button("Save", action: rename)
                .buttonStyle(PillButtonStyle(kind: .accent))
            Button("Cancel") { isRenaming = false }
                .buttonStyle(PillButtonStyle())
                .keyboardShortcut(.cancelAction)
        }
        .padding(.horizontal, 6)
        .frame(height: Self.headerHeight)
        .onAppear { DispatchQueue.main.async { isNameFocused = true } }
    }

    private func rename() {
        viewModel.renameWorkspace(id: workspaceId, to: newName)
        isRenaming = false
    }

    private func archiveHeader(count: Int) -> some View {
        Button {
            showsArchive.toggle()
        } label: {
            HStack(spacing: 6) {
                chevron(isArchiveOpen)
                Image(systemName: "archivebox")
                Text("Archived (\(count))")
                Spacer(minLength: 0)
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundColor(Theme.secondary)
            .frame(height: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isArchiveOpen ? "Expanded" : "Collapsed")
    }

    private func chevron(_ isOpen: Bool) -> some View {
        Image(systemName: isOpen ? "chevron.down" : "chevron.right")
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(Theme.text)
            .frame(width: 14)
    }
}
