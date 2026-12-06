import AppKit

enum AppleScriptError: Error {
    case notRunning
    case scriptFailed(String)
    case unexpectedResult
}

/// Runs AppleScript for the media players. Every call wakes the target app, so callers keep scripts short and
/// run them on demand, never on a tight schedule.
enum AppleScriptRunner {
    static func isRunning(_ bundleIdentifier: String) -> Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).isEmpty
    }

    /// NSAppleScript is used on the main thread; the timeout keeps a hung app from blocking the UI for long.
    static func run(_ source: String, timeout seconds: Int = 2) throws -> NSAppleEventDescriptor {
        let timedSource = "with timeout of \(seconds) seconds\n\(source)\nend timeout"
        guard let script = NSAppleScript(source: timedSource) else {
            throw AppleScriptError.scriptFailed("Could not compile script")
        }
        var errorInfo: NSDictionary?
        let result = script.executeAndReturnError(&errorInfo)
        if let errorInfo {
            throw AppleScriptError.scriptFailed(errorInfo[NSAppleScript.errorMessage] as? String ?? "Unknown error")
        }
        return result
    }

    /// Escapes text for use inside an AppleScript string literal.
    static func quoted(_ text: String) -> String {
        "\"" + text.replacing("\\", with: "\\\\").replacing("\"", with: "\\\"") + "\""
    }
}
