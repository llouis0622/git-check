import Testing
@testable import GitCheckCore

struct GitCheckCoreTests {
    @Test func testRemoteParsesGitHubAndGitLab() {
        let gh = Remote("https://github.com/o/r/tree/main/src")!
        #expect(gh.webURL == "https://github.com/o/r")
        #expect(gh.cloneURL == "https://github.com/o/r.git")
        #expect(gh.commitURL("abc")?.absoluteString == "https://github.com/o/r/commit/abc")

        let ssh = Remote("git@github.com:o/r.git")!
        #expect(ssh.webURL == "https://github.com/o/r")
        #expect(ssh.cloneURL == "git@github.com:o/r.git")

        let gl = Remote("https://gitlab.example.com/group/sub/repo/-/tree/main")!
        #expect(gl.webURL == "https://gitlab.example.com/group/sub/repo")
        #expect(gl.commitURL("abc")?.absoluteString == "https://gitlab.example.com/group/sub/repo/-/commit/abc")
        #expect(gl.name == "sub/repo")

        #expect(Remote("hello") == nil)
        #expect(Remote("https://github.com/only-owner") == nil)
    }

    @Test func testParseLogAndRefs() {
        let out = "aaaaaaa\u{1f}bbbbbbb ccccccc\u{1f}Kim\u{1f}1700000000\u{1f}HEAD -> refs/heads/main, refs/heads/dev, tag: refs/tags/v1\u{1f}merge\u{1e}\n"
        let c = parseLog(out)
        #expect(c.count == 1)
        #expect(c[0].parents == ["bbbbbbb", "ccccccc"])
        #expect(c[0].refs == [Ref(name: "main", kind: .head), Ref(name: "dev", kind: .branch), Ref(name: "v1", kind: .tag)])
        #expect(c[0].isMerge && c[0].isHead)
    }

    private func commit(_ id: String, _ parents: [String]) -> Commit {
        Commit(id: id, parents: parents, author: "", date: .init(), refs: [], subject: id)
    }

    /// M(merge: A, B) → A → R, B → R
    @Test func testLayoutMergeOpensAndClosesLane() {
        let rows = layoutGraph([commit("M", ["A", "B"]), commit("A", ["R"]), commit("B", ["R"]), commit("R", [])])
        #expect(rows.map(\.lane) == [0, 0, 1, 0])
        #expect(rows[0].segments.contains(Segment(fromLane: 0, fromY: 0.5, toLane: 1, toY: 1, color: rows[2].color)))
        // B가 R로 갈 때 레인 0으로 합쳐진다
        #expect(rows[2].segments.contains { $0.fromLane == 1 && $0.toLane == 0 && $0.toY == 1 })
        #expect(rows[0].color != rows[2].color)
        #expect(rows[3].segments.count == 1)  // 위에서 들어오는 선 하나만
    }

    @Test func testLayoutTwoBranchTips() {
        let rows = layoutGraph([commit("X", ["R"]), commit("Y", ["R"]), commit("R", [])])
        #expect(rows.map(\.lane) == [0, 1, 0])
        #expect(rows[2].segments.contains { $0.fromLane == 0 && $0.toLane == 0 && $0.toY == 0.5 })
    }
}
