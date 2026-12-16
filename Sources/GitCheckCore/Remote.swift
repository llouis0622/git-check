import Foundation

/// 사용자가 붙여 넣은 GitHub · GitLab 주소 하나.
public struct Remote: Hashable, Codable, Sendable {
    /// git clone에 넘길 주소
    public let cloneURL: String
    /// 브라우저에서 여는 레포 주소 (https://host/owner/repo)
    public let webURL: String
    public let isGitHub: Bool

    public var name: String {
        webURL.split(separator: "/").suffix(2).joined(separator: "/")
    }

    public func commitURL(_ hash: String) -> URL? {
        URL(string: webURL + (isGitHub ? "/commit/" : "/-/commit/") + hash)
    }

    /// https://github.com/o/r, https://github.com/o/r/tree/main, git@github.com:o/r.git,
    /// https://gitlab.host/group/sub/repo/-/tree/main 같은 입력을 받는다.
    public init?(_ raw: String) {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        var scheme = "https"
        var host: String
        var path: String
        if text.hasPrefix("git@"), let colon = text.firstIndex(of: ":") {
            host = String(text[text.index(text.startIndex, offsetBy: 4)..<colon])
            path = String(text[text.index(after: colon)...])
        } else {
            if !text.contains("://") { text = "https://" + text }
            guard let url = URL(string: text), let h = url.host, !url.path.isEmpty else { return nil }
            scheme = url.scheme == "http" ? "http" : "https"
            host = h + (url.port.map { ":\($0)" } ?? "")
            path = url.path
        }
        host = host.lowercased()
        let isGitHub = host == "github.com" || host.hasSuffix(".github.com")
        var parts = path.split(separator: "/").map(String.init)
        if let dash = parts.firstIndex(of: "-") { parts = Array(parts[..<dash]) }  // GitLab /-/tree/...
        if isGitHub { parts = Array(parts.prefix(2)) }                              // GitHub /tree/main ...
        if let last = parts.last, last.hasSuffix(".git") { parts[parts.count - 1] = String(last.dropLast(4)) }
        guard parts.count >= 2, parts.allSatisfy({ !$0.isEmpty }) else { return nil }

        let repoPath = parts.joined(separator: "/")
        self.webURL = "\(scheme)://\(host)/\(repoPath)"
        self.cloneURL = raw.hasPrefix("git@") ? raw.trimmingCharacters(in: .whitespacesAndNewlines) : webURL + ".git"
        self.isGitHub = isGitHub
    }
}
