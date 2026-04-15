import XCTest
@testable import ClawAICore

final class LSOFParserTests: XCTestCase {
    func testParsesListeners() {
        let out = """
COMMAND     PID  USER   FD   TYPE             DEVICE SIZE/OFF NODE NAME
rapportd    500 apple    5u  IPv4 0xabcdef0011223344      0t0  TCP *:49152 (LISTEN)
sshd      78900 root     3u  IPv6 0xabcdef0011223345      0t0  TCP *:22 (LISTEN)
Safari     5123 apple   45u  IPv4 0xabcdef0011223346      0t0  TCP 192.168.1.24:52345->17.253.144.10:443 (ESTABLISHED)
"""
        let listeners = LSOFParser.parseListeners(out)
        XCTAssertEqual(listeners.count, 2)

        let rapport = listeners[0]
        XCTAssertEqual(rapport.port, 49152)
        XCTAssertEqual(rapport.processName, "rapportd")
        XCTAssertEqual(rapport.pid, 500)
        XCTAssertEqual(rapport.proto, .tcp)

        let ssh = listeners[1]
        XCTAssertEqual(ssh.port, 22)
        XCTAssertEqual(ssh.processName, "sshd")
    }

    func testParsesEstablishedConnection() {
        let out = """
COMMAND     PID  USER   FD   TYPE             DEVICE SIZE/OFF NODE NAME
Safari     5123 apple   45u  IPv4 0xabcdef0011223346      0t0  TCP 192.168.1.24:52345->17.253.144.10:443 (ESTABLISHED)
"""
        let conns = LSOFParser.parseConnections(out)
        XCTAssertEqual(conns.count, 1)
        let c = conns[0]
        XCTAssertEqual(c.localAddr, "192.168.1.24")
        XCTAssertEqual(c.localPort, 52345)
        XCTAssertEqual(c.remoteAddr, "17.253.144.10")
        XCTAssertEqual(c.remotePort, 443)
        XCTAssertEqual(c.state, .established)
    }
}
