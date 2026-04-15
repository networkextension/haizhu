import XCTest
@testable import ClawAICore

final class PSParserTests: XCTestCase {
    func testParsesStandardPSOutput() throws {
        let out = """
USER   PID %CPU %MEM      VSZ    RSS   TT  STAT STARTED      TIME COMMAND
apple  501  1.2  0.5   412345  65536 s000 S+   12:34AM   0:01.23 /usr/bin/foo --bar baz
root     1  0.0  0.1    98765  16384 ??   Ss    1:23AM   0:12.00 /sbin/launchd
"""
        let processes = PSParser.parse(out)
        XCTAssertEqual(processes.count, 2)

        let foo = processes[0]
        XCTAssertEqual(foo.pid, 501)
        XCTAssertEqual(foo.name, "foo")
        XCTAssertEqual(foo.user, "apple")
        XCTAssertEqual(foo.cpuPct, 1.2, accuracy: 0.001)
        XCTAssertEqual(foo.rssMB, 64.0, accuracy: 0.01)
        XCTAssertTrue(foo.command.contains("--bar"))

        let launchd = processes[1]
        XCTAssertEqual(launchd.pid, 1)
        XCTAssertEqual(launchd.user, "root")
        XCTAssertEqual(launchd.name, "launchd")
    }

    func testIgnoresMalformedLines() {
        let out = """
USER   PID %CPU %MEM      VSZ    RSS   TT  STAT STARTED      TIME COMMAND
garbage
apple  501  1.2  0.5   412345  65536 s000 S+   12:34AM   0:01.23 /usr/bin/foo
"""
        let processes = PSParser.parse(out)
        XCTAssertEqual(processes.count, 1)
        XCTAssertEqual(processes.first?.pid, 501)
    }
}
