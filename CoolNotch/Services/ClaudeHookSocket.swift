import Foundation

nonisolated enum ClaudeHookSocketError: Error, Equatable {
    /// `sockaddr_un.sun_path` holds 104 bytes on macOS, including the terminating NUL.
    case pathTooLong(byteCount: Int)
    case systemCallFailed(name: String, code: Int32)
}

/// A hook command that has sent its payload and is still running, waiting for an answer.
nonisolated struct ClaudeHookConnection: Hashable, Sendable {
    let serial: UInt64
}

/// What the receiver wants done with the connection a payload arrived on.
nonisolated enum ClaudeHookFollowUp: Sendable {
    /// Nothing to say: the connection closes and the hook command returns at once.
    case finished
    /// The connection stays open until `answer(_:with:)` is called for it.
    case answerPending
}

/// A Unix domain socket that Claude Code's hook command writes to. Each connection carries one hook payload:
/// the client sends the JSON, closes its sending side, and the bytes read up to that point are delivered.
/// A hook that can be answered (a permission request) keeps its connection until the answer is written.
///
/// Cost while no hook fires is one file descriptor and one idle dispatch source; nothing polls. A hook
/// waiting for an answer costs one more descriptor and no source.
/// Stop point: `stop()` cancels every source, closes every descriptor, and removes the socket file.
nonisolated final class ClaudeHookSocket: @unchecked Sendable {
    /// A hook payload includes the tool's input and output, so a large file write can reach megabytes.
    /// Anything beyond this is not a hook payload and the connection is dropped.
    static let maximumPayloadBytes = 8 * 1024 * 1024
    private static let readChunkBytes = 16 * 1024
    private static let pendingConnectionLimit: Int32 = 16

    private struct Connection {
        let source: DispatchSourceRead
        var payload = Data()
    }

    private let path: String
    private let payloadReceived: @Sendable (Data, ClaudeHookConnection) -> ClaudeHookFollowUp
    private let queue = DispatchQueue(label: "\(AppIdentity.bundleIdentifier).claude-hooks", qos: .utility)

    // All of these are only touched on `queue`.
    private var acceptSource: DispatchSourceRead?
    private var connections: [Int32: Connection] = [:]
    private var awaitingAnswer: [ClaudeHookConnection: Int32] = [:]
    private var deliveredCount: UInt64 = 0

    /// `payloadReceived` runs on a private background queue.
    init(path: String, payloadReceived: @escaping @Sendable (Data, ClaudeHookConnection) -> ClaudeHookFollowUp) {
        self.path = path
        self.payloadReceived = payloadReceived
    }

    func start() throws {
        let descriptor = try Self.makeListeningSocket(at: path)
        queue.sync { beginAccepting(on: descriptor) }
    }

    func stop() {
        queue.sync {
            acceptSource?.cancel()
            acceptSource = nil
            connections.values.forEach { $0.source.cancel() }
            connections.removeAll()
            awaitingAnswer.values.forEach { close($0) }
            awaitingAnswer.removeAll()
        }
        unlink(path)
    }

    /// Writes `reply` to the waiting hook command, which prints it for Claude Code, and closes the
    /// connection. Nil closes it with nothing written, which Claude Code reads as "no decision".
    func answer(_ connection: ClaudeHookConnection, with reply: Data?) {
        queue.async { self.finish(connection, reply: reply) }
    }

    // MARK: Listening

    private static func makeListeningSocket(at path: String) throws -> Int32 {
        var address = try socketAddress(for: path)
        let descriptor = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        guard descriptor >= 0 else { throw ClaudeHookSocketError.systemCallFailed(name: "socket", code: errno) }
        do {
            // A socket file left behind by a crash would make bind fail with EADDRINUSE.
            unlink(path)
            let size = socklen_t(MemoryLayout<sockaddr_un>.size)
            let bindResult = withUnsafePointer(to: &address) { pointer in
                pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { bind(descriptor, $0, size) }
            }
            try check(bindResult, "bind")
            // Owner only, and set before listen() so no other local user can ever connect.
            try check(chmod(path, 0o600), "chmod")
            try check(fcntl(descriptor, F_SETFL, O_NONBLOCK), "fcntl")
            try check(listen(descriptor, pendingConnectionLimit), "listen")
            return descriptor
        } catch {
            close(descriptor)
            throw error
        }
    }

    private static func socketAddress(for path: String) throws -> sockaddr_un {
        var address = sockaddr_un()
        let pathBytes = Array(path.utf8)
        guard pathBytes.count < MemoryLayout.size(ofValue: address.sun_path) else {
            throw ClaudeHookSocketError.pathTooLong(byteCount: pathBytes.count)
        }
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: pathBytes) }
        return address
    }

    private static func check(_ result: Int32, _ name: String) throws {
        guard result >= 0 else { throw ClaudeHookSocketError.systemCallFailed(name: name, code: errno) }
    }

    private func beginAccepting(on descriptor: Int32) {
        let source = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: queue)
        source.setEventHandler { [weak self] in self?.acceptPendingConnections(on: descriptor) }
        source.setCancelHandler { close(descriptor) }
        acceptSource = source
        source.resume()
    }

    private func acceptPendingConnections(on descriptor: Int32) {
        while true {
            let client = accept(descriptor, nil, nil)
            guard client >= 0 else { return }
            guard fcntl(client, F_SETFL, O_NONBLOCK) >= 0, Self.suppressesPipeSignal(on: client) else {
                close(client)
                continue
            }
            let source = DispatchSource.makeReadSource(fileDescriptor: client, queue: queue)
            source.setEventHandler { [weak self] in self?.readAvailableBytes(from: client) }
            source.setCancelHandler { close(client) }
            connections[client] = Connection(source: source)
            source.resume()
        }
    }

    // MARK: Reading

    private func readAvailableBytes(from client: Int32) {
        var chunk = [UInt8](repeating: 0, count: Self.readChunkBytes)
        while true {
            let count = read(client, &chunk, chunk.count)
            if count > 0 {
                connections[client]?.payload.append(contentsOf: chunk[0..<count])
                if (connections[client]?.payload.count ?? 0) > Self.maximumPayloadBytes {
                    return drop(client)
                }
            } else if count == 0 {
                return deliver(client)
            } else if errno == EAGAIN {
                // Everything sent so far is read; the source fires again when more arrives.
                return
            } else if errno != EINTR {
                return drop(client)
            }
        }
    }

    /// The client closed its sending side: the payload is complete.
    private func deliver(_ client: Int32) {
        guard let payload = connections[client]?.payload, !payload.isEmpty else { return drop(client) }
        deliveredCount += 1
        let connection = ClaudeHookConnection(serial: deliveredCount)
        if payloadReceived(payload, connection) == .answerPending {
            // The read source has to go, because at end of input it would fire without pause, and
            // cancelling it closes its descriptor. The waiting sender is kept on a duplicate.
            let held = dup(client)
            if held >= 0 {
                awaitingAnswer[connection] = held
            }
        }
        drop(client)
    }

    private func drop(_ client: Int32) {
        connections.removeValue(forKey: client)?.source.cancel()
    }

    // MARK: Answering

    private func finish(_ connection: ClaudeHookConnection, reply: Data?) {
        guard let descriptor = awaitingAnswer.removeValue(forKey: connection) else { return }
        if let reply {
            Self.write(reply, to: descriptor)
        }
        close(descriptor)
    }

    /// The hook command may be gone by now (its own timeout, or Claude Code ended it once the prompt was
    /// answered in the terminal). The answer then has nobody to reach and is dropped.
    private static func write(_ reply: Data, to descriptor: Int32) {
        reply.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                let written = Darwin.write(descriptor, bytes.baseAddress?.advanced(by: offset), bytes.count - offset)
                if written > 0 {
                    offset += written
                } else if written == 0 || errno != EINTR {
                    return
                }
            }
        }
    }

    /// Without this, writing to a hook command that has already exited would end the whole app with SIGPIPE.
    private static func suppressesPipeSignal(on descriptor: Int32) -> Bool {
        var enabled: Int32 = 1
        return setsockopt(descriptor, SOL_SOCKET, SO_NOSIGPIPE, &enabled, socklen_t(MemoryLayout<Int32>.size)) == 0
    }
}
