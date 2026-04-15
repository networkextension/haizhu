import Foundation

/// Deterministic, offline LLM stand-in for demos and tests.
///
/// Inspects the user prompt for known signals (lsof / ps / high_cpu / etc.)
/// and emits a structured, senior-engineer-flavoured explanation.
/// Replace with `MLXLLMRunner` for real inference — same protocol.
public struct MockLLMRunner: LLMRunner {
    public var streamChunkDelayMS: UInt64

    public init(streamChunkDelayMS: UInt64 = 18) {
        self.streamChunkDelayMS = streamChunkDelayMS
    }

    public func complete(_ request: LLMRequest) async throws -> String {
        Self.respond(to: request.userPrompt)
    }

    public func stream(_ request: LLMRequest) -> AsyncThrowingStream<String, Error> {
        let full = Self.respond(to: request.userPrompt)
        let delay = streamChunkDelayMS
        return AsyncThrowingStream { continuation in
            Task {
                // Stream ~6-char chunks so the UI feels like real token streaming.
                var idx = full.startIndex
                while idx < full.endIndex {
                    let end = full.index(idx, offsetBy: 6, limitedBy: full.endIndex) ?? full.endIndex
                    continuation.yield(String(full[idx..<end]))
                    idx = end
                    try? await Task.sleep(nanoseconds: delay * 1_000_000)
                }
                continuation.finish()
            }
        }
    }

    // MARK: - Canned responses

    static func respond(to userPrompt: String) -> String {
        let p = userPrompt.lowercased()

        if p.contains("lsof") && p.contains("443") {
            return explainLSOF443
        }
        if p.contains("lsof") {
            return explainLSOFGeneric
        }
        if p.contains("wireguard") || p.contains("vpn") {
            return diagnoseWireGuard
        }
        if p.contains("ssh") && (p.contains("drop") || p.contains("disconnect")) {
            return diagnoseSSH
        }
        if p.contains("slow") || p.contains("latency") {
            return diagnoseNetworkSlow
        }
        if p.contains("high_cpu") || p.contains("cpu") {
            return diagnoseHighCPU
        }
        return genericExplain
    }

    // These responses mimic the shape a real prompt template produces:
    // a short summary, a findings list, and (when relevant) suggestion blocks
    // that PromptBuilder/ResponseParser can parse into Suggestion cards.

    private static let explainLSOF443 = """
SUMMARY: A single user-level process holds an outbound TCP/443 connection. This is the normal shape of an HTTPS client session — there's nothing inherently suspicious here, but a few details are worth checking.

FINDINGS:
- The process owns an IPv4 socket in ESTABLISHED state, meaning the TLS handshake has already completed and data can flow in both directions.
- 443/tcp on the remote side indicates HTTPS. The local ephemeral port will be above 49152 on macOS by default.
- File descriptor 'u' marks the socket as open for read+write, which is expected for a two-way TLS stream.

NEXT STEPS:
- If you want to see the remote peer's identity, run the command below to resolve the IP and inspect the certificate.
- If the process name is unfamiliar, check its code signature with `codesign -dv --verbose=4 <path>`.

SUGGEST:
title: Identify the remote TLS peer
command: openssl s_client -connect <remote_ip>:443 -servername <host> </dev/null 2>/dev/null | openssl x509 -noout -subject -issuer
rationale: Fetches and prints the server certificate subject and issuer so you can confirm who the process is actually talking to.
risk: low
rollback: (read-only, nothing to roll back)
"""

    private static let explainLSOFGeneric = """
SUMMARY: The lsof output shows a set of open network sockets held by user processes. None of the entries look structurally unusual — each has a valid protocol, local endpoint, and owning PID.

FINDINGS:
- All listed sockets are TCP/IPv4; no UDP or raw sockets are in the sample.
- Sockets in LISTEN state expose services to other hosts, while ESTABLISHED sockets represent active client sessions.
- The owning process names match the expected binaries from /usr/bin and /Applications.

NEXT STEPS:
- For any LISTEN sockets, confirm the bind address: '*' or '0.0.0.0' means the service is reachable from the network, while '127.0.0.1' is loopback-only.
- If a PID is unfamiliar, `ps -p <pid> -o pid,ppid,user,command` will print the full invocation.
"""

