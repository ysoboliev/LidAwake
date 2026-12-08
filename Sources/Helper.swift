import Foundation

/// The root side, Resources/lidawake-helper (its header explains the install), run with `sudo -n`;
/// `exec` also runs plain tools.
enum Helper {
    static let path = "/Library/PrivilegedHelperTools/lidawake-helper"
    private static let sudoers = "/etc/sudoers.d/lidawake"
    private static let bundled = Bundle.main.path(forResource: "lidawake-helper", ofType: nil)!

    /// Installed with its sudoers rule, and the same version as this build's copy.
    static var isInstalled: Bool {
        FileManager.default.fileExists(atPath: sudoers) && FileManager.default.contentsEqual(atPath: path, andPath: bundled)
    }

    /// Keeps the Mac awake; with `end`, the helper's timer job restores sleep then.
    static func keepAwake(until end: Date?) async throws {
        try await exec("/usr/bin/sudo", ["-n", path, "keep-awake"] + (end.map { [String(Int($0.timeIntervalSince1970))] } ?? []))
    }

    static func allowSleep() async throws {
        try await exec("/usr/bin/sudo", ["-n", path, "allow-sleep"])
    }

    /// One-time setup through the admin password dialog (it offers no Touch ID on macOS 27).
    static func install() throws {
        let rule = "\(NSUserName()) ALL=(root) NOPASSWD: \(path)"
        let script = """
            set -e; mkdir -p /Library/PrivilegedHelperTools; \
            install -m 755 -o root -g wheel '\(bundled)' \(path); \
            t=$(mktemp); echo '\(rule)' > $t; visudo -cf $t; install -m 440 -o root -g wheel $t \(sudoers); rm -f $t
            """
        let literal = script.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        var error: NSDictionary?
        NSAppleScript(source: "do shell script \"\(literal)\" with prompt "
            + "\"LidAwake one-time setup, so it can switch sleep with Touch ID.\" with administrator privileges")?
            .executeAndReturnError(&error)
        guard let error else { return }
        if error[NSAppleScript.errorNumber] as? Int == userCanceledErr { throw CancellationError() }
        throw HelperError(errorDescription: error[NSAppleScript.errorMessage] as? String ?? "Setup failed")
    }

    /// Runs a tool without blocking the main thread and returns its stdout; throws its stderr
    /// (or exit code) on failure. The pipes are read after exit, so a child that outlives the tool
    /// must not inherit them: the helper's timer job redirects to /dev/null for exactly this reason.
    @discardableResult
    static func exec(_ tool: String, _ args: [String]) async throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = args
        let stdout = Pipe(), stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr
        let status: Int32 = try await withCheckedThrowingContinuation { done in
            process.terminationHandler = { done.resume(returning: $0.terminationStatus) }
            do { try process.run() } catch { done.resume(throwing: error) }
        }
        guard status == 0 else {
            let message = String(decoding: stderr.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            throw HelperError(errorDescription: message.isEmpty ? "\(tool) failed (exit \(status))" : message)
        }
        return String(decoding: stdout.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    }
}

struct HelperError: LocalizedError {
    let errorDescription: String?
}
