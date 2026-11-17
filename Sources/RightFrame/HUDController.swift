import AppKit

/// Small transient banner near the top of the screen, used to confirm
/// pause/resume without requiring the menu bar.
final class HUDController {
    private var panel: NSPanel?
    private var hideWorkItem: DispatchWorkItem?

    func show(_ text: String) {
        hideWorkItem?.cancel()
        panel?.orderOut(nil)

        let panel = makePanel(text: text)
        self.panel = panel
        panel.orderFrontRegardless()

        let item = DispatchWorkItem { [weak panel] in
            guard let panel else { return }
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.22
                panel.animator().alphaValue = 0
            } completionHandler: {
                panel.orderOut(nil)
            }
        }
        hideWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: item)
    }

    private func makePanel(text: String) -> NSPanel {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .white
        label.alignment = .center
        label.usesSingleLineMode = true

        let textSize = label.intrinsicContentSize
        let width = ceil(textSize.width) + 36
        let height = ceil(textSize.height) + 18

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.ignoresMouseEvents = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let content = NSView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        content.wantsLayer = true
        content.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.82).cgColor
        content.layer?.cornerRadius = 11
        content.layer?.masksToBounds = true

        label.frame = NSRect(
            x: 18,
            y: (height - textSize.height) / 2,
            width: width - 36,
            height: textSize.height
        )
        content.addSubview(label)
        panel.contentView = content

        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        if let screen {
            panel.setFrameOrigin(NSPoint(
                x: screen.frame.midX - width / 2,
                y: screen.frame.maxY - height - 56
            ))
        }
        return panel
    }
}
