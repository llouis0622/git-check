import Foundation

public struct GitError: LocalizedError {
    public let message: String
    public var errorDescription: String? { message }
}

public enum RefKind: Sendable { case head, branch, tag }

public struct Ref: Hashable, Sendable {
    public let name: String
    public let kind: RefKind
}

public struct Commit: Identifiable, Hashable, Sendable {
    public let id: String
    public let parents: [String]
    public let author: String
    public let date: Date
    public let refs: [Ref]
    public let subject: String

    public var isMerge: Bool { parents.count > 1 }
    public var isHead: Bool { refs.contains { $0.kind == .head } }
}

public struct ChangedFile: Hashable, Sendable {
    public let status: String
    public let path: String
}

/// /usr/bin/git 실행. 원격은 읽기만 한다: clone · fetch 대상은 앱 전용 캐시 폴더뿐.
public func runGit(_ args: [String], in dir: URL? = nil) async throws -> String {
    try await Task.detached { try runGitBlocking(args, in: dir) }.value
}

func runGitBlocking(_ args: [String], in dir: URL?) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        process.arguments = args
        process.currentDirectoryURL = dir
        var env = ProcessInfo.processInfo.environment
        env["GIT_TERMINAL_PROMPT"] = "0"  // 비공개 레포에서 터미널 암호 입력을 기다리며 멈추지 않게
        env["GIT_OPTIONAL_LOCKS"] = "0"
        process.environment = env
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        try process.run()
        // 두 파이프를 함께 비워야 한쪽이 가득 차서 멈추지 않는다.
        var errData = Data()
        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global().async {
            errData = err.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }
        let outData = out.fileHandleForReading.readDataToEndOfFile()
        group.wait()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let text = String(decoding: errData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            throw GitError(message: text.isEmpty ? "git \(args.first ?? "") 실패" : text)
        }
        return String(decoding: outData, as: UTF8.self)
}

public enum Repo {
    public static let commitLimit = 500

    public static func cacheDir(for remote: Remote) -> URL {
        let id = remote.webURL.replacingOccurrences(of: "[^A-Za-z0-9._-]", with: "_", options: .regularExpression)
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("GitCheck/repos/\(id).git")
    }

    /// 처음이면 파일 내용 없이(커밋 · 트리만) bare clone, 이후엔 fetch로 브랜치 · 태그를 맞춘다.
    public static func sync(_ remote: Remote) async throws {
        let dir = cacheDir(for: remote)
        if FileManager.default.fileExists(atPath: dir.appendingPathComponent("HEAD").path) {
            _ = try await runGit(["fetch", "-q", "--prune", "--prune-tags", "--force", "--tags", remote.cloneURL,
                                  "+refs/heads/*:refs/heads/*"], in: dir)
        } else {
            try FileManager.default.createDirectory(at: dir.deletingLastPathComponent(), withIntermediateDirectories: true)
            _ = try await runGit(["clone", "-q", "--bare", "--filter=blob:none", remote.cloneURL, dir.path])
        }
    }

    public static func log(_ remote: Remote) async throws -> [Commit] {
        let out = try await runGit(["log", "--branches", "--tags", "--date-order", "--decorate=full",
                                    "-n", String(commitLimit), "--format=%H%x1f%P%x1f%an%x1f%at%x1f%D%x1f%s%x1e"],
                                   in: cacheDir(for: remote))
        return parseLog(out)
    }

    public static func details(_ remote: Remote, _ hash: String) async throws -> (message: String, files: [ChangedFile]) {
        let dir = cacheDir(for: remote)
        async let message = runGit(["show", "-s", "--format=%B", hash], in: dir)
        // --no-renames: 이름 바뀜 판별은 파일 내용을 내려받아야 해서 끈다.
        async let files = runGit(["show", "--format=", "--name-status", "--no-renames",
                                  "--diff-merges=first-parent", hash], in: dir)
        return (try await message.trimmingCharacters(in: .whitespacesAndNewlines), parseFiles(try await files))
    }

    public static func remove(_ remote: Remote) {
        try? FileManager.default.removeItem(at: cacheDir(for: remote))
    }
}

public func parseLog(_ out: String) -> [Commit] {
    out.split(separator: "\u{1e}").compactMap { record in
        let f = record.trimmingCharacters(in: .newlines).split(separator: "\u{1f}", omittingEmptySubsequences: false).map(String.init)
        guard f.count == 6, f[0].count >= 7 else { return nil }
        return Commit(
            id: f[0],
            parents: f[1].split(separator: " ").map(String.init),
            author: f[2],
            date: Date(timeIntervalSince1970: TimeInterval(f[3]) ?? 0),
            refs: parseRefs(f[4]),
            subject: f[5]
        )
    }
}

func parseRefs(_ text: String) -> [Ref] {
    text.split(separator: ",").compactMap { raw in
        let r = raw.trimmingCharacters(in: .whitespaces)
        if r.hasPrefix("HEAD -> refs/heads/") { return Ref(name: String(r.dropFirst(19)), kind: .head) }
        if r.hasPrefix("tag: refs/tags/") { return Ref(name: String(r.dropFirst(15)), kind: .tag) }
        if r.hasPrefix("refs/heads/") { return Ref(name: String(r.dropFirst(11)), kind: .branch) }
        return nil  // HEAD 단독 등
    }
}

func parseFiles(_ out: String) -> [ChangedFile] {
    out.split(separator: "\n").compactMap { line in
        let p = line.split(separator: "\t", maxSplits: 1).map(String.init)
        return p.count == 2 ? ChangedFile(status: p[0], path: p[1]) : nil
    }
}