    private static let diagnoseWireGuard = """
SUMMARY: The symptom is WireGuard instability — likely one of three classes: path-MTU mismatch, handshake timeouts due to NAT/UDP blocking, or a keepalive gap that lets the peer's NAT mapping expire.

FINDINGS:
- UDP is stateless, so intermediate NAT devices must be refreshed periodically via PersistentKeepalive (typical value: 25 seconds).
- Fragmentation of the outer UDP packet kills throughput on links with a lower MTU than the default 1500. WireGuard adds 60 bytes of overhead (80 for IPv6).
- If the handshake succeeds but data stops flowing after ~10 minutes, the rekey timer or a stateful firewall mid-path is the usual culprit.

NEXT STEPS:
- Set PersistentKeepalive if you are behind NAT.
- Lower the tunnel MTU to 1380 and re-test throughput.
- Capture a short tcpdump of UDP/51820 on both ends; missing inbound packets point at the remote firewall.

SUGGEST:
title: Add NAT keepalive on the WireGuard peer
command: sudo wg set utun4 peer <PEER_PUBKEY> persistent-keepalive 25
rationale: Forces WireGuard to emit a small UDP frame every 25s so intermediate NAT mappings stay open. This is the standard fix for client-side NAT timeout.
risk: low
rollback: sudo wg set utun4 peer <PEER_PUBKEY> persistent-keepalive 0

SUGGEST:
title: Lower tunnel MTU
command: sudo ifconfig utun4 mtu 1380
rationale: Avoids fragmentation on links with MTU < 1500. Restored on next interface bring-up.
risk: low
rollback: sudo ifconfig utun4 mtu 1420
"""

    private static let diagnoseSSH = """
SUMMARY: Session drops during idle periods are almost always TCP keepalive / NAT-timeout issues rather than server-side problems.

FINDINGS:
- Many home routers and corporate NATs silently evict TCP mappings after 5–15 minutes of idleness.
- macOS ssh does not send application-layer keepalives unless ServerAliveInterval is set.
- If the server side has ClientAliveInterval = 0, the endpoint stays silent and the NAT drop goes undetected.

NEXT STEPS:
- Add ServerAliveInterval to your ssh client config for the host and retry.
- Verify nothing on the server's PAM or sshd_config is limiting session duration.

SUGGEST:
title: Keep the ssh session alive
command: printf '\\nHost *\\n  ServerAliveInterval 30\\n  ServerAliveCountMax 4\\n' >> ~/.ssh/config
rationale: Sends a null packet every 30s so intermediate NATs keep the mapping open and dead connections are detected within ~2 minutes.
risk: low
rollback: edit ~/.ssh/config and remove the added lines
"""

    private static let diagnoseNetworkSlow = """
SUMMARY: 'Slow network' resolves into one of: DNS latency, link-layer loss, TCP retransmits, or a saturated uplink. Each has a distinct signature.

FINDINGS:
- DNS issues usually show up as a multi-second delay before any traffic leaves the host — first byte slow, sustained throughput fine.
- Link loss appears as retransmits in `netstat -s -p tcp` growing over time.
- Saturation is visible as queueing delay on `ping` to the default gateway rising under load.

NEXT STEPS:
- Run `dig +tries=1 +time=2 example.com` twice and compare timings.
- Watch `netstat -s -p tcp` before and after a 30s transfer.
"""

    private static let diagnoseHighCPU = """
SUMMARY: A process is consuming a large share of CPU. Before killing anything, identify whether the spike is a legitimate workload or a runaway.

FINDINGS:
- High CPU with matching high I/O usually means legitimate work.
- High CPU with flat I/O means a tight loop — frequently a parsing bug, infinite retry, or a stuck worker.
- Check the parent PID; daemons restarted by launchd will reappear after a kill.

NEXT STEPS:
- Use `sample <pid> 5` to capture a 5-second stack trace — the hot function tells you immediately which category this is.
"""

    private static let genericExplain = """
SUMMARY: ClawAI received the input but didn't recognise a specific scenario in this mock build.

FINDINGS:
- The mock LLM only covers a handful of demo flows. Wire in a real model backend to expand coverage.

NEXT STEPS:
- Try one of the built-in symptoms: 'wireguard flapping', 'ssh dropping', 'network slow', 'high_cpu'.
"""
}
