import AppKit
import SwiftUI
import HotKey

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var hotKey: HotKey?
    private let clipboardManager = ClipboardManager()
    private var eventMonitor: Any?
    private var previousApp: NSRunningApplication?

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
        let trusted = AXIsProcessTrustedWithOptions(
            [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        )
        if !trusted {
            let alert = NSAlert()
            alert.messageText = "Accessibility Required"
            alert.informativeText = "deepCopy needs Accessibility access for the global Cmd+Shift+V shortcut and auto-paste.\n\nPlease enable deepCopy in:\nSystem Settings → Privacy & Security → Accessibility\n\nThen relaunch the app."
            alert.alertStyle = .informational
            alert.addButton(withTitle: "Open System Settings")
            alert.addButton(withTitle: "Later")

            if alert.runModal() == .alertFirstButtonReturn {
                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
            }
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
            menu.addItem(NSMenuItem(title: "Quit deepCopy", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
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
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(rootView: contentView)
    }

    // MARK: - Global Hotkey (Cmd+Shift+V)

    private func setupHotKey() {
        hotKey = HotKey(key: .v, modifiers: [.command, .shift])
        hotKey?.keyDownHandler = { [weak self] in
            self?.togglePopover()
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
        eventMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .rightMouseDown]
        ) { [weak self] _ in
            if let popover = self?.popover, popover.isShown {
                popover.performClose(nil)
            }
        }
    }

    // MARK: - Toggle

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }

        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    // MARK: - Paste

    private func closeAndPaste() {
        let targetAppName = previousApp?.localizedName ?? ""

        popover.performClose(nil)

        guard !targetAppName.isEmpty else { return }

        // Run AppleScript off the main thread to avoid blocking the UI.
        // `tell process "<name>"` targets the app explicitly rather than relying on
        // whichever app is frontmost at the moment System Events processes the request.
        DispatchQueue.global(qos: .userInteractive).async {
            Thread.sleep(forTimeInterval: 0.15)

            let source = """
                tell application "\(targetAppName)" to activate
                delay 0.15
                tell application "System Events"
                    tell process "\(targetAppName)"
                        keystroke "v" using command down
                    end tell
                end tell
            """
            let script = NSAppleScript(source: source)
            var error: NSDictionary?
            script?.executeAndReturnError(&error)
        }
    }
}
