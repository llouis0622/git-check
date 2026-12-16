/// 한 줄 그래프 안의 선 하나. y는 0(줄 위) · 0.5(커밋 점) · 1(줄 아래).
public struct Segment: Hashable, Sendable {
    public let fromLane: Int, fromY: Double
    public let toLane: Int, toY: Double
    public let color: Int
}

public struct GraphRow: Hashable, Sendable {
    public let lane: Int
    public let color: Int
    public let segments: [Segment]
}

/// 커밋 목록(최신 → 과거)을 레인에 배치한다. 각 레인은 다음에 이어질 커밋 해시를 기다린다.
public func layoutGraph(_ commits: [Commit]) -> [GraphRow] {
    var lanes: [(id: String, color: Int)?] = []
    var nextColor = 0
    func freeLane() -> Int {
        if let i = lanes.firstIndex(where: { $0 == nil }) { return i }
        lanes.append(nil)
        return lanes.count - 1
    }

    return commits.map { commit in
        var segments: [Segment] = []
        let hits = lanes.indices.filter { lanes[$0]?.id == commit.id }
        let lane: Int, color: Int
        if let first = hits.first {
            lane = first
            color = lanes[first]!.color
        } else {
            lane = freeLane()
            color = nextColor
            nextColor += 1
        }

        // 위 절반: 지나가는 레인은 곧게, 이 커밋을 기다리던 레인은 점으로 모인다.
        for (i, slot) in lanes.enumerated() {
            guard let slot else { continue }
            if slot.id == commit.id {
                segments.append(Segment(fromLane: i, fromY: 0, toLane: lane, toY: 0.5, color: slot.color))
            } else {
                segments.append(Segment(fromLane: i, fromY: 0, toLane: i, toY: 1, color: slot.color))
            }
        }
        for i in hits { lanes[i] = nil }

        // 아래 절반: 부모마다 점에서 그 부모를 기다리는 레인으로.
        for (n, parent) in commit.parents.enumerated() {
            if let k = lanes.firstIndex(where: { $0?.id == parent }) {
                segments.append(Segment(fromLane: lane, fromY: 0.5, toLane: k, toY: 1, color: lanes[k]!.color))
                continue
            }
            let k: Int
            let c: Int
            if n == 0 && lanes[lane] == nil {
                k = lane
                c = color
            } else {
                k = freeLane()
                c = nextColor
                nextColor += 1
            }
            lanes[k] = (parent, c)
            segments.append(Segment(fromLane: lane, fromY: 0.5, toLane: k, toY: 1, color: c))
        }
        while let last = lanes.last, last == nil { lanes.removeLast() }
        return GraphRow(lane: lane, color: color, segments: segments)
    }
}
