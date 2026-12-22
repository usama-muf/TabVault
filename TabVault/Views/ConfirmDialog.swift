import SwiftUI

/// Something the user is about to delete for good.
enum PendingDeletion {
    case tab(Tab, workspaceName: String)
    case workspace(Workspace, linkCount: Int)

    var title: String {
        switch self {
        case .tab: return "Are you sure you want to delete this link?"
        case .workspace: return "Are you sure you want to delete this workspace?"
        }
    }

    var message: String {
        switch self {
        case .tab(let tab, let workspaceName):
            return "\"\(tab.displayTitle)\" will be removed from \(workspaceName). You can't undo this."
        case .workspace(let workspace, let linkCount):
            let links = linkCount == 0 ? "" : linkCount == 1 ? " and its 1 link" : " and its \(linkCount) links"
            return "\"\(workspace.name)\"\(links) will be deleted. You can't undo this."
        }
    }
}

/// Drawn inside the popover, because a separate alert window would make the popover close.
struct ConfirmDialog: View {
    let deletion: PendingDeletion
    let onCancel: () -> Void
    let onDelete: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.42)
                .contentShape(Rectangle())
                .onTapGesture {} // Keeps clicks away from the list behind

            VStack(alignment: .leading, spacing: 6) {
                Text(deletion.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.text)
                Text(deletion.message)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.secondary)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) {
                    Spacer()
                    Button("Cancel", action: onCancel)
                        .buttonStyle(PillButtonStyle())
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Theme.accentText, lineWidth: 2))
                        .keyboardShortcut(.defaultAction) // Return is the safe choice
                    Button("Delete", action: onDelete)
                        .buttonStyle(PillButtonStyle(kind: .danger))
                }
                .padding(.top, 10)
            }
            .padding(20)
            .frame(width: 370)
            .background(Theme.panel)
            .cornerRadius(12)
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.border))
            .shadow(color: .black.opacity(0.24), radius: 16, y: 8)
            .background(
                Button("", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                    .opacity(0)
                    .accessibilityHidden(true)
            )
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
        }
    }
}
