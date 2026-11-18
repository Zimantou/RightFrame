import AppKit
import Carbon
import RightFrameCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, RightDragMonitorDelegate {
    private let settings = Settings.shared
    private let overlay = OverlayController()
    private let monitor = RightDragMonitor()
    private let welcome = WelcomePanelController()
    private let hud = HUDController()

    private var statusItem: NSStatusItem?
    private var dragStart: CGPoint?
    private var retryTimer: Timer?
    private var isStatusMenuOpen = false
    private var pauseHotKey: GlobalHotKey?
    private var isPaused = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        overlay.attach(settings: settings)
        monitor.delegate = self
        setupStatusItem()
        setupHotKey()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(settingsChanged),
            name: .rightFrameSettingsChanged,
            object: nil
        )

        startMonitorIfPossible()

        let timer = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.startMonitorIfPossible()
            self?.welcome.refresh(trusted: AXIsProcessTrusted())
        }
        RunLoop.main.add(timer, forMode: .common)
        retryTimer = timer

        welcome.onOpenSettings = { [weak self] in
            self?.grantAccessibility()
        }

        if CommandLine.arguments.contains("--demo") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.showDemo()
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        welcome.show(trusted: AXIsProcessTrusted())
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
        retryTimer?.invalidate()
        retryTimer = nil
    }

    // MARK: - Status item

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let image = NSImage(
            systemSymbolName: "rectangle.dashed",
            accessibilityDescription: "RightFrame"
        )
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = "RightFrame — 按住右键拖动画框"
        item.button?.alphaValue = isPaused ? 0.4 : 1.0

        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        statusItem = item
    }

    private func setupHotKey() {
        let hotKey = GlobalHotKey { [weak self] in
            self?.togglePause()
        }
        if hotKey.register(keyCode: UInt32(kVK_ANSI_R), modifiers: UInt32(controlKey | optionKey)) {
            pauseHotKey = hotKey
        }
    }

    private func updateStatusItemAppearance() {
        statusItem?.button?.alphaValue = isPaused ? 0.4 : 1.0
        statusItem?.button?.toolTip = isPaused
            ? "RightFrame — 已暂停（⌃⌥R 恢复）"
            : "RightFrame — 按住右键拖动画框"
    }

    func menuWillOpen(_ menu: NSMenu) {
        isStatusMenuOpen = true
    }

    func menuDidClose(_ menu: NSMenu) {
        isStatusMenuOpen = false
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let hint = NSMenuItem(title: "按住右键拖动 → 画框（⌃⌥R 暂停）", action: nil, keyEquivalent: "")
        hint.isEnabled = false
        menu.addItem(hint)
        menu.addItem(.separator())

        let pauseItem = NSMenuItem(title: "暂停画框（⌃⌥R）", action: #selector(togglePause), keyEquivalent: "")
        pauseItem.target = self
        pauseItem.state = isPaused ? .on : .off
        menu.addItem(pauseItem)

        if pauseHotKey == nil {
            let hotKeyWarning = NSMenuItem(
                title: "⌃⌥R 注册失败（可能被其他实例占用）",
                action: nil,
                keyEquivalent: ""
            )
            hotKeyWarning.isEnabled = false
            menu.addItem(hotKeyWarning)
        }

        menu.addItem(widthMenu())
        menu.addItem(cornerMenu())
        menu.addItem(colorMenu())
        menu.addItem(durationMenu())

        let dimItem = NSMenuItem(title: "压暗框外区域", action: #selector(toggleDim), keyEquivalent: "")
        dimItem.target = self
        dimItem.state = settings.dimOutside ? .on : .off
        menu.addItem(dimItem)

        let dismissItem = NSMenuItem(title: "点击框外关闭", action: #selector(toggleDismissOnClick), keyEquivalent: "")
        dismissItem.target = self
        dismissItem.state = settings.dismissOnOutsideClick ? .on : .off
        menu.addItem(dismissItem)

        let clearItem = NSMenuItem(title: "立即清除", action: #selector(clearFrames), keyEquivalent: "")
        clearItem.target = self
        clearItem.isEnabled = overlay.hasVisibleFrame
        menu.addItem(clearItem)
        menu.addItem(.separator())

        if AXIsProcessTrusted() {
            let okItem = NSMenuItem(title: "辅助功能权限：已授权", action: nil, keyEquivalent: "")
            okItem.isEnabled = false
            menu.addItem(okItem)

            if !isPaused && !monitor.isRunning {
                let retryItem = NSMenuItem(title: "拦截未启动（点此重试）", action: #selector(retryMonitor), keyEquivalent: "")
                retryItem.target = self
                menu.addItem(retryItem)
            }
        } else {
            let warnItem = NSMenuItem(title: "辅助功能权限：未授权（点此授权）", action: #selector(grantAccessibility), keyEquivalent: "")
            warnItem.target = self
            menu.addItem(warnItem)
        }

        let settingsItem = NSMenuItem(title: "打开辅助功能设置…", action: #selector(openAccessibilitySettings), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let resetItem = NSMenuItem(title: "重置辅助功能授权…", action: #selector(resetAccessibility), keyEquivalent: "")
        resetItem.target = self
        menu.addItem(resetItem)
        menu.addItem(.separator())

        let demoItem = NSMenuItem(title: "预览效果", action: #selector(showDemo), keyEquivalent: "")
        demoItem.target = self
        menu.addItem(demoItem)

        let helpItem = NSMenuItem(title: "使用提示…", action: #selector(showWelcome), keyEquivalent: "")
        helpItem.target = self
        menu.addItem(helpItem)

        let quitItem = NSMenuItem(title: "退出 RightFrame", action: #selector(quit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)
    }

    private func widthMenu() -> NSMenuItem {
        let root = NSMenuItem(title: "线宽", action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        for width in [2.0, 3.0, 5.0, 8.0] {
            let item = NSMenuItem(title: "\(Int(width)) pt", action: #selector(selectWidth(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = width
            item.state = abs(settings.lineWidth - CGFloat(width)) < 0.1 ? .on : .off
            submenu.addItem(item)
        }
        root.submenu = submenu
        return root
    }

    private func colorMenu() -> NSMenuItem {
        let root = NSMenuItem(title: "颜色", action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        for option in FrameColorOption.allCases {
            if option == .rainbow {
                submenu.addItem(.separator())
            }
            let item = NSMenuItem(title: option.title, action: #selector(selectColor(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = option.rawValue
            item.state = settings.color == option ? .on : .off
            submenu.addItem(item)
        }
        root.submenu = submenu
        return root
    }

    private func cornerMenu() -> NSMenuItem {
        let root = NSMenuItem(title: "圆角", action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        let options: [(CGFloat, String)] = [
            (0, "直角"),
            (8, "8 pt"),
            (14, "14 pt"),
            (20, "20 pt"),
            (28, "28 pt")
        ]
        for (radius, title) in options {
            let item = NSMenuItem(title: title, action: #selector(selectCornerRadius(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = Double(radius)
            item.state = abs(settings.cornerRadius - radius) < 0.1 ? .on : .off
            submenu.addItem(item)
        }
        root.submenu = submenu
        return root
    }

    private func durationMenu() -> NSMenuItem {
        let root = NSMenuItem(title: "停留时间", action: nil, keyEquivalent: "")
        let submenu = NSMenu()
        for duration in FrameDuration.allCases {
            let item = NSMenuItem(title: duration.title, action: #selector(selectDuration(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = duration.rawValue
            item.state = settings.duration == duration ? .on : .off
            submenu.addItem(item)
        }
        root.submenu = submenu
        return root
    }

    // MARK: - Actions

    @objc private func togglePause() {
        isPaused.toggle()

        if isPaused {
            overlay.clear()
            monitor.stop()
            hud.show("右键画框已暂停 · ⌃⌥R 恢复")
        } else {
            let running = startMonitorIfPossible()
            hud.show(running ? "右键画框已恢复" : "未授权辅助功能，右键画框未恢复")
        }

        updateStatusItemAppearance()
    }

    @objc private func toggleDim() {
        settings.dimOutside.toggle()
    }

    @objc private func toggleDismissOnClick() {
        settings.dismissOnOutsideClick.toggle()
    }

    @objc private func selectWidth(_ sender: NSMenuItem) {
        guard let width = sender.representedObject as? Double else { return }
        settings.lineWidth = CGFloat(width)
    }

    @objc private func selectCornerRadius(_ sender: NSMenuItem) {
        guard let radius = sender.representedObject as? Double else { return }
        settings.cornerRadius = CGFloat(radius)
    }

    @objc private func selectColor(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? String,
              let option = FrameColorOption(rawValue: rawValue) else { return }
        settings.color = option
    }

    @objc private func selectDuration(_ sender: NSMenuItem) {
        guard let rawValue = sender.representedObject as? Double,
              let duration = FrameDuration(rawValue: rawValue) else { return }
        settings.duration = duration
    }

    @objc private func clearFrames() {
        overlay.clear()
    }

    @objc private func retryMonitor() {
        startMonitorIfPossible()
    }

    @objc private func grantAccessibility() {
        // Remove any stale record first: after a re-sign the old TCC entry can still
        // show as enabled while no longer matching the running binary.
        resetAccessibilityRecord()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
            self?.requestAccessibility(prompt: true)
            self?.openAccessibilitySettings()
        }
    }

    private func resetAccessibilityRecord() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        process.arguments = [
            "reset",
            "Accessibility",
            Bundle.main.bundleIdentifier ?? "local.rightframe.app"
        ]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            process.waitUntilExit()
        } catch {
            // Resetting is best-effort; the user can still grant manually.
        }
    }

    @objc private func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(url)
    }

    /// Removes the (possibly stale) Accessibility record and asks for permission again.
    /// Needed when the ad-hoc signature changed after a rebuild.
    @objc private func resetAccessibility() {
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.messageText = "重置辅助功能授权？"
        alert.informativeText = "会移除 RightFrame 在「辅助功能」里的授权记录，然后重新弹出授权提示。适用于重新编译后权限不生效的情况。"
        alert.addButton(withTitle: "重置并重新授权")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        resetAccessibilityRecord()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.requestAccessibility(prompt: true)
            self?.openAccessibilitySettings()
            self?.welcome.show(trusted: AXIsProcessTrusted())
        }
    }

    @objc private func showDemo() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first,
              let primary = NSScreen.screens.first else { return }

        let primaryHeight = primary.frame.maxY
        let appKitRect = CGRect(
            x: screen.frame.midX - 220,
            y: screen.frame.midY - 130,
            width: 440,
            height: 260
        )
        let quartzRect = CGRect(
            x: appKitRect.minX,
            y: primaryHeight - appKitRect.maxY,
            width: appKitRect.width,
            height: appKitRect.height
        )
        overlay.present(rect: quartzRect, duration: 6)
    }

    @objc private func showWelcome() {
        welcome.show(trusted: AXIsProcessTrusted())
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    @objc private func screenParametersChanged() {
        overlay.rebuildWindows()
    }

    @objc private func settingsChanged() {
        overlay.refreshStyle()
    }

    // MARK: - Permissions

    @discardableResult
    private func startMonitorIfPossible() -> Bool {
        guard !isPaused, !monitor.isRunning else { return monitor.isRunning }
        guard AXIsProcessTrusted() else { return false }
        return monitor.start()
    }

    private func refreshMonitorState() {
        if isPaused {
            monitor.stop()
        } else {
            _ = startMonitorIfPossible()
        }
    }

    private func requestAccessibility(prompt: Bool) {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        let options = [key: prompt] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    // MARK: - RightDragMonitorDelegate

    func monitor(_ monitor: RightDragMonitor, didBeginAt point: CGPoint) {
        dragStart = point
    }

    func monitor(_ monitor: RightDragMonitor, didDragTo point: CGPoint) {
        guard let start = dragStart else { return }
        let end = NSEvent.modifierFlags.contains(.shift)
            ? FrameGeometry.squareEnd(from: start, to: point)
            : point
        overlay.update(rect: FrameGeometry.normalizedRect(from: start, to: end))
    }

    func monitor(_ monitor: RightDragMonitor, didEndAt point: CGPoint) {
        guard let start = dragStart else { return }
        dragStart = nil

        let end = NSEvent.modifierFlags.contains(.shift)
            ? FrameGeometry.squareEnd(from: start, to: point)
            : point
        let rect = FrameGeometry.normalizedRect(from: start, to: end)

        guard rect.width >= 3, rect.height >= 3 else {
            overlay.clear()
            return
        }
        overlay.finish(rect: rect, duration: settings.duration.rawValue)
    }

    func monitorDidRequestClear(_ monitor: RightDragMonitor) -> Bool {
        guard overlay.hasVisibleFrame else { return false }
        overlay.clear()
        return true
    }

    func monitor(_ monitor: RightDragMonitor, shouldDismissOnClickAt point: CGPoint) -> Bool {
        guard settings.dismissOnOutsideClick,
              overlay.hasVisibleFrame,
              !overlay.contains(point),
              !isStatusMenuOpen,
              !isInsideMenuBar(point),
              !isPointInsideOwnWindow(point) else {
            return false
        }
        overlay.clear()
        return true
    }

    private func isInsideMenuBar(_ quartzPoint: CGPoint) -> Bool {
        guard let primary = NSScreen.screens.first else { return false }
        let menuBarHeight = primary.frame.maxY - primary.visibleFrame.maxY
        return quartzPoint.y < menuBarHeight
    }

    private func isPointInsideOwnWindow(_ quartzPoint: CGPoint) -> Bool {
        guard let primary = NSScreen.screens.first else { return false }
        let appKitPoint = NSPoint(
            x: quartzPoint.x,
            y: primary.frame.maxY - quartzPoint.y
        )
        return NSApp.windows.contains { window in
            window.isVisible && !window.ignoresMouseEvents && window.frame.contains(appKitPoint)
        }
    }
}
