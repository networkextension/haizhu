import Foundation

public enum ShellError: Error, Equatable {
    case notAllowed(String)
    case executionFailed(Int32, String)
    case timeout
    case launchFailed(String)
}

/// Whitelisted shell command runner. Only commands explicitly in
/// `allowedCommands` can be invoked. All executions have a hard timeout
/// and a max output size. This is the ONLY path from ClawAI to the shell.
public struct ShellRunner: Sendable {
    public static let allowedCommands: Set<String> = [
        "ps", "lsof", "netstat", "route", "ifconfig",
        "sysctl", "uptime", "uname", "sw_vers", "scutil",
        "ping", "nslookup", "dig", "arp", "ndp",
    ]

    public static let maxOutputBytes = 256 * 1024  // 256 KB

    public init() {}

    public func run(
        _ command: String,
        args: [String] = [],
        timeout: TimeInterval = 10
    ) throws -> String {
        guard Self.allowedCommands.contains(command) else {
            throw ShellError.notAllowed(command)
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = [command] + args

        let pipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = pipe
        process.standardError = errPipe

        do {
            try process.run()
        } catch {
            throw ShellError.launchFailed(error.localizedDescription)
        }

        // Simple timeout via a DispatchWorkItem.
        let timeoutItem = DispatchWorkItem {
            if process.isRunning {
                process.terminate()
            }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: timeoutItem)

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        timeoutItem.cancel()

        if process.terminationStatus != 0 {
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            let errStr = String(data: errData, encoding: .utf8) ?? ""
            // Graceful: commands like `ping` may exit non-zero but still
            // produce useful output. Return what we got if non-empty.
            if data.isEmpty {
                throw ShellError.executionFailed(process.terminationStatus, errStr)
            }
        }

        let bounded = data.prefix(Self.maxOutputBytes)
        return String(data: bounded, encoding: .utf8) ?? ""
    }
}
