import SwiftUI

struct MenuBarContentView: View {
    static let size = NSSize(width: 472, height: 600)

    @StateObject private var viewModel: VaultViewModel
    @State private var newWorkspaceName = ""
    @State private var expandedIds: Set<Int64>
    @State private var editingTabId: Int64?
    @State private var pendingDeletion: PendingDeletion?

    init(viewModel: @autoclosure @escaping () -> VaultViewModel = VaultViewModel(), expandedIds: Set<Int64> = []) {
        _viewModel = StateObject(wrappedValue: viewModel())
        _expandedIds = State(initialValue: expandedIds)
    }

    var body: some View {
        ZStack {
            content
                .disabled(pendingDeletion != nil)
                .accessibilityHidden(pendingDeletion != nil)

            if let deletion = pendingDeletion {
                ConfirmDialog(
                    deletion: deletion,
                    onCancel: { pendingDeletion = nil },
                    onDelete: {
                        delete(deletion)
                        pendingDeletion = nil
                    }
                )
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Theme.panel)
        // Closing the popover cancels a question or edit that was left open
        .onReceive(NotificationCenter.default.publisher(for: NSPopover.didCloseNotification)) { _ in
            pendingDeletion = nil
            editingTabId = nil
        }
    }

    private var content: some View {
        VStack(spacing: 0) {
            toolbar
            Theme.divider.frame(height: 1)
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(viewModel.filteredWorkspaces) { workspace in
                        if let id = workspace.id {
                            WorkspaceSectionView(
                                workspace: workspace,
                                workspaceId: id,
                                viewModel: viewModel,
                                isExpanded: expansion(of: id),
                                editingTabId: $editingTabId,
                                onDelete: { pendingDeletion = $0 }
                            )
                        }
                    }
                    if viewModel.isSearching && viewModel.filteredWorkspaces.isEmpty {
                        Text("No links match \"\(viewModel.searchText)\".")
                            .font(.system(size: 13))
                            .foregroundColor(Theme.secondary)
                            .padding(.top, 40)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
            }
            .frame(maxHeight: .infinity)
            .overlay(alignment: .bottom) { statusNote }

            Theme.divider.frame(height: 1)
            newWorkspaceBar
        }
    }

    // Floats over the list, so it takes no room while there is nothing to say
    @ViewBuilder
    private var statusNote: some View {
        if !viewModel.statusMessage.isEmpty {
            Text(viewModel.statusMessage)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(Theme.text)
                .lineLimit(1)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(Theme.panel)
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Theme.border))
                .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
                .padding(.bottom, 8)
                .allowsHitTesting(false)
        }
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            Text("Tab Vault")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(Theme.text)
            Text("⌘⌥V")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(Theme.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Theme.fill)
                .cornerRadius(4)
                .help("Press ⌘⌥V anywhere to open Tab Vault")
                .accessibilityLabel("Shortcut: Command Option V")

            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.secondary)
                TextField("Search links", text: $viewModel.searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                if viewModel.isSearching {
                    Button { viewModel.searchText = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.plain)
                        .foregroundColor(Theme.secondary)
                        .accessibilityLabel("Clear search")
                }
            }
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background(Theme.fill)
            .cornerRadius(7)

            Button { viewModel.promptExport() } label: { Image(systemName: "square.and.arrow.up") }
                .buttonStyle(IconButtonStyle())
                .help("Export Backup (.md)")
                .accessibilityLabel("Export backup")
            Button { NSApplication.shared.terminate(nil) } label: { Image(systemName: "power") }
                .buttonStyle(IconButtonStyle())
                .help("Quit Tab Vault")
                .accessibilityLabel("Quit Tab Vault")
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, 12)
    }

    private var newWorkspaceBar: some View {
        HStack(spacing: 8) {
            TextField("New workspace", text: $newWorkspaceName)
                .fieldStyle()
                .onSubmit(createWorkspace)
            Button("Create", action: createWorkspace)
                .buttonStyle(PillButtonStyle())
                .disabled(newWorkspaceName.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private func createWorkspace() {
        if viewModel.createWorkspace(name: newWorkspaceName) {
            newWorkspaceName = ""
        }
    }

    private func expansion(of id: Int64) -> Binding<Bool> {
        Binding(
            get: { expandedIds.contains(id) },
            set: { isExpanded in
                if isExpanded { expandedIds.insert(id) } else { expandedIds.remove(id) }
            }
        )
    }

    private func delete(_ deletion: PendingDeletion) {
        switch deletion {
        case .tab(let tab, _): viewModel.deleteTab(tab)
        case .workspace(let workspace, _): viewModel.deleteWorkspace(workspace)
        }
    }
}
