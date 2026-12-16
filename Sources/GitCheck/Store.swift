import Foundation
import GitCheckCore
import Observation

@MainActor
@Observable
final class Store {
    static let refreshSeconds: UInt64 = 60

    var remotes: [Remote] = []
    var selected: Remote?
    var commits: [Commit] = []
    var rows: [GraphRow] = []
    var isSyncing = false
    var error: String?
    var syncedAt: Date?

    private let key = "remotes"

    init() {
        let saved = UserDefaults.standard.stringArray(forKey: key) ?? []
        remotes = saved.compactMap(Remote.init)
        selected = remotes.first
    }

    func add(_ text: String) -> Bool {
        guard let remote = Remote(text) else { return false }
        if !remotes.contains(remote) {
            remotes.append(remote)
            save()
        }
        select(remote)
        return true
    }

    func remove(_ remote: Remote) {
        remotes.removeAll { $0 == remote }
        save()
        Repo.remove(remote)
        if selected == remote { select(remotes.first) }
    }

    func select(_ remote: Remote?) {
        guard selected != remote else { return }
        selected = remote
        commits = []
        rows = []
        error = nil
        syncedAt = nil
    }

    /// 선택한 레포를 원격과 맞추고 그래프를 다시 그린다.
    func refresh() async {
        guard let remote = selected, !isSyncing else { return }
        isSyncing = true
        defer { isSyncing = false }
        do {
            try await Repo.sync(remote)
            let list = try await Repo.log(remote)
            guard selected == remote else { return }
            commits = list
            rows = layoutGraph(list)
            error = nil
            syncedAt = Date()
        } catch {
            if selected == remote { self.error = error.localizedDescription }
        }
    }

    private func save() {
        UserDefaults.standard.set(remotes.map(\.cloneURL), forKey: key)
    }
}
