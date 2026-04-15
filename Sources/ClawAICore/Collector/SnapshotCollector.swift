import Foundation

/// Orchestrates a system snapshot: runs the whitelisted commands,
/// routes output through the parsers, and computes anomalies.
public struct SnapshotCollector: Sendable {
    public let shell: ShellRunner

    public init(shell: ShellRunner = ShellRunner()) {
        self.shell = shell
    }

    public func collect() throws -> SystemSnapshot {
        let psOut = (try? shell.run("ps", args: ["auxww"])) ?? ""
        let lsofOut = (try? shell.run("lsof", args: ["-nP", "-iTCP", "-sTCP:LISTEN"])) ?? ""
        let netstatOut = (try? shell.run("netstat", args: ["-anp", "tcp"])) ?? ""
        let uptimeOut = (try? shell.run("uptime")) ?? ""
        let swVersOut = (try? shell.run("sw_vers")) ?? ""

        let host = HostInfo(
            os: UptimeParser.extractOS(swVers: swVersOut),
            uptimeSec: UptimeParser.extractUptimeSeconds(uptimeOut),
            loadAvg: UptimeParser.extractLoadAvg(uptimeOut)
        )

        let processes = PSParser.parse(psOut)
        let listeners = LSOFParser.parseListeners(lsofOut)
        let connections = NetstatParser.parse(netstatOut)

        let network = NetworkInfo(connections: connections, listeners: listeners)
        let anomalies = AnomalyDetector.detect(processes: processes, network: network)

        return SystemSnapshot(
            host: host,
            processes: processes,
            network: network,
            anomalies: anomalies,
            rawExcerpts: [
                "ps": String(psOut.prefix(4_000)),
                "lsof": String(lsofOut.prefix(4_000)),
                "netstat": String(netstatOut.prefix(4_000)),
            ]
        )
    }
}

enum UptimeParser {
    /// `uptime` output on macOS looks like:
    ///   12:34  up 3 days, 4:56, 2 users, load averages: 1.20 1.10 0.95
    static func extractLoadAvg(_ output: String) -> [Double] {
        guard let range = output.range(of: "load averages:") ?? output.range(of: "load average:") else {
            return []
        }
        let tail = output[range.upperBound...]
        return tail
            .split(whereSeparator: { $0 == " " || $0 == "," || $0 == "\n" })
            .compactMap { Double($0) }
            .prefix(3)
            .map { $0 }
    }

    static func extractUptimeSeconds(_ output: String) -> Int {
        // Best-effort: parse "up X days, H:MM" or "up H:MM".
        guard let upRange = output.range(of: " up ") else { return 0 }
        let afterUp = output[upRange.upperBound...]
        guard let commaRange = afterUp.range(of: ",") else { return 0 }
        let chunk = String(afterUp[..<commaRange.lowerBound])

        var total = 0
        let parts = chunk.split(separator: " ")
        for (idx, token) in parts.enumerated() {
            if token == "days" || token == "day",
               idx > 0, let days = Int(parts[idx - 1]) {
                total += days * 86_400
            }
            if token.contains(":") {
                let hm = token.split(separator: ":")
                if hm.count == 2, let h = Int(hm[0]), let m = Int(hm[1]) {
                    total += h * 3_600 + m * 60
                }
            }
        }
        return total
    }

    static func extractOS(swVers: String) -> String {
        var product = "macOS"
        var version = ""
        for line in swVers.split(whereSeparator: \.isNewline) {
            if line.hasPrefix("ProductName:") {
                product = line.replacingOccurrences(of: "ProductName:", with: "").trimmingCharacters(in: .whitespaces)
            } else if line.hasPrefix("ProductVersion:") {
                version = line.replacingOccurrences(of: "ProductVersion:", with: "").trimmingCharacters(in: .whitespaces)
            }
        }
        return version.isEmpty ? product : "\(product) \(version)"
    }
}
