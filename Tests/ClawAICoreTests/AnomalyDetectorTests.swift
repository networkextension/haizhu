import XCTest
@testable import ClawAICore

final class AnomalyDetectorTests: XCTestCase {
    func testFlagsHighCPU() {
        let procs = [
            ProcessInfo(pid: 100, name: "runaway", user: "apple", cpuPct: 95.0, rssMB: 100, command: "runaway"),
            ProcessInfo(pid: 101, name: "quiet", user: "apple", cpuPct: 1.0, rssMB: 20, command: "quiet"),
        ]
        let anomalies = AnomalyDetector.detect(processes: procs, network: NetworkInfo())
        XCTAssertEqual(anomalies.count, 1)
        XCTAssertEqual(anomalies[0].kind, .highCPU)
        XCTAssertTrue(anomalies[0].ref.contains("100"))
    }

    func testFlagsSuspiciousListener() {
        let listeners = [
            Listener(proto: .tcp, addr: "*", port: 54321, pid: 200, processName: "weird"),
            Listener(proto: .tcp, addr: "127.0.0.1", port: 8080, pid: 201, processName: "ok"),
        ]
        let network = NetworkInfo(connections: [], listeners: listeners)
        let anomalies = AnomalyDetector.detect(processes: [], network: network)
        XCTAssertEqual(anomalies.filter { $0.kind == .suspiciousListener }.count, 1)
    }

    func testFlagsManyTimeWait() {
        let conns = (0..<300).map { i in
            Connection(proto: .tcp, localAddr: "127.0.0.1", localPort: 10_000 + i, state: .timeWait)
        }
        let anomalies = AnomalyDetector.detect(processes: [], network: NetworkInfo(connections: conns))
        XCTAssertEqual(anomalies.filter { $0.kind == .manyTimeWait }.count, 1)
    }
}
