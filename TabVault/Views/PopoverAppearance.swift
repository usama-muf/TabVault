import AppKit

extension NSPopover {
    /// Keeps the popover in the Mac's light or dark mode, also when the mode changes while it is open.
    /// Without this it can take its look from the menu bar, which follows the wallpaper instead.
    func followSystemAppearance() -> NSKeyValueObservation {
        NSApp.observe(\.effectiveAppearance, options: [.initial]) { [weak self] app, _ in
            self?.appearance = app.effectiveAppearance
        }
    }
}

/// Paints the popover's own frame, so its arrow matches the content instead of staying grey.
final class PopoverBackgroundView: NSView {
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard let frameView = window?.contentView?.superview, superview !== frameView else { return }
        frame = frameView.bounds
        autoresizingMask = [.width, .height]
        frameView.addSubview(self, positioned: .below, relativeTo: window?.contentView)
    }

    override func draw(_ dirtyRect: NSRect) {
        Theme.panelColor.setFill()
        bounds.fill()
    }
}
