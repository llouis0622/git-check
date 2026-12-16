import GitCheckCore
import SwiftUI

struct ContentView: View {
    @Environment(Store.self) private var store
    // CLT의 SDK에는 @State 매크로 플러그인이 없어 State를 직접 둔다.
    private let inputState = State(initialValue: "")
    private let inputErrorState = State(initialValue: false)
    private let pickedState = State<Commit?>(initialValue: nil)
    private var input: String { get { inputState.wrappedValue } nonmutating set { inputState.wrappedValue = newValue } }
    private var inputError: Bool { get { inputErrorState.wrappedValue } nonmutating set { inputErrorState.wrappedValue = newValue } }
    private var picked: Commit? { get { pickedState.wrappedValue } nonmutating set { pickedState.wrappedValue = newValue } }

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            graph
                .inspector(isPresented: Binding(get: { picked != nil }, set: { if !$0 { picked = nil } })) {
                    if let picked, let remote = store.selected {
                        CommitDetail(commit: picked, remote: remote).id(picked.id)
                            .inspectorColumnWidth(min: 180, ideal: 320, max: 560)
                    }
                }
        }
        .background(Palette.background)
        // 선택한 레포를 바로 동기화하고, 이후 1분마다 다시 맞춘다.
        .task(id: store.selected) {
            picked = nil
            while !Task.isCancelled {
                await store.refresh()
                try? await Task.sleep(nanoseconds: Store.refreshSeconds * 1_000_000_000)
            }
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("GitHub · GitLab 주소 붙여넣기", text: inputState.projectedValue)
                .textFieldStyle(.roundedBorder)
                .onSubmit(add)
            if inputError {
                Text("GitHub · GitLab 레포 주소가 아닙니다").font(.caption).foregroundStyle(.red)
            }
            List(selection: Binding(get: { store.selected }, set: { store.select($0) })) {
                ForEach(store.remotes, id: \.self) { remote in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(remote.name).lineLimit(1)
                        Text(remote.isGitHub ? "GitHub" : URL(string: remote.webURL)?.host ?? "")
                            .font(.caption).foregroundStyle(Palette.dim).lineLimit(1)
                    }
                    .tag(remote)
                    .contextMenu {
                        Button("브라우저에서 열기") { NSWorkspace.shared.open(URL(string: remote.webURL)!) }
                        Button("목록에서 삭제", role: .destructive) { store.remove(remote) }
                    }
                }
            }
            .listStyle(.sidebar)
        }
        .padding(.top, 8)
        .padding(.horizontal, 8)
        .navigationSplitViewColumnWidth(min: 140, ideal: 240)
    }

    private func add() {
        inputError = !store.add(input)
        if !inputError { input = "" }
    }

    @ViewBuilder
    private var graph: some View {
        if store.selected == nil {
            ContentUnavailableView("레포 주소를 넣어 주세요", systemImage: "point.3.connected.trianglepath.dotted",
                                   description: Text("왼쪽 칸에 GitHub · GitLab 레포 주소를 붙여 넣고 Return"))
        } else {
            CommitTable(picked: pickedState.projectedValue)
                .toolbar {
                    ToolbarItemGroup {
                        status
                        Button {
                            Task { await store.refresh() }
                        } label: {
                            Label("새로고침", systemImage: "arrow.clockwise")
                        }
                        .disabled(store.isSyncing)
                        .keyboardShortcut("r")
                    }
                }
                .navigationTitle(store.selected?.name ?? "Git Check")
        }
    }

    @ViewBuilder
    private var status: some View {
        if store.isSyncing {
            ProgressView().controlSize(.small)
        } else if let error = store.error {
            Text(error).foregroundStyle(.red).lineLimit(1).frame(maxWidth: 360).help(error)
        } else if let at = store.syncedAt {
            Text("\(store.commits.count)개 커밋 · \(at.formatted(date: .omitted, time: .shortened)) 동기화")
                .foregroundStyle(Palette.dim)
        }
    }
}

// MARK: - 표

enum Column {
    static let refs: CGFloat = 210
    static let author: CGFloat = 140
    static let date: CGFloat = 170
    static let rowHeight: CGFloat = 32
    static let laneWidth: CGFloat = 15
}

struct CommitTable: View {
    @Environment(Store.self) private var store
    @Binding var picked: Commit?

    private var graphWidth: CGFloat {
        let lanes = store.rows.map { row in row.segments.map { max($0.fromLane, $0.toLane) }.max() ?? row.lane }.max() ?? 0
        return max(70, CGFloat(min(lanes, 14) + 1) * Column.laneWidth + 20)
    }

    var body: some View {
        GeometryReader { geo in
            // 폭이 줄면 날짜 → 작성자 → 브랜치 열 순으로 접고, 그래프는 폭의 40%까지만.
            let cols = Columns(width: geo.size.width)
            table(cols, graph: min(graphWidth, max(28, geo.size.width * 0.4)))
        }
    }

