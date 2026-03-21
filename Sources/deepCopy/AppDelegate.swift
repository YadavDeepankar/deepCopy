import AppKit
import SwiftUI
import HotKey

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var hotKey: HotKey?
    private let clipboardManager = ClipboardManager()
    private var eventMonitor: Any?
    private var localEventMonitor: Any?
    private var previousApp: NSRunningApplication?
    private var accessibilityTimer: Timer?
    private var pendingActivationObserver: NSObjectProtocol?

    /// Hotkey, global monitors, popover UI, and auto-paste run only after Accessibility is granted.
    private var didStartTrustedFeatures = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        ActivityLogger.log("deepcopy_launch", metadata: [
            "AX": "\(AXIsProcessTrusted())",
            "deepcopyBundle": Bundle.main.bundlePath
        ])
        setupStatusItem()

        if AXIsProcessTrusted() {
            completeAccessibilityDependentStartup()
        } else {
            // Never use kAXTrustedCheckOptionPrompt — it shows the system padlock dialog that can
            // reappear even when the Accessibility toggle is already on (e.g. after rebuilds).
            startPollingUntilAccessibilityGranted()
            presentAccessibilityGateAlert(isLaunch: true)
        }
    }

    // MARK: - Accessibility

    /// Poll until the user enables deepCopy in System Settings (no relaunch required).
    private func startPollingUntilAccessibilityGranted() {
        accessibilityTimer?.invalidate()
        accessibilityTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            guard AXIsProcessTrusted() else { return }
            self.accessibilityTimer?.invalidate()
            self.accessibilityTimer = nil
            ActivityLogger.log("deepcopy_accessibility_granted_poll")
            self.completeAccessibilityDependentStartup()
        }
        if let t = accessibilityTimer {
            RunLoop.main.add(t, forMode: .common)
        }
    }

    private func completeAccessibilityDependentStartup() {
        guard AXIsProcessTrusted() else { return }
        guard !didStartTrustedFeatures else { return }
        didStartTrustedFeatures = true
        ActivityLogger.log("deepcopy_trusted_features_started")

        setupPopover()
        setupHotKey()
        setupEventMonitor()
        setupAppTracker()

        clipboardManager.onPasteRequested = { [weak self] in
            self?.closeAndPaste()
        }
    }

    /// `systemsettings:` + legacy pane IDs is not registered on many macOS versions (Finder error).
    /// `systempreferences:` still opens the right area in System Settings (Ventura+).
    private static let accessibilitySettingsURLs: [URL] = [
        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!,
        URL(string: "x-apple.systempreferences:com.apple.preference.universalaccess")!
    ]

    /// Custom alert only — does not trigger the recurring system “control this computer” sheet.
    private func presentAccessibilityGateAlert(isLaunch: Bool) {
        let alert = NSAlert()
        alert.messageText = "Accessibility Required"
        alert.informativeText = """
        deepCopy is waiting for Accessibility access. Until it is enabled, shortcuts and clipboard history are off.

        1. Open System Settings (button below)
        2. Privacy & Security → Accessibility
        3. Turn on deepCopy

        The app will continue automatically once access is granted (no need to relaunch if the toggle is already on, wait a few seconds).

        If the toggle is already on but this message persists, remove deepCopy from the list, add it again, or rebuilds may require re-approval.
        """
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: isLaunch ? "Quit deepCopy" : "OK")
        NSApp.activate(ignoringOtherApps: true)
        let response = alert.runModal()
        let gateButton: String = {
            switch response {
            case .alertFirstButtonReturn: return "open_settings"
            case .alertSecondButtonReturn: return isLaunch ? "quit" : "ok"
            default: return "other"
            }
        }()
        ActivityLogger.log("deepcopy_accessibility_gate", metadata: ["isLaunch": "\(isLaunch)", "button": gateButton])
        if response == .alertFirstButtonReturn {
            openAccessibilitySettings()
        } else if isLaunch, response == .alertSecondButtonReturn {
            NSApp.terminate(nil)
        }
    }

    @objc private func openAccessibilitySettings() {
        ActivityLogger.log("deepcopy_open_accessibility_settings")
        for url in Self.accessibilitySettingsURLs {
            if NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    @objc private func showPermissionsHelp() {
        let trusted = AXIsProcessTrusted()
        let alert = NSAlert()
        alert.messageText = "Permissions & setup"
        let bundlePath = Bundle.main.bundlePath
        alert.informativeText = """
        deepCopy needs only Accessibility (no Automation) for the global shortcut, auto-paste, and closing the panel when you click outside it.

        After each install or update, do this in order or macOS may keep the wrong permission entry and nothing will work reliably:

        1) Quit deepCopy completely (right-click the menu bar icon → Quit deepCopy).
        2) Remove deepCopy from Accessibility: System Settings → Privacy & Security → Accessibility — select deepCopy and remove it (−), or turn it off and delete the row.
        3) Re-install the app: copy the new deepCopy.app into /Applications (replace the old one).

        Then open deepCopy and turn Accessibility ON again for this install.

        This app’s path (must match what you enabled):
        \(bundlePath)

        Status now: \(trusted ? "Accessibility is ON for this run" : "Accessibility is OFF — enable after the steps above")
        """
        alert.alertStyle = trusted ? .informational : .warning
        if trusted {
            alert.addButton(withTitle: "OK")
        } else {
            alert.addButton(withTitle: "Open Accessibility Settings")
            alert.addButton(withTitle: "Cancel")
        }
        let response = alert.runModal()
        if !trusted, response == .alertFirstButtonReturn {
            openAccessibilitySettings()
        }
    }

    // MARK: - Status Bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "doc.on.clipboard",
                accessibilityDescription: "deepCopy"
            )
            button.action = #selector(statusItemClicked)
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc private func statusItemClicked() {
        guard let event = NSApp.currentEvent else { return }

        if event.type == .rightMouseUp {
            let menu = NSMenu()
            let help = NSMenuItem(title: "Permissions & setup…", action: #selector(showPermissionsHelp), keyEquivalent: "")
            help.target = self
            menu.addItem(help)
            let openAX = NSMenuItem(title: "Open Accessibility Settings…", action: #selector(openAccessibilitySettings), keyEquivalent: "")
            openAX.target = self
            menu.addItem(openAX)
            menu.addItem(.separator())
            let quit = NSMenuItem(title: "Quit deepCopy", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
            menu.addItem(quit)
            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
        } else {
            guard didStartTrustedFeatures else {
                presentAccessibilityGateAlert(isLaunch: false)
                return
            }
            togglePopover()
        }
    }

    // MARK: - Popover

    private func setupPopover() {
        let contentView = ClipboardHistoryView()
            .environmentObject(clipboardManager)

        popover = NSPopover()
        popover.contentSize = NSSize(width: 360, height: 460)
        popover.behavior = .applicationDefined
        popover.animates = true
        popover.contentViewController = NSHostingController(rootView: contentView)
    }

    // MARK: - Global Hotkey (Cmd+Shift+V)

    private func setupHotKey() {
        hotKey = HotKey(key: .v, modifiers: [.command, .shift])
        hotKey?.keyDownHandler = { [weak self] in
            guard let self else { return }
            guard self.didStartTrustedFeatures else {
                ActivityLogger.log("deepcopy_hotkey_ignored_not_trusted")
                return
            }
            guard !self.popover.isShown else { return }
            ActivityLogger.log("deepcopy_hotkey_toggle_popover")
            self.togglePopover()
        }
    }

    // MARK: - Track Last Active App (excluding self)

    private func setupAppTracker() {
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(appDidActivate(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
    }

    @objc private func appDidActivate(_ notification: Notification) {
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              app.processIdentifier != ProcessInfo.processInfo.processIdentifier else { return }
        previousApp = app
    }

    // MARK: - Click-outside-to-close

    private func setupEventMonitor() {
        let matching: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]

        eventMonitor = NSEvent.addGlobalMonitorForEvents(matching: matching) { [weak self] event in
            self?.closePopoverIfOutsideClick(atScreenPoint: Self.screenPoint(for: event))
        }
        if eventMonitor == nil {
            ActivityLogger.log("deepcopy_global_click_monitor_nil", metadata: ["needsAccessibility": "true"])
        } else {
            ActivityLogger.log("deepcopy_global_click_monitor_ok")
        }

        localEventMonitor = NSEvent.addLocalMonitorForEvents(matching: matching) { [weak self] event in
            guard let self else { return event }
            self.closePopoverIfOutsideClick(atScreenPoint: Self.screenPoint(for: event))
            return event
        }
    }

    private static func screenPoint(for event: NSEvent) -> NSPoint {
        if let w = event.window {
            return w.convertPoint(toScreen: event.locationInWindow)
        }
        return NSEvent.mouseLocation
    }

    private func closePopoverIfOutsideClick(atScreenPoint screenPt: NSPoint?) {
        guard popover.isShown else { return }
        let mouse = screenPt ?? NSEvent.mouseLocation

        if let pWin = popover.contentViewController?.view.window, pWin.frame.contains(mouse) {
            return
        }

        if let button = statusItem.button, let bWin = button.window {
            let r = button.convert(button.bounds, to: nil)
            let screenRect = bWin.convertToScreen(r)
            if screenRect.contains(mouse) {
                return
            }
        }

        popover.performClose(nil)
    }

    // MARK: - Toggle

    @objc private func togglePopover() {
        guard didStartTrustedFeatures else { return }
        guard statusItem.button != nil else { return }

        if popover.isShown {
            ActivityLogger.log("deepcopy_popover_close")
            popover.performClose(nil)
        } else {
            ActivityLogger.log("deepcopy_popover_open", metadata: ["deepcopyActive": "\(NSApp.isActive)"])
            showPopover()
        }
    }

    private func showPopover() {
        guard didStartTrustedFeatures else { return }
        guard let button = statusItem.button else { return }

        if NSApp.isActive {
            presentPopover(from: button)
        } else {
            if let o = pendingActivationObserver {
                NotificationCenter.default.removeObserver(o)
                pendingActivationObserver = nil
            }
            pendingActivationObserver = NotificationCenter.default.addObserver(
                forName: NSApplication.didBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                guard let self else { return }
                if let o = self.pendingActivationObserver {
                    NotificationCenter.default.removeObserver(o)
                    self.pendingActivationObserver = nil
                }
                guard let button = self.statusItem.button else { return }
                self.presentPopover(from: button)
            }
            NSApp.activate(ignoringOtherApps: true)

            DispatchQueue.main.async { [weak self] in
                guard let self, let button = self.statusItem.button else { return }
                guard !self.popover.isShown else { return }
                if let o = self.pendingActivationObserver {
                    NotificationCenter.default.removeObserver(o)
                    self.pendingActivationObserver = nil
                }
                self.presentPopover(from: button)
            }
        }
    }

    private func presentPopover(from button: NSStatusBarButton) {
        guard !popover.isShown else { return }

        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)

        if let window = popover.contentViewController?.view.window {
            if let panel = window as? NSPanel {
                panel.isFloatingPanel = true
                panel.becomesKeyOnlyIfNeeded = false
            }
            window.makeKey()
        }
    }

    // MARK: - Paste

    private func closeAndPaste() {
        guard didStartTrustedFeatures else {
            ActivityLogger.log("deepcopy_auto_paste_skipped_not_trusted")
            return
        }
        guard let target = previousApp else {
            ActivityLogger.log("deepcopy_auto_paste_no_previous_app")
            popover.performClose(nil)
            return
        }

        let targetName = target.localizedName ?? ""
        popover.performClose(nil)

        guard !targetName.isEmpty else {
            ActivityLogger.log("deepcopy_auto_paste_previous_app_unnamed")
            return
        }

        let pid = target.processIdentifier
        let activated = target.activate(options: [.activateIgnoringOtherApps])
        ActivityLogger.log("deepcopy_auto_paste_activate_previous", metadata: [
            "activateOk": "\(activated)",
            "AX": "\(AXIsProcessTrusted())"
        ])

        // Installed release builds often need a longer handoff than debug; re-activate immediately before posting keys.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [weak self] in
            guard let self else { return }
            var secondActivate = false
            if let app = NSRunningApplication(processIdentifier: pid) {
                secondActivate = app.activate(options: [.activateIgnoringOtherApps])
            }
            ActivityLogger.log("deepcopy_auto_paste_before_synthetic_v", metadata: [
                "secondActivateOk": "\(secondActivate)"
            ])
            self.postSyntheticCommandV(toPID: pid)
        }
    }

    private func postSyntheticCommandV(toPID pid: pid_t) {
        let src = CGEventSource(stateID: .hidSystemState)
        let vKeyCode: CGKeyCode = 9 // kVK_ANSI_V
        guard let vDown = CGEvent(keyboardEventSource: src, virtualKey: vKeyCode, keyDown: true),
              let vUp = CGEvent(keyboardEventSource: src, virtualKey: vKeyCode, keyDown: false) else {
            ActivityLogger.log("deepcopy_synthetic_cmd_v_create_failed")
            return
        }
        vDown.flags = .maskCommand
        vUp.flags = .maskCommand
        vDown.postToPid(pid)
        vUp.postToPid(pid)
        ActivityLogger.log("deepcopy_synthetic_cmd_v_posted", metadata: ["AX": "\(AXIsProcessTrusted())"])
    }
}
