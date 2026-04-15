import Foundation

/// Normalized system snapshot. This is the JSON shape the LLM consumes —
/// the whole point of the Normalizer layer is to turn heterogeneous shell
/// output into this struct so prompts stay small and hallucination-resistant.
public struct SystemSnapshot: Codable, Equatable, Sendable {
    public var snapshotId: String
    public var timestamp: Date
    public var host: HostInfo
    public var processes: [ProcessInfo]
    public var network: NetworkInfo
    public var anomalies: [Anomaly]
    /// Short, truncated raw excerpts so the model can quote source text
    /// without blowing context. Keyed by command name.
    public var rawExcerpts: [String: String]

    public init(
        snapshotId: String = UUID().uuidString,
        timestamp: Date = Date(),
        host: HostInfo,
        processes: [ProcessInfo] = [],
        network: NetworkInfo = NetworkInfo(),
        anomalies: [Anomaly] = [],
        rawExcerpts: [String: String] = [:]
    ) {
        self.snapshotId = snapshotId
        self.timestamp = timestamp
        self.host = host
        self.processes = processes
        self.network = network
        self.anomalies = anomalies
        self.rawExcerpts = rawExcerpts
    }
}

public struct HostInfo: Codable, Equatable, Sendable {
    public var os: String
    public var uptimeSec: Int
    public var loadAvg: [Double]

    public init(os: String = "", uptimeSec: Int = 0, loadAvg: [Double] = []) {
        self.os = os
        self.uptimeSec = uptimeSec
        self.loadAvg = loadAvg
    }
}

public struct ProcessInfo: Codable, Equatable, Sendable {
    public var pid: Int
    public var name: String
    public var user: String
    public var cpuPct: Double
    public var rssMB: Double
    public var command: String

    public init(pid: Int, name: String, user: String, cpuPct: Double, rssMB: Double, command: String) {
        self.pid = pid
        self.name = name
        self.user = user
        self.cpuPct = cpuPct
        self.rssMB = rssMB
        self.command = command
    }
}

public struct NetworkInfo: Codable, Equatable, Sendable {
    public var connections: [Connection]
    public var listeners: [Listener]

    public init(connections: [Connection] = [], listeners: [Listener] = []) {
        self.connections = connections
        self.listeners = listeners
    }
}

public struct Connection: Codable, Equatable, Sendable {
    public enum Proto: String, Codable, Sendable { case tcp, udp, unknown }
    public enum State: String, Codable, Sendable {
        case established = "ESTABLISHED"
        case listen = "LISTEN"
        case closeWait = "CLOSE_WAIT"
        case timeWait = "TIME_WAIT"
        case synSent = "SYN_SENT"
        case synRecv = "SYN_RECV"
        case finWait = "FIN_WAIT"
        case other = "OTHER"
    }

    public var proto: Proto
    public var localAddr: String
    public var localPort: Int
    public var remoteAddr: String?
    public var remotePort: Int?
    public var state: State
    public var pid: Int?
    public var processName: String?

    public init(
        proto: Proto,
        localAddr: String,
        localPort: Int,
        remoteAddr: String? = nil,
        remotePort: Int? = nil,
        state: State = .other,
        pid: Int? = nil,
        processName: String? = nil
    ) {
        self.proto = proto
        self.localAddr = localAddr
        self.localPort = localPort
        self.remoteAddr = remoteAddr
        self.remotePort = remotePort
        self.state = state
        self.pid = pid
        self.processName = processName
    }
}

public struct Listener: Codable, Equatable, Sendable {
    public var proto: Connection.Proto
    public var addr: String
    public var port: Int
    public var pid: Int?
    public var processName: String?

    public init(proto: Connection.Proto, addr: String, port: Int, pid: Int? = nil, processName: String? = nil) {
        self.proto = proto
        self.addr = addr
        self.port = port
        self.pid = pid
        self.processName = processName
    }
}

public struct Anomaly: Codable, Equatable, Sendable {
    public enum Kind: String, Codable, Sendable {
        case highCPU = "high_cpu"
        case highMemory = "high_memory"
        case suspiciousListener = "suspicious_listener"
        case manyTimeWait = "many_time_wait"
        case privilegedProcess = "privileged_process"
    }

    public var kind: Kind
    public var ref: String
    public var score: Double  // 0..1
    public var note: String

    public init(kind: Kind, ref: String, score: Double, note: String) {
        self.kind = kind
        self.ref = ref
        self.score = score
        self.note = note
    }
}