    private func table(_ cols: Columns, graph width: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                if cols.refs { head("브랜치 / 태그").frame(width: Column.refs, alignment: .leading) }
                head("그래프").frame(width: width, alignment: .leading)
                head("메시지").frame(maxWidth: .infinity, alignment: .leading)
                if cols.author { head("작성자").frame(width: Column.author, alignment: .leading) }
                if cols.date { head("날짜").frame(width: Column.date, alignment: .leading) }
            }
            .lineLimit(1)
            .padding(.horizontal, 10)
            .frame(height: 30)
            Divider()
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(zip(store.commits, store.rows)), id: \.0.id) { commit, row in
                        CommitRow(commit: commit, row: row, cols: cols, graphWidth: width, isPicked: picked?.id == commit.id)
                            .onTapGesture { picked = picked?.id == commit.id ? nil : commit }
                    }
                }
            }
        }
        .background(Palette.background)
    }

    private func head(_ text: String) -> some View {
        Text(text).font(.system(size: 12)).foregroundStyle(Palette.header)
    }
}

struct Columns {
    let refs: Bool, author: Bool, date: Bool

    init(width: CGFloat) {
        refs = width >= 560
        author = width >= 700
        date = width >= 860
    }
}

struct CommitRow: View {
    let commit: Commit
    let row: GraphRow
    let cols: Columns
    let graphWidth: CGFloat
    let isPicked: Bool
    private let hovered = State(initialValue: false)
    private var isHovered: Bool { hovered.wrappedValue }

    private static let dateFormat: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        HStack(spacing: 0) {
            if cols.refs { RefChips(refs: commit.refs).frame(width: Column.refs, alignment: .leading) }
            GraphCell(row: row, commit: commit).frame(width: graphWidth, height: Column.rowHeight)
            HStack(spacing: 6) {
                // 브랜치 열을 접었을 땐 라벨을 메시지 앞에 붙인다.
                if !cols.refs && !commit.refs.isEmpty { RefChips(refs: commit.refs, shown: 1).layoutPriority(1) }
                Text(commit.subject)
                    .foregroundStyle(Palette.text)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if cols.author {
                Text(commit.author).foregroundStyle(Palette.dim).lineLimit(1)
                    .frame(width: Column.author, alignment: .leading)
            }
            if cols.date {
                Text(Self.dateFormat.string(from: commit.date)).foregroundStyle(Palette.dim).lineLimit(1)
                    .frame(width: Column.date, alignment: .leading)
            }
        }
        .font(.system(size: 13, design: .monospaced))
        .padding(.horizontal, 10)
        .frame(height: Column.rowHeight)
        .background(isPicked ? Palette.selected : isHovered ? Palette.hover : .clear)
        .contentShape(Rectangle())
        .onHover { hovered.wrappedValue = $0 }
    }
}

struct RefChips: View {
    let refs: [Ref]
    var shown = 2

    var body: some View {
        HStack(spacing: 6) {
            ForEach(refs.prefix(shown), id: \.self) { ref in
                Text(ref.name)
                    .font(.system(size: 12, weight: ref.kind == .head ? .semibold : .regular, design: .monospaced))
                    .foregroundStyle(ref.kind == .head ? Color.white : Palette.dim)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: 82)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(ref.kind == .head ? Color(white: 0.18) : .clear))
                    .overlay(Capsule().strokeBorder(Color(white: ref.kind == .head ? 0.18 : 0.25)))
                    .help(ref.kind == .tag ? "태그 \(ref.name)" : "브랜치 \(ref.name)")
            }
            if refs.count > shown {
                Text("+\(refs.count - shown)").font(.system(size: 12)).foregroundStyle(Palette.dim)
                    .help(refs.dropFirst(shown).map(\.name).joined(separator: "\n"))
            }
        }
    }
}

struct GraphCell: View {
    let row: GraphRow
    let commit: Commit

    var body: some View {
        Canvas { ctx, size in
            func x(_ lane: Int) -> CGFloat { 12 + CGFloat(lane) * Column.laneWidth }
            func y(_ t: Double) -> CGFloat { size.height * t }
            for s in row.segments {
                var path = Path()
                let a = CGPoint(x: x(s.fromLane), y: y(s.fromY))
                let b = CGPoint(x: x(s.toLane), y: y(s.toY))
                path.move(to: a)
                if a.x == b.x {
                    path.addLine(to: b)
                } else {
                    let mid = (a.y + b.y) / 2
                    path.addCurve(to: b, control1: CGPoint(x: a.x, y: mid), control2: CGPoint(x: b.x, y: mid))
                }
                ctx.stroke(path, with: .color(Palette.lane(s.color)), lineWidth: 1.6)
            }
            let center = CGPoint(x: x(row.lane), y: y(0.5))
            let color = Palette.lane(row.color)
            func circle(_ r: CGFloat) -> Path {
                Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            }
            if commit.isHead {
                ctx.fill(circle(7), with: .color(Palette.background))
                ctx.stroke(circle(6.5), with: .color(color), lineWidth: 2)
                ctx.fill(circle(3.2), with: .color(color))
            } else if commit.isMerge {
                ctx.fill(circle(5), with: .color(Palette.background))
                ctx.stroke(circle(4.5), with: .color(color), lineWidth: 2)
            } else {
                ctx.fill(circle(4.2), with: .color(color))
            }
        }
    }
}
