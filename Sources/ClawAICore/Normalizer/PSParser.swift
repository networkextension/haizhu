import Foundation

/// Parses `ps auxww` output into [ProcessInfo].
///
/// Expected header (macOS):
///   USER  PID  %CPU  %MEM  VSZ  RSS  TT  STAT  STARTED  TIME  COMMAND
public enum PSParser {
    public static func parse(_ output: String) -> [ProcessInfo] {
        var result: [ProcessInfo] = []
        let lines = output.split(whereSeparator: \.isNewline)
        guard lines.count > 1 else { return [] }

        for line in lines.dropFirst() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }

            // Split into at most 11 fields — everything after field 10 is COMMAND.
            let fields = splitFirst(n: 10, line: trimmed)
            guard fields.count == 11 else { continue }

            guard
                let pid = Int(fields[1]),
                let cpu = Double(fields[2]),
                let mem = Double(fields[3]),
                let rssKB = Double(fields[5])
            else { continue }

            _ = mem  // not stored; could track as anomaly signal

            let command = fields[10]
            let name = extractProcessName(command: command)

            result.append(ProcessInfo(
                pid: pid,
                name: name,
                user: fields[0],
                cpuPct: cpu,
                rssMB: rssKB / 1024.0,
                command: command
            ))
        }
        return result
    }

    /// Split `line` by whitespace but keep everything after the Nth
    /// whitespace run as the final field. Returns an array of length N+1
    /// when successful.
    private static func splitFirst(n: Int, line: String) -> [String] {
        var fields: [String] = []
        var remaining = Substring(line)
        for _ in 0..<n {
            remaining = remaining.drop(while: { $0 == " " || $0 == "\t" })
            guard let wsIdx = remaining.firstIndex(where: { $0 == " " || $0 == "\t" }) else {
                return []  // malformed
            }
            fields.append(String(remaining[..<wsIdx]))
            remaining = remaining[wsIdx...]
        }
        remaining = remaining.drop(while: { $0 == " " || $0 == "\t" })
        fields.append(String(remaining))
        return fields
    }

    private static func extractProcessName(command: String) -> String {
        // Take the basename of the first token, strip arguments.
        let first = command.split(separator: " ").first.map(String.init) ?? command
        if let slash = first.lastIndex(of: "/") {
            return String(first[first.index(after: slash)...])
        }
        return first
    }
}
