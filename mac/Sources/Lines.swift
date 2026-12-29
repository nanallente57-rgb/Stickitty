import AppKit

/// 排成一隊的貓頭。位置從左上角算，往下變大；打開來的那幾張位子留著，收起來就回到自己的位子
@MainActor final class Line {
    private(set) static var all: [Line] = []
    let id: String; private(set) var cats: [Sheet] = []
    private(set) var way: Rules.Way, x: Double, y: Double

    init(_ w: Rules.Way, _ x: Double, _ y: Double, id: String = UUID().uuidString.lowercased()) { self.id = id; way = w; self.x = x; self.y = y; Self.all.append(self) }
    /// 打開 App 時照存的位子排回來；只剩一隻的不算一隊
    static func restore() {
        all = []; for s in Sheet.all { s.line = nil }
        for (id, l) in Dictionary(grouping: Sheet.all.filter { $0.note.line != nil }, by: { $0.note.line!.id }) {
            let l = l.sorted { ($0.note.line!.seat, $0.note.made) < ($1.note.line!.seat, $1.note.made) }; guard l.count > 1 else { l[0].note.line = nil; continue }
            let a = l[0].note.line!, s = Rules.step(a.way), q = Line(a.way, a.x - s.x * Double(a.seat), a.y - s.y * Double(a.seat), id: id); q.join(l, 0); q.inside(); q.settle(glide: false); q.save()
        }
    }
    func point(_ i: Int) -> CGPoint { let s = Rules.step(way); return CGPoint(x: x + s.x * Double(i), y: y + s.y * Double(i)) }
    func point(_ s: Sheet) -> CGPoint { point(cats.firstIndex { $0 === s } ?? 0) }
    fileprivate var group: Rules.Group { .init(x: x, y: y, count: cats.count, way: way) }

    fileprivate func join(_ l: [Sheet], _ i: Int) { cats.insert(contentsOf: l, at: i); for s in l { s.line = self } }
    fileprivate func move(_ w: Rules.Way, _ x: Double, _ y: Double) { way = w; self.x = x; self.y = y }
    /// 少了一隻，後面的往前補；只剩一隻就解散
    func drop(_ s: Sheet, settle now: Bool = true) { cats.removeAll { $0 === s }; s.line = nil; s.note.line = nil; if now { closed() } }
    fileprivate func closed() { settle(); if cats.count < 2 { scatter() } else { save() } }
    fileprivate func scatter() { for s in cats { let p = point(s); s.line = nil; s.note.line = nil; if s.note.folded { s.note.x = p.x; s.note.y = p.y }; Store.save(s.note) }; cats = []; Self.all.removeAll { $0 === self } }
    /// 各就各位。hole：先讓出第幾個位子
    func settle(hole: Int? = nil, glide: Bool = true) { for (i, s) in cats.enumerated() where s.note.folded { let p = point(hole.map { i >= $0 } == true ? i + 1 : i); if glide { Glide.to(s, p) } else { Glide.stop(s); s.put(p) } } }
    func save() {
        for (i, s) in cats.enumerated() { let p = point(i); s.note.line = .init(id: id, seat: i, way: way, x: p.x, y: p.y); if s.note.folded { s.note.x = p.x; s.note.y = p.y }; Store.later(s.note) }; Store.flush()
        Prefs.d.set([x, y], forKey: "lineAt"); Prefs.d.set(way.rawValue, forKey: "lineWay")
    }
    /// 點一隻，整隊都到前面來
    func raise(_ s: Sheet) { for c in cats where c !== s && c.note.folded { c.order(.below, relativeTo: s.windowNumber) } }
    /// 橫排、直排互換
    func turn() { way = way == .row ? .column : .row; inside(); settle(); save() }
    /// 整隊拉回螢幕裡
    func inside() {
        let v = Sheet.room(point(0)), n = Double(cats.count - 1), s = Rules.step(way), h = Shape.headSize
        x = max(v.minX + 4, min(x, v.maxX - h.width - s.x * n - 4)); y = max(v.minY + 4, min(y, v.maxY - h.height - s.y * n - 4))
    }
    /// 從隊伍裡打開：放在隊伍旁邊，別的貓才點得到
    func beside(_ s: Sheet) -> CGRect {
        let p = point(s), n = s.note, h = Shape.headSize, v = Sheet.room(p); var q = p
        if way == .column { q.x = p.x + h.width + 7; if q.x + n.w > v.maxX - 4 { q.x = p.x - n.w - 7 } } else { q.y = p.y + h.height + 5; if q.y + n.h > v.maxY - 4 { q.y = p.y - n.h - 5 } }
        return CGRect(x: max(v.minX, min(q.x, v.maxX - n.w - 4)), y: max(v.minY, min(q.y, v.maxY - n.h - 4)), width: n.w, height: n.h)
    }

