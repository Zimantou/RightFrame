import AppKit

/// Small floating panel shown on launch (and when the app is re-opened).
/// It makes the LSUIElement app visible and guides the user through granting
/// the Accessibility permission.
final class WelcomePanelController: NSObject, NSWindowDelegate {
    private var panel: NSPanel?
    private var statusLabel: NSTextField?
    private var hintLabel: NSTextField?
    private var pathLabel: NSTextField?
    private var settingsButton: NSButton?
    private var dismissWorkItem: DispatchWorkItem?

    var onOpenSettings: (() -> Void)?

    func show(trusted: Bool) {
        if panel == nil {
            buildPanel()
        }
        apply(trusted: trusted)
        positionPanel()
        panel?.orderFrontRegardless()
    }

    /// Called from the permission poll timer; updates the panel in place.
    func refresh(trusted: Bool) {
        guard let panel, panel.isVisible else { return }
        apply(trusted: trusted)
    }

    func close() {
        dismissWorkItem?.cancel()
        dismissWorkItem = nil
        panel?.orderOut(nil)
    }

    private func apply(trusted: Bool) {
        statusLabel?.stringValue = trusted ? "辅助功能权限：已授权" : "辅助功能权限：未授权"
        statusLabel?.textColor = trusted ? .systemGreen : .systemOrange
        settingsButton?.isHidden = trusted
        hintLabel?.isHidden = trusted

        if trusted {
            scheduleAutoClose()
        }
    }

    private func scheduleAutoClose() {
        guard dismissWorkItem == nil else { return }
        let item = DispatchWorkItem { [weak self] in
            self?.dismissWorkItem = nil
            self?.close()
        }
        dismissWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 5, execute: item)
    }

    private func positionPanel() {
        guard let panel, let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let frame = panel.frame
        let origin = NSPoint(
            x: screen.frame.midX - frame.width / 2,
            y: screen.frame.maxY - frame.height - 72
        )
        panel.setFrameOrigin(origin)
    }

    private func buildPanel() {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 440, height: 262),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        panel.title = "RightFrame"
        panel.isReleasedWhenClosed = false
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.delegate = self

        let content = NSView()
        panel.contentView = content

        let title = NSTextField(labelWithString: "RightFrame 已启动")
        title.font = .systemFont(ofSize: 16, weight: .semibold)

        let body = NSTextField(
            wrappingLabelWithString: "按住鼠标右键拖动，即可在屏幕上画框。松开后框会停留几秒；按 Esc 或在框外点一下即可关闭。按 ⌃⌥R 可随时暂停/恢复。"
        )
        body.font = .systemFont(ofSize: 12)
        body.textColor = .labelColor

        let status = NSTextField(labelWithString: "")
        status.font = .systemFont(ofSize: 12, weight: .medium)

        let hint = NSTextField(
            wrappingLabelWithString: "首次使用需要在「系统设置 → 隐私与安全性 → 辅助功能」中允许 RightFrame。授权后会自动生效，无需重启。"
        )
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .secondaryLabelColor

        let path = NSTextField(labelWithString: "运行位置：\(Bundle.main.bundlePath)")
        path.font = .systemFont(ofSize: 10)
        path.textColor = .tertiaryLabelColor
        path.lineBreakMode = .byTruncatingMiddle
        path.maximumNumberOfLines = 1

        let settingsButton = NSButton(
            title: "打开辅助功能设置",
            target: self,
            action: #selector(openSettings)
        )
        settingsButton.bezelStyle = .rounded

        let dismissButton = NSButton(
            title: "知道了",
            target: self,
            action: #selector(dismiss)
        )
        dismissButton.bezelStyle = .rounded
        dismissButton.keyEquivalent = "\r"

        for view in [title, body, status, hint, path, settingsButton, dismissButton] {
            view.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(view)
        }

        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: content.topAnchor, constant: 18),
            title.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            title.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -20),

            body.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 8),
            body.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            body.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            status.topAnchor.constraint(equalTo: body.bottomAnchor, constant: 12),
            status.leadingAnchor.constraint(equalTo: title.leadingAnchor),

            hint.topAnchor.constraint(equalTo: status.bottomAnchor, constant: 5),
            hint.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            hint.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            path.topAnchor.constraint(equalTo: hint.bottomAnchor, constant: 8),
            path.leadingAnchor.constraint(equalTo: title.leadingAnchor),
            path.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            dismissButton.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
            dismissButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            settingsButton.centerYAnchor.constraint(equalTo: dismissButton.centerYAnchor),
            settingsButton.trailingAnchor.constraint(equalTo: dismissButton.leadingAnchor, constant: -10),
            settingsButton.leadingAnchor.constraint(greaterThanOrEqualTo: content.leadingAnchor, constant: 20)
        ])

        self.panel = panel
        self.statusLabel = status
        self.hintLabel = hint
        self.pathLabel = path
        self.settingsButton = settingsButton
    }

    @objc private func openSettings() {
        onOpenSettings?()
    }

    @objc private func dismiss() {
        close()
    }

    func windowWillClose(_ notification: Notification) {
        dismissWorkItem?.cancel()
        dismissWorkItem = nil
    }
}
