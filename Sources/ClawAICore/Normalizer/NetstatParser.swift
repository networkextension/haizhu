import Foundation

/// Parses `netstat -anp tcp` output (macOS form). Note: macOS uses `.PORT`
/// not `:PORT` in the address fields, and the header line is prefixed
/// with "Active Internet connections".
///
///   Proto  Recv-Q  Send-Q  Local Address       Foreign Address      (state)
///   tcp4   0       0       192.168.1.2.52345   1.2.3.4.443          ESTABLISHED
///   tcp4   0       0       *.22                *.*                  LISTEN
public enum NetstatParser {
    public static func parse(_ output: String) -> [Connection] {
        var results: [Connection] = []
        let lines = output.split(whereSeparator: \.isNewline)
        var inTable = false

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }

            if trimmed.hasPrefix("Proto") {
                inTable = true
                continue
            }
            if !inTable { continue }

            let fields = trimmed.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            guard fields.count >= 5 else { continue }

            let protoStr = fields[0]
            let proto: Connection.Proto
            if protoStr.hasPrefix("tcp") { proto = .tcp }
            else if protoStr.hasPrefix("udp") { proto = .udp }
            else { continue }

            let localStr = fields[3]
            let foreignStr = fields[4]
            let stateStr = fields.count >= 6 ? fields[5] : ""

            guard let local = parseAddr(localStr) else { continue }
            let foreign = parseAddr(foreignStr)

            results.append(Connection(
                proto: proto,
                localAddr: local.addr,
                localPort: local.port,
                remoteAddr: foreign?.addr,
                remotePort: foreign?.port,
                state: Connection.State(rawValue: stateStr) ?? .other
            ))
        }
        return results
    }

    private static func parseAddr(_ s: String) -> (addr: String, port: Int)? {
        // netstat on macOS uses '.' as the port separator, not ':'.
        // Address may be "*" or "::1" (IPv6 with colons) or "192.168.1.2".
        guard let lastDot = s.lastIndex(of: ".") else { return nil }
        let addr = String(s[..<lastDot])
        let portStr = s[s.index(after: lastDot)...]
        if portStr == "*" {
            return (addr, 0)
        }
        guard let port = Int(portStr) else { return nil }
        return (addr, port)
    }
}
