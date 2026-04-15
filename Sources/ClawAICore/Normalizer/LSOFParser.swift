import Foundation

/// Parses `lsof -nP -i` output. Handles both LISTEN-only and general cases.
///
/// Expected header:
///   COMMAND  PID  USER  FD  TYPE  DEVICE  SIZE/OFF  NODE  NAME
///
/// NAME examples:
///   *:49152 (LISTEN)
///   192.168.1.2:52345->1.2.3.4:443 (ESTABLISHED)
///   127.0.0.1:631 (LISTEN)
public enum LSOFParser {
    public static func parseListeners(_ output: String) -> [Listener] {
        parse(output).compactMap { entry -> Listener? in
            guard entry.state == .listen else { return nil }
            return Listener(
                proto: entry.proto,
                addr: entry.localAddr,
                port: entry.localPort,
                pid: entry.pid,
                processName: entry.processName
            )
        }
    }

    public static func parseConnections(_ output: String) -> [Connection] {
        parse(output)
    }

    private static func parse(_ output: String) -> [Connection] {
        var results: [Connection] = []
        let lines = output.split(whereSeparator: \.isNewline)
        guard lines.count > 1 else { return [] }

        for line in lines.dropFirst() {
            let fields = line.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
            guard fields.count >= 9 else { continue }

            let command = fields[0]
            guard let pid = Int(fields[1]) else { continue }
            let type = fields[4]  // IPv4 / IPv6
            _ = type

            // NODE is usually the protocol: TCP / UDP
            let nodeIdx = 7
            let proto: Connection.Proto
            switch fields[nodeIdx].uppercased() {
            case "TCP": proto = .tcp
            case "UDP": proto = .udp
            default:    proto = .unknown
            }

            // NAME is the rest of the line from field 8 onward
            let nameParts = fields[8...].joined(separator: " ")
            guard let parsed = parseName(nameParts, proto: proto) else { continue }

            results.append(Connection(
                proto: parsed.proto,
                localAddr: parsed.localAddr,
                localPort: parsed.localPort,
                remoteAddr: parsed.remoteAddr,
                remotePort: parsed.remotePort,
                state: parsed.state,
                pid: pid,
                processName: command
            ))
        }
        return results
    }

    private struct NameParts {
        var proto: Connection.Proto
        var localAddr: String
        var localPort: Int
        var remoteAddr: String?
        var remotePort: Int?
        var state: Connection.State
    }

    private static func parseName(_ name: String, proto: Connection.Proto) -> NameParts? {
        var state: Connection.State = .other
        var body = name

        if let lp = body.firstIndex(of: "("), let rp = body.lastIndex(of: ")"), lp < rp {
            let stateStr = String(body[body.index(after: lp)..<rp])
            state = Connection.State(rawValue: stateStr) ?? .other
            body = String(body[..<lp]).trimmingCharacters(in: .whitespaces)
        }

        let (local, remote) = splitEndpoints(body)
        guard let (la, lp) = parseEndpoint(local) else { return nil }
        var ra: String? = nil
        var rp: Int? = nil
        if let remote = remote, let parsed = parseEndpoint(remote) {
            ra = parsed.0
            rp = parsed.1
        }

        return NameParts(
            proto: proto,
            localAddr: la,
            localPort: lp,
            remoteAddr: ra,
            remotePort: rp,
            state: state
        )
    }

    private static func splitEndpoints(_ s: String) -> (String, String?) {
        if let arrow = s.range(of: "->") {
            return (String(s[..<arrow.lowerBound]), String(s[arrow.upperBound...]))
        }
        return (s, nil)
    }

    private static func parseEndpoint(_ s: String) -> (String, Int)? {
        // IPv6 form: [::1]:8080 ; IPv4 form: 127.0.0.1:8080 or *:8080
        let trimmed = s.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("[") {
            guard let rb = trimmed.firstIndex(of: "]") else { return nil }
            let addr = String(trimmed[trimmed.index(after: trimmed.startIndex)..<rb])
            let afterBracket = trimmed.index(after: rb)
            guard afterBracket < trimmed.endIndex, trimmed[afterBracket] == ":" else { return nil }
            let portStr = trimmed[trimmed.index(after: afterBracket)...]
            return Int(portStr).map { (addr, $0) }
        }
        guard let colon = trimmed.lastIndex(of: ":") else { return nil }
        let addr = String(trimmed[..<colon])
        let portStr = trimmed[trimmed.index(after: colon)...]
        guard let port = Int(portStr) else { return nil }
        return (addr, port)
    }
}
