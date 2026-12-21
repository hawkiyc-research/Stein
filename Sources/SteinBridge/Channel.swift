import SteinLocalization
import AppKit
import SteinCore
import SteinPermissions

package struct Transfer: Codable, Sendable {
    package let batch: BatchResult
    package let candidates: [Update]
    package let change: Update
    // Protocol 1 peers from 0.5.0 only encode and read the Chinese flag.
    private let chinese: Bool
    private let languageCode: String?

    package var language: Language {
        guard let languageCode else { return chinese ? .traditionalChinese : .english }
        return Language.system.resolved(preferred: languageCode)
    }

    package init(batch: BatchResult, candidates: [Update], change: Update) {
        self.batch = batch
        self.candidates = candidates
        self.change = change
        let language = Language.current
        self.chinese = language == .traditionalChinese
        self.languageCode = language.code
    }
}

package enum Message: Codable, Sendable {
    case probe(request: Bool), status(Management), prepare(Transfer), ready, commit, result(Transfer), received, failed(String)
}

// The socket carries only a bounded, in-memory exchange. No command lines or secrets are accepted.
package final class Channel: Sendable {
    package let pid: pid_t
    private let fd: Int32
    private struct Frame: Codable {
        let version: Int
        let message: Message
    }
    private static let limit = 4 * 1024 * 1024
    private static var lost: SteinError {
        SteinError(tr(.handoffTimeout))
    }
    private init(_ fd: Int32, pid: pid_t) throws {
        guard fd >= 0 else { throw Self.lost }
        self.fd = fd
        self.pid = pid
    }
    deinit { close(fd) }
    package func finish() { shutdown(fd,SHUT_RDWR) }
    private static func path(_ id: UUID) -> String {
        FileManager.default.temporaryDirectory.appendingPathComponent("st-" + id.uuidString).path
    }
    package static var invited: Bool { CommandLine.arguments.dropFirst().first == "--stein-link" }

    package static func join(_ pair: Pair, from peer: SteinComponent) throws -> Channel {
        let args = CommandLine.arguments
        guard invited, args.count == 4, let id = UUID(uuidString:args[2]),
              let pid = Int32(args[3]), pid > 1, pair.matches(peer,pid:pid) else { throw lost }
        let link = try Channel(stein_connect(path(id),pid),pid:pid)
        guard pair.matches(peer,pid:pid) else { throw lost }
        return link
    }

    // A stalled Launch Services request must not keep the app indefinitely in the handoff.
    @MainActor private final class Launch {
        private var awaiting: CheckedContinuation<NSRunningApplication,Error>?
        private var deadline: Task<Void,Never>?

        func open(_ url: URL, _ config: NSWorkspace.OpenConfiguration) async throws -> NSRunningApplication {
            try await withCheckedThrowingContinuation { next in
                awaiting = next
                deadline = Task {
                    do { try await Task.sleep(for:.seconds(12)) } catch { return }
                    finish(.failure(Channel.lost))
                }
                NSWorkspace.shared.openApplication(at:url,configuration:config) { [weak self] app, error in
                    Task { @MainActor in
                        if let app { self?.finish(.success(app)) }
                        else { self?.finish(.failure(error ?? Channel.lost)) }
                    }
                }
            }
        }

        private func finish(_ value: Result<NSRunningApplication,Error>) {
            deadline?.cancel()
            deadline = nil
            awaiting?.resume(with:value)
            awaiting = nil
        }
    }

    @MainActor package static func launch(_ pair: Pair, to peer: SteinComponent) async throws -> Channel {
        let id = UUID()
        let endpoint = path(id)
        let listener = stein_listen(endpoint)
        guard listener >= 0 else { throw lost }
        defer { close(listener); unlink(endpoint) }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.arguments = ["--stein-link",id.uuidString,String(getpid())]
        configuration.activates = false
        configuration.addsToRecentItems = false
        configuration.createsNewApplicationInstance = true
        configuration.allowsRunningApplicationSubstitution = false
        configuration.promptsUserIfNeeded = false
        let target = peer == .updater ? pair.updater : pair.app
        let app = try await Launch().open(URL(fileURLWithPath:target.path),configuration)
        let pid = app.processIdentifier
        guard !app.isTerminated, app.bundleIdentifier == peer.identifier, pair.matches(peer,pid:pid) else { throw lost }
        return try await blocking {
            let channel = try Channel(stein_accept(listener,pid),pid:pid)
            guard pair.matches(peer,pid:pid) else { throw lost }
            return channel
        }
    }

    private static func blocking<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos:.utility).async { continuation.resume(with:Result(catching:work)) }
        }
    }
    package func send(_ message: Message) async throws {
        try await Self.blocking { [self] in
            var data = try JSONEncoder().encode(Frame(version:HandoffPolicy.version,message:message))
            guard data.count <= Self.limit else { throw Self.lost }
            var size = UInt32(data.count).bigEndian
            let count = data.count
            guard stein_transfer(fd,&size,4,true,5000),
                  data.withUnsafeMutableBytes({ stein_transfer(fd,$0.baseAddress,count,true,5000) }) else { throw Self.lost }
        }
    }
    package func receive(timeout: Int32 = 12000) async throws -> Message {
        try await Self.blocking { [self] in
            var size: UInt32 = 0
            guard stein_transfer(fd,&size,4,false,timeout) else { throw Self.lost }
            let count = Int(UInt32(bigEndian:size))
            guard (1...Self.limit).contains(count) else { throw Self.lost }
            var data = Data(count:count)
            guard data.withUnsafeMutableBytes({ stein_transfer(fd,$0.baseAddress,count,false,5000) }) else { throw Self.lost }
            let frame = try JSONDecoder().decode(Frame.self,from:data)
            guard frame.version == HandoffPolicy.version else { throw Self.lost }
            let message = frame.message
            if case .failed(let reason) = message { throw SteinError(reason) }
            return message
        }
    }
}