    // MARK: 一鍵全部收好

    private struct Before { let folded: Bool, at: CGPoint, seat: Note.Seat? }
    private static var before: [String: Before] = [:]
    private static var sheets: [Sheet] { Store.shown.compactMap(Sheet.of) }
    private static var lined: Bool { let l = sheets; return !l.isEmpty && l.allSatisfy { $0.note.folded && ($0.line != nil || l.count == 1) } }
    /// 剛收好、還沒動過：再按一次就全部放回去
    static var canPutBack: Bool { !before.isEmpty && lined && sheets.allSatisfy { before[$0.note.id] != nil } }
    static func tidy() {
        if Sheet.hidden { Sheet.hideAll(false) }; let l = sheets; guard !l.isEmpty else { return }; if canPutBack { return putBack() }
        if lined, all.count < 2 { for s in l { s.view.hello(0) }; return }   // 本來就排好了：大家眨個眼
        for s in l where s.line == nil || before[s.note.id] == nil { before[s.note.id] = Before(folded: s.note.folded, at: s.line != nil && s.note.folded ? s.line!.point(s) : s.spot, seat: s.note.line) }
        for s in l where !s.note.folded { s.fold() }; guard l.count > 1 else { return }
        // 有現成的隊伍就排到最長的那隊後面，沒有就排在上次的地方；第一次在右上角排成一列
        let old = all.max { $0.cats.count < $1.cats.count }, way = old?.way ?? Rules.Way(rawValue: Prefs.d.string(forKey: "lineWay") ?? "") ?? .column, order = (old?.cats ?? []) + l.filter { $0.line == nil || $0.line !== old }
        var o = old.map { CGPoint(x: $0.x, y: $0.y) }; if o == nil, let a = Prefs.d.array(forKey: "lineAt") as? [Double], a.count == 2, Sheet.onScreen(CGPoint(x: a[0], y: a[1])) { o = CGPoint(x: a[0], y: a[1]) }
        let v = Sheet.room(o ?? .zero), h = Shape.headSize, s = Rules.step(way), at = o ?? CGPoint(x: v.maxX - h.width - 14, y: v.minY + 14), most = max(2, Int((way == .row ? v.width - 8 : v.height - 8) / (s.x + s.y))), side = Rules.step(way == .row ? .column : .row)
        let left = way == .row ? at.y > v.midY : at.x > v.midX; for q in all { q.cats.forEach { $0.line = nil }; q.cats = [] }; all = []
        for (n, i) in stride(from: 0, to: order.count, by: most).enumerated() {   // 一隊排不下就排第二隊
            let k = Double(left ? -n : n), q = Line(way, at.x + side.x * k, at.y + side.y * k); q.join(Array(order[i..<min(order.count, i + most)]), 0); q.inside(); q.settle(); q.save()
        }
        for q in all where q.cats.count < 2 { q.scatter() }
    }
    private static func putBack() {
        let l = sheets, was = before; before = [:]; for q in all { q.cats.forEach { $0.line = nil }; q.cats = [] }; all = []
        for s in l { guard let b = was[s.note.id] else { continue }; s.note.line = b.seat; Glide.stop(s); if b.folded { s.note.x = b.at.x; s.note.y = b.at.y; Glide.to(s, b.at) } else { s.turn(false, CGRect(origin: b.at, size: CGSize(width: s.note.w, height: s.note.h))) }; Store.later(s.note) }
        restore(); Store.flush()
    }
}

