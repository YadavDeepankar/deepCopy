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

    func applicationDidFinishLaunching(_ notification: Notification) {
        requestAccessibilityIfNeeded()
        setupStatusItem()
        setupPopover()
        setupHotKey()
        setupEventMonitor()
        setupAppTracker()

        clipboardManager.onPasteRequested = { [weak self] in
            self?.closeAndPaste()
        }
    }

    // MARK: - Accessibility

    private func requestAccessibilityIfNeeded() {
        // System prompt: "deepCopy would like to control this computer…" → opens Accessibility flow
        let promptOpts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        if AXIsProcessTrustedWithOptions(promptOpts) {
            return
        }

        // Poll until the user enables deepCopy — no relaunch required
        accessibilityTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] timer in
            if AXIsProcessTrusted() {
                timer.invalidate()
                self?.accessibilityTimer = nil
            }
        }
    }

    private static let accessibilitySettingsURL = URL(string: "x-apple.systemsettings:com.apple.preference.security?Privacy_Accessibility")!

    @objc private func openAccessibilitySettings() {
        NSWorkspace.shared.open(Self.accessibilitySettingsURL)
    }

    @objc private func showPermissionsHelp() {
        let trusted = AXIsProcessTrusted()
        let alert = NSAlert()
        alert.messageText = "deepCopy permissions"
        alert.informativeText = """
        deepCopy needs only Accessibility (no Automation or other toggles).

        Used for:
        • Cmd+Shift+V (open history from any app)
        • Pasting the chosen clip into the app you came from
        • Closing the panel when you click outside it

        System Settings → Privacy & Security → Accessibility → enable deepCopy.

        Status: \(trusted ? "Accessibility is ON" : "Accessibility is OFF — enable it for full behavior")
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
            togglePopover()
        }
    }

    // MARK: - Popover

    private func setupPopover() {
        let contentView = ClipboardHistoryView()
            .environmentObject(clipboardManager)

        popover = NSPopover()
        popover.contentSize = NSSize(width: 360, height: 460)
        // .transient can eat the first click / dismiss before SwiftUI handles it; we close manually on true outside clicks
        popover.behavior = .applicationDefined
        popover.animates = true
        popover.contentViewController = NSHostingController(rootView: contentView)
    }

    // MARK: - Global Hotkey (Cmd+Shift+V)

    private func setupHotKey() {
        hotKey = HotKey(key: .v, modifiers: [.command, .shift])
        hotKey?.keyDownHandler = { [weak self] in
            guard let self else { return }
            // While the popover is key, Cmd+Shift+V would only toggle/close — it does not paste.
            // Ignoring avoids closing the panel when the user expects paste-like behavior.
            guard !self.popover.isShown else { return }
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

        // Clicks inside our process (e.g. menu bar) that global does not deliver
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
        guard statusItem.button != nil else { return }

        if popover.isShown {
            popover.performClose(nil)
        } else {
            showPopover()
        }
    }

    private func showPopover() {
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

            // Next run loop: if activation notification never arrived, present once (no fixed delay)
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
        guard let target = previousApp else {
            popover.performClose(nil)
            return
        }

        let targetName = target.localizedName ?? ""
        popover.performClose(nil)

        guard !targetName.isEmpty else {
            return
        }

        let pid = target.processIdentifier
        _ = target.activate(options: [.activateIgnoringOtherApps])

        // Route Cmd+V to the previous app explicitly (session tap often misses after LSUIElement activation).
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            self?.postSyntheticCommandV(toPID: pid)
        }
    }

    private func postSyntheticCommandV(toPID pid: pid_t) {
        let src = CGEventSource(stateID: .hidSystemState)
        let vKeyCode: CGKeyCode = 9 // kVK_ANSI_V
        guard let vDown = CGEvent(keyboardEventSource: src, virtualKey: vKeyCode, keyDown: true),
              let vUp = CGEvent(keyboardEventSource: src, virtualKey: vKeyCode, keyDown: false) else {
            return
        }
        vDown.flags = .maskCommand
        vUp.flags = .maskCommand
        vDown.postToPid(pid)
        vUp.postToPid(pid)
    }
}
