import ApplicationServices
import Foundation

/// Append-only log for **deepCopy only**: this process’s lifecycle, Accessibility trust, UI (popover/menu/hotkey),
/// and synthetic key injection **outcomes**. Does not record other apps’ names, PIDs, clipboard text, or clip sizes.
enum ActivityLogger {
    private static let queue = DispatchQueue(label: "com.yadavdeepankar.deepcopy.activitylog")
    private static var didLogSessionBanner = false

    /// `~/Library/Application Support/com.yadavdeepankar.deepcopy/activity.log`
    static var logFileURL: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let folder = support.appendingPathComponent("com.yadavdeepankar.deepcopy", isDirectory: true)
        return folder.appendingPathComponent("activity.log")
    }

    static func log(_ event: String, metadata: [String: String] = [:]) {
        #if DEBUG
        assert(event.hasPrefix("deepcopy_"), "ActivityLogger: event names must use deepcopy_ prefix only")
        #endif
        queue.async {
            ensureDirectoryExists()
            if !didLogSessionBanner {
                didLogSessionBanner = true
                writeSessionBanner()
            }
            let ts = ISO8601DateFormatter().string(from: Date())
            let meta = metadata.isEmpty
                ? ""
                : " | " + metadata.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
            appendLine("[\(ts)] \(event)\(meta)\n")
        }
    }

    private static func ensureDirectoryExists() {
        let dir = logFileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    }

    private static func writeSessionBanner() {
        let ver = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        let bundle = Bundle.main.bundlePath
        let ax = AXIsProcessTrusted() ? "true" : "false"
        let pid = "\(ProcessInfo.processInfo.processIdentifier)"
        let lines = """
        \n
        ========== deepCopy-only activity log ==========
        time=\(ISO8601DateFormatter().string(from: Date()))
        pid=\(pid)
        version=\(ver) (\(build))
        bundlePath=\(bundle)
        AXIsProcessTrusted=\(ax)
        logFile=\(logFileURL.path)
        ======================================

        """
        appendLine(lines)
    }

    private static func appendLine(_ string: String) {
        guard let data = string.data(using: .utf8) else { return }
        let path = logFileURL.path
        if FileManager.default.fileExists(atPath: path) {
            guard let fh = try? FileHandle(forWritingTo: logFileURL) else { return }
            defer { try? fh.close() }
            _ = try? fh.seekToEnd()
            try? fh.write(contentsOf: data)
        } else {
            FileManager.default.createFile(atPath: path, contents: data)
        }
    }
}
