import XCTest
@testable import ClawAICore

final class NetstatParserTests: XCTestCase {
    func testParsesEstablishedAndListen() {
        let out = """
Active Internet connections (including servers)
Proto Recv-Q Send-Q  Local Address          Foreign Address        (state)
tcp4       0      0  192.168.1.2.52345      1.2.3.4.443            ESTABLISHED
tcp4       0      0  *.22                   *.*                    LISTEN
"""
        let conns = NetstatParser.parse(out)
        XCTAssertEqual(conns.count, 2)

        let established = conns[0]
        XCTAssertEqual(established.localAddr, "192.168.1.2")
        XCTAssertEqual(established.localPort, 52345)
        XCTAssertEqual(established.remoteAddr, "1.2.3.4")
        XCTAssertEqual(established.remotePort, 443)
        XCTAssertEqual(established.state, .established)

        let listen = conns[1]
        XCTAssertEqual(listen.localAddr, "*")
        XCTAssertEqual(listen.localPort, 22)
        XCTAssertEqual(listen.state, .listen)
    }
}