/// 拖貓頭：平常拖一隻，整隊一起走；按住 Shift 只帶走那一隻。靠近別隻就吸過去
@MainActor final class Carry {
    private let lead: Sheet, line: Line?, from: Line?, lines: [Line], cats: [Sheet], start: CGPoint
    private var spot: Rules.Spot?
    init(_ s: Sheet, alone: Bool) {
        lead = s; let q = s.line; line = alone ? nil : q; from = alone ? q : nil; start = q.map { alone ? $0.point(s) : CGPoint(x: $0.x, y: $0.y) } ?? s.spot
        from?.drop(s, settle: false); let mine = line; lines = Line.all.filter { $0 !== mine }; cats = Sheet.all.filter { $0 !== s && $0.line == nil && $0.note.folded && $0.isVisible }
        to(.zero); if let from, spot.map({ $0.group >= lines.count || lines[$0.group] !== from }) ?? true { from.settle() }
    }
    private var near: [Rules.Group] { lines.map(\.group) + cats.map { .init(x: $0.note.x, y: $0.note.y, count: 1, way: nil) } }
    /// d：滑鼠從按下去的地方走了多遠
    func to(_ d: CGPoint) {
        let p = CGPoint(x: start.x + d.x, y: start.y + d.y), new = Prefs.d.bool(forKey: "lineUp") ? Rules.snap(.init(x: p.x, y: p.y, count: line?.cats.count ?? 1, way: line?.way), near) : nil
        if new != spot {
            if let o = spot, o.group < lines.count, o.group != new?.group { lines[o.group].settle() }
            if let n = new, n.group < lines.count { let q = lines[n.group]; q.settle(hole: n.at < q.cats.count && n.x == q.x && n.y == q.y ? n.at : nil) }   // 插進中間：後面的讓一格
            spot = new
        }
        let at = spot.map { let s = Rules.step($0.way); return CGPoint(x: $0.x + s.x * Double($0.at), y: $0.y + s.y * Double($0.at)) } ?? p
        if let line { line.move(line.way, at.x, at.y); line.settle(glide: false) } else { Glide.stop(lead); lead.put(at) }
    }
    func done() {
        if let n = spot {
            let q = n.group < lines.count ? lines[n.group] : Line(n.way, n.x, n.y), movers = line?.cats ?? [lead]; if n.group >= lines.count { q.join([cats[n.group - lines.count]], 0) }
            line?.merged(); q.join(movers, n.at); q.move(n.way, n.x, n.y); q.settle(); q.save(); for s in q.cats where s.note.folded { s.view.hello(0) }   // 排好了，大家眨個眼
        } else if let line { line.save() } else { lead.keep() }
        if let from, from.cats.count < 2 || spot == nil || spot!.group >= lines.count || lines[spot!.group] !== from { from.closed() }
    }
}
extension Line { fileprivate func merged() { cats = []; Self.all.removeAll { $0 === self } } }

/// 讓貓頭滑過去，不是跳過去；都到了就停，不會一直跑
@MainActor enum Glide {
    private static var going: [ObjectIdentifier: (s: Sheet, a: CGPoint, b: CGPoint, t: TimeInterval)] = [:], timer: Timer?
    static func to(_ s: Sheet, _ b: CGPoint) {
        let k = ObjectIdentifier(s); if let g = going[k], g.b == b { return }; let a = s.spot; guard a != b else { return stop(s) }
        guard s.isVisible, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { stop(s); return s.put(b) }
        going[k] = (s, a, b, ProcessInfo.processInfo.systemUptime); if timer == nil { let t = Timer(timeInterval: 1 / 60, repeats: true) { _ in MainActor.assumeIsolated { step() } }; RunLoop.main.add(t, forMode: .common); timer = t }
    }
    static func stop(_ s: Sheet) { going[ObjectIdentifier(s)] = nil; if going.isEmpty { timer?.invalidate(); timer = nil } }
    private static func step() {
        let now = ProcessInfo.processInfo.systemUptime
        for (_, g) in going { let t = min(1, (now - g.t) / 0.17), e = 1 - pow(1 - t, 3); if t >= 1 { stop(g.s); g.s.put(g.b) } else { g.s.put(CGPoint(x: g.a.x + (g.b.x - g.a.x) * e, y: g.a.y + (g.b.y - g.a.y) * e)) } }
    }
}
