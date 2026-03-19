import AppKit
import SwiftUI
import HotKey
import Foundation

// #region agent log
private let kDebugLogPath = "/Users/deepankar/workspace/github.com/YadavDeepankar/advanceCopy/.cursor/debug-b34ca4.log"
private func debugLog(_ message: String, _ data: [String: String] = [:], hypothesisId: String = "", location: String = "") {
    let ts = Int(Date().timeIntervalSince1970 * 1000)
    var obj: [String: Any] = ["sessionId": "b34ca4", "timestamp": ts, "location": location, "message": message, "hypothesisId": hypothesisId]
    if !data.isEmpty { obj["data"] = data }
    if let json = try? JSONSerialization.data(withJSONObject: obj), let line = String(data: json, encoding: .utf8) {
        let h = FileHandle(forWritingAtPath: kDebugLogPath) ?? { FileManager.default.createFile(atPath: kDebugLogPath, contents: nil); return FileHandle(forWritingAtPath: kDebugLogPath)! }()
        h.seekToEndOfFile(); h.write((line + "\n").data(using: .utf8)!); h.closeFile()
    }
}
// #endregion

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var hotKey: HotKey?
    private let clipboardManager = ClipboardManager()
    private var eventMonitor: Any?
    private var previousApp: NSRunningApplication?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        setupPopover()
        setupHotKey()
        setupEventMonitor()
        setupAppTracker()

        clipboardManager.onPasteRequested = { [weak self] in
            self?.closeAndPaste()
        }
    }

    // MARK: - Status Bar

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.image = NSImage(
                systemSymbolName: "doc.on.clipboard",
                accessibilityDescription: "AdvanceCopy"
            )
            button.action = #selector(togglePopover)
            button.target = self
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
        guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        let isSelf = app.processIdentifier == ProcessInfo.processInfo.processIdentifier
        // #region agent log
        debugLog("appDidActivate", [
            "appName": app.localizedName ?? "nil",
            "pid": "\(app.processIdentifier)",
            "isSelf": "\(isSelf)",
            "prevBefore": previousApp?.localizedName ?? "nil"
        ], hypothesisId: "H1,H4", location: "AppDelegate.swift:appDidActivate")
        // #endregion
        guard !isSelf else { return }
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

    // MARK: - Paste Simulation

    private func closeAndPaste() {
        // #region agent log
        let prevName = previousApp?.localizedName ?? "nil"
        let prevPid = previousApp?.processIdentifier ?? -1
        let prevTerminated = previousApp?.isTerminated ?? true
        let frontmost = NSWorkspace.shared.frontmostApplication
        debugLog("closeAndPaste:entry", [
            "previousApp": prevName,
            "previousPid": "\(prevPid)",
            "previousTerminated": "\(prevTerminated)",
            "frontmostApp": frontmost?.localizedName ?? "nil",
            "frontmostPid": "\(frontmost?.processIdentifier ?? -1)"
        ], hypothesisId: "H1,H2,H5", location: "AppDelegate.swift:closeAndPaste")
        // #endregion

        popover.performClose(nil)

        // Reactivate the app the user was in before opening the popover
        let activateResult = previousApp?.activate() ?? false
        // #region agent log
        debugLog("closeAndPaste:afterActivate", [
            "activateResult": "\(activateResult)",
            "previousApp": prevName
        ], hypothesisId: "H2", location: "AppDelegate.swift:closeAndPaste")
        // #endregion

        // Delay to let the target app regain focus before simulating Cmd+V
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            // #region agent log
            let frontmostAtPaste = NSWorkspace.shared.frontmostApplication
            let pbContentAtPaste = NSPasteboard.general.string(forType: .string) ?? "<nil>"
            debugLog("closeAndPaste:beforePaste", [
                "frontmostAtPaste": frontmostAtPaste?.localizedName ?? "nil",
                "frontmostPid": "\(frontmostAtPaste?.processIdentifier ?? -1)",
                "pasteboardContent": String(pbContentAtPaste.prefix(50)),
                "pasteboardChangeCount": "\(NSPasteboard.general.changeCount)"
            ], hypothesisId: "H3,H11", location: "AppDelegate.swift:closeAndPaste:delayed")
            // #endregion
            self.simulatePaste()
        }
    }

    private func simulatePaste() {
        // H10 fix: Use nil source (stateless, independent event) to avoid HID pipeline feedback,
        // and post at .cgSessionEventTap to bypass HID-level routing issues
        let keyDown = CGEvent(keyboardEventSource: nil, virtualKey: 0x09, keyDown: true)
        keyDown?.flags = CGEventFlags.maskCommand

        let keyUp = CGEvent(keyboardEventSource: nil, virtualKey: 0x09, keyDown: false)
        keyUp?.flags = CGEventFlags.maskCommand

        // #region agent log
        debugLog("simulatePaste:posted", [
            "keyDownNil": "\(keyDown == nil)",
            "keyUpNil": "\(keyUp == nil)",
            "flags": "\(keyDown?.flags.rawValue ?? 0)",
            "tapLevel": "cgSessionEventTap",
            "source": "nil"
        ], hypothesisId: "H10", location: "AppDelegate.swift:simulatePaste")
        // #endregion

        keyDown?.post(tap: .cgSessionEventTap)
        keyUp?.post(tap: .cgSessionEventTap)
    }
}
