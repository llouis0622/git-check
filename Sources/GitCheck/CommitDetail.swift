import AppKit
import GitCheckCore
import SwiftUI

struct CommitDetail: View {
    let commit: Commit
    let remote: Remote
    private let messageState = State<String?>(initialValue: nil)
    private let filesState = State<[ChangedFile]>(initialValue: [])
    private let errorState = State<String?>(initialValue: nil)
    private var message: String? { messageState.wrappedValue }
    private var files: [ChangedFile] { filesState.wrappedValue }
    private var error: String? { errorState.wrappedValue }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(String(commit.id.prefix(10))).font(.system(.body, design: .monospaced)).bold()
                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(commit.id, forType: .string)
                    } label: {
                        Image(systemName: "doc.on.doc")
                    }
                    .buttonStyle(.borderless)
                    .help("전체 해시 복사")
                }
                if let url = remote.commitURL(commit.id) {
                    Link(remote.isGitHub ? "GitHub에서 보기 ↗" : "GitLab에서 보기 ↗", destination: url)
                }
                Text("\(commit.author) · \(commit.date.formatted(date: .abbreviated, time: .shortened))")
                    .foregroundStyle(Palette.dim)
                if !commit.refs.isEmpty {
                    Text(commit.refs.map(\.name).joined(separator: "  ·  ")).foregroundStyle(Palette.dim)
                }
                Text(message ?? commit.subject).textSelection(.enabled)
                Divider()
                Text(files.isEmpty && message != nil ? "변경 파일 없음" : "변경 파일 \(files.count)개")
                    .foregroundStyle(Palette.header)
                if let error { Text(error).foregroundStyle(.red) }
                ForEach(files, id: \.self) { file in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(String(file.status.prefix(1)))
                            .foregroundStyle(statusColor(file.status))
                            .frame(width: 14)
                        Text(file.path).foregroundStyle(Palette.text).textSelection(.enabled)
                    }
                    .font(.system(size: 12, design: .monospaced))
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Palette.background)
        .task {
            do {
                let found = try await Repo.details(remote, commit.id)
                messageState.wrappedValue = found.message
                filesState.wrappedValue = found.files
            } catch {
                errorState.wrappedValue = error.localizedDescription
            }
        }
    }

    private func statusColor(_ status: String) -> Color {
        switch status.prefix(1) {
        case "A": Palette.lane(7)
        case "D": Palette.lane(6)
        default: Palette.lane(1)
        }
    }
}
