import Foundation

/// Hand-rolled heuristics that flag suspicious state BEFORE it hits the LLM.
/// These are intentionally simple and explainable — we want the model to
/// reason from a small set of strong signals, not guess from raw data.
public enum AnomalyDetector {
    public static func detect(processes: [ProcessInfo], network: NetworkInfo) -> [Anomaly] {
        var out: [Anomaly] = []

        // High CPU
        for p in processes where p.cpuPct >= 80 {
            out.append(Anomaly(
                kind: .highCPU,
                ref: "pid:\(p.pid)",
                score: min(1.0, p.cpuPct / 100.0),
                note: "\(p.name) is using \(String(format: "%.1f", p.cpuPct))% CPU"
            ))
        }

        // High memory (>2 GB RSS)
        for p in processes where p.rssMB >= 2_048 {
            out.append(Anomaly(
                kind: .highMemory,
                ref: "pid:\(p.pid)",
                score: min(1.0, p.rssMB / 8_192.0),
                note: "\(p.name) holds \(String(format: "%.0f", p.rssMB)) MB RSS"
            ))
        }

        // Privileged processes exposing network listeners on non-standard ports
        for listener in network.listeners {
            if listener.port >= 10_000, listener.addr == "*" || listener.addr == "0.0.0.0" {
                out.append(Anomaly(
                    kind: .suspiciousListener,
                    ref: "port:\(listener.port)",
                    score: 0.5,
                    note: "Process \(listener.processName ?? "?") listens on 0.0.0.0:\(listener.port)"
                ))
            }
        }

        // Many TIME_WAIT — classic symptom of port churn / proxy thrash
        let timeWaitCount = network.connections.filter { $0.state == .timeWait }.count
        if timeWaitCount >= 200 {
            out.append(Anomaly(
                kind: .manyTimeWait,
                ref: "state:TIME_WAIT",
                score: min(1.0, Double(timeWaitCount) / 1_000.0),
                note: "\(timeWaitCount) TCP connections in TIME_WAIT"
            ))
        }

        return out
    }
}
