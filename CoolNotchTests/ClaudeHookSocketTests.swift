import Foundation
import Testing
@testable import CoolNotch

/// Talks to the socket the way the installed hook command (`nc -U`) does: send, close the sending side,
/// then read until the other end closes.
@MainActor
struct ClaudeHookSocketTests {
    private final class Inbox: @unchecked Sendable {
        private let lock = NSLock()
        private var connections: [ClaudeHookConnection] = []

        func add(_ connection: ClaudeHookConnection) {
            lock.withLock { connections.append(connection) }
        }

        var first: ClaudeHookConnection? {
            lock.withLock { connections.first }
        }
    }

    private let path = URL.temporaryDirectory.appending(path: "cn-\(UUID().uuidString.prefix(8)).sock").path(percentEncoded: false)

    private func connect() throws -> Int32 {
        let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
        var address = sockaddr_un()
        address.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: Array(path.utf8)) }
        let result = withUnsafePointer(to: &address) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        try #require(result == 0)
        return descriptor
    }

    /// Sends `text`, half-closes, and returns everything the socket writes back before it closes.
    private nonisolated static func exchange(_ text: String, on descriptor: Int32) -> String {
        _ = text.withCString { write(descriptor, $0, strlen($0)) }
        shutdown(descriptor, SHUT_WR)
        var received = Data()
        var chunk = [UInt8](repeating: 0, count: 1024)
        while true {
            let count = read(descriptor, &chunk, chunk.count)
            guard count > 0 else { break }
            received.append(contentsOf: chunk[0..<count])
        }
        close(descriptor)
        return String(decoding: received, as: UTF8.self)
    }

    @Test func aReportIsClosedAtOnceWithNothingWrittenBack() async throws {
        let server = ClaudeHookSocket(path: path) { _, _ in .finished }
        try server.start()
        defer { server.stop() }
        let client = try connect()

        let reply = await Task.detached { Self.exchange("{}", on: client) }.value

        #expect(reply.isEmpty)
    }

    @Test func aWaitingHookReceivesTheAnswerThenTheConnectionCloses() async throws {
        let inbox = Inbox()
        let server = ClaudeHookSocket(path: path) { _, connection in
            inbox.add(connection)
            return .answerPending
        }
        try server.start()
        defer { server.stop() }
        let client = try connect()

        let exchangeTask = Task.detached { Self.exchange(#"{"ask":true}"#, on: client) }
        while inbox.first == nil {
            await Task.yield()
        }
        let connection = try #require(inbox.first)
        server.answer(connection, with: Data("allowed".utf8))

        #expect(await exchangeTask.value == "allowed")
    }

    @Test func handingBackClosesTheConnectionWithNoAnswer() async throws {
        let inbox = Inbox()
        let server = ClaudeHookSocket(path: path) { _, connection in
            inbox.add(connection)
            return .answerPending
        }
        try server.start()
        defer { server.stop() }
        let client = try connect()

        let exchangeTask = Task.detached { Self.exchange("{}", on: client) }
        while inbox.first == nil {
            await Task.yield()
        }
        server.answer(try #require(inbox.first), with: nil)

        #expect(await exchangeTask.value.isEmpty)
    }

    @Test func answeringAHookThatHasGoneIsHarmless() async throws {
        let inbox = Inbox()
        let server = ClaudeHookSocket(path: path) { _, connection in
            inbox.add(connection)
            return .answerPending
        }
        try server.start()
        defer { server.stop() }
        let client = try connect()
        _ = "{}".withCString { write(client, $0, strlen($0)) }
        shutdown(client, SHUT_WR)
        while inbox.first == nil {
            await Task.yield()
        }
        close(client)

        server.answer(try #require(inbox.first), with: Data("too late".utf8))
        server.answer(try #require(inbox.first), with: Data("twice".utf8))

        // Reaching this line is the test: a write to a closed peer must not raise SIGPIPE.
        server.stop()
    }
}
