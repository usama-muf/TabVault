import SwiftUI

/// The unarchived links of a workspace, with a handle on each row for dragging it to a new position.
struct ReorderableTabList<Row: View>: View {
    let tabs: [Tab]
    let canReorder: Bool
    let onMove: (Tab, Int) -> Void
    @ViewBuilder let row: (Tab, Int) -> Row

    @State private var draggedId: Int64?
    @GestureState private var dragOffset: CGFloat = 0

    private let rowHeight = TabRowView.height

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(tabs.enumerated()), id: \.element.id) { index, tab in
                HStack(spacing: 0) {
                    handle(for: tab, at: index)
                    row(tab, index)
                }
                .background(isDragging(tab) ? Theme.panel : .clear)
                .compositingGroup() // One shadow for the whole row, not one per label
                .shadow(color: .black.opacity(isDragging(tab) ? 0.2 : 0), radius: 6, y: 2)
                .offset(y: offset(for: tab, at: index))
                .zIndex(isDragging(tab) ? 1 : 0)
            }
        }
    }

    private func handle(for tab: Tab, at index: Int) -> some View {
        VStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 3) {
                    Circle().frame(width: 2, height: 2)
                    Circle().frame(width: 2, height: 2)
                }
            }
        }
        .foregroundColor(Theme.grip)
        .frame(width: 18, height: rowHeight)
        .contentShape(Rectangle())
        .opacity(canReorder ? 1 : 0)
        .allowsHitTesting(canReorder)
        .help("Drag to reorder")
        .accessibilityHidden(true) // "Move to Top" in the menu covers this for VoiceOver
        .gesture(
            // Global, because the row itself moves while it is dragged
            DragGesture(minimumDistance: 3, coordinateSpace: .global)
                .updating($dragOffset) { value, offset, _ in offset = value.translation.height }
                .onChanged { _ in draggedId = tab.id }
                .onEnded { value in
                    draggedId = nil
                    onMove(tab, target(from: index, offset: value.translation.height))
                }
        )
    }

    // `dragOffset` resets itself if the system cancels the drag, so a row can't stay lifted
    private func isDragging(_ tab: Tab) -> Bool {
        dragOffset != 0 && draggedId == tab.id
    }

    private func target(from index: Int, offset: CGFloat) -> Int {
        min(max(index + Int((offset / rowHeight).rounded()), 0), tabs.count - 1)
    }

    private func offset(for tab: Tab, at index: Int) -> CGFloat {
        guard dragOffset != 0, let from = tabs.firstIndex(where: { $0.id == draggedId }) else { return 0 }
        if index == from { return dragOffset }
        let to = target(from: from, offset: dragOffset)
        if from < index && index <= to { return -rowHeight }
        if to <= index && index < from { return rowHeight }
        return 0
    }
}
