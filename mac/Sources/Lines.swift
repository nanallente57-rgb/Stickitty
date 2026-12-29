import AppKit

/// 靠在一起的一群貓頭。位置從左上角算，往下變大；打開來的那幾張位子留著，收起來就回到自己的位子
@MainActor final class Line {
    private(set) static var all: [Line] = []
    let id: String; private(set) var cats: [Sheet] = [], cells: [Rules.Cell] = []
    private(set) var x: Double, y: Double   // 0,0 那一格的左上角

    init(_ x: Double, _ y: Double, id: String = UUID().uuidString.lowercased()) { self.id = id; self.x = x; self.y = y; Self.all.append(self) }
    /// 打開 App 時照存的位子排回來；只剩一隻的不算一群
    static func restore() {
        all = []; for s in Sheet.all { s.line = nil }
        for (id, l) in Dictionary(grouping: Sheet.all.filter { $0.note.line != nil }, by: { $0.note.line!.id }) {
            let l = l.sorted { $0.note.made < $1.note.made }, a = l[0].note.line!; guard l.count > 1 else { l[0].note.line = nil; continue }
            var c = l.map { $0.note.line!.cell }; if !Rules.clear(c) { c = Rules.rows(l.count, .column) }
            let q = Line(a.x - Double(a.col) * Rules.across, a.y - Double(a.row) * Rules.down, id: id); q.join(l, c); q.inside(); q.settle(glide: false); q.sort()
        }
    }
    func point(_ c: Rules.Cell) -> CGPoint { CGPoint(x: x + Double(c.c) * Rules.across, y: y + Double(c.r) * Rules.down) }
    func cell(_ s: Sheet) -> Rules.Cell { cats.firstIndex { $0 === s }.map { cells[$0] } ?? .init(c: 0, r: 0) }
    func point(_ s: Sheet) -> CGPoint { point(cell(s)) }
    fileprivate var group: Rules.Group { .init(x: x, y: y, cells: cells) }
    /// 是不是已經排成一排、一列
    func straight(_ w: Rules.Way) -> Bool { Set(cells.map { w == .row ? $0.r : $0.c }).count == 1 }

    fileprivate func join(_ l: [Sheet], _ c: [Rules.Cell]) { cats += l; cells += c; for s in l { s.line = self } }
    fileprivate func set(_ c: [Rules.Cell]) { cells = c }
    fileprivate func move(_ p: CGPoint) { x = p.x; y = p.y }
    fileprivate func take(_ s: Sheet, _ c: [Rules.Cell]) { cats.removeAll { $0 === s }; cells = c; s.line = nil; s.note.line = nil }
    fileprivate func gone() { cats = []; cells = []; Self.all.removeAll { $0 === self } }
    /// 少了一隻，後面的往前補
    func drop(_ s: Sheet) { guard let i = cats.firstIndex(where: { $0 === s }) else { return }; let p = point(cells[i]); take(s, Rules.without(cells, i)); settle(from: p); sort() }
    /// 沒有靠在一起的拆成幾群，只剩一隻的就不算；第一格移到 0,0，再存檔
    func sort() {
        let p = Rules.parts(cells), c = cells, l = cats; if p.count > 1 { cats = []; cells = []; for (n, q) in p.enumerated() { (n == 0 ? self : Line(x, y)).join(q.map { l[$0] }, q.map { c[$0] }); if n > 0 { Self.all.last!.sort() } } }
        guard cats.count > 1 else { return scatter() }
        let o = Rules.Cell(c: cells.map(\.c).min()!, r: cells.map(\.r).min()!), at = point(o); x = at.x; y = at.y; cells = cells.map { $0 - o }; save()
    }
    fileprivate func scatter() { for s in cats { let p = point(s); s.line = nil; s.note.line = nil; if s.note.folded { s.note.x = p.x; s.note.y = p.y }; Store.save(s.note) }; gone() }
    /// 各就各位。to：先擠到這些格子；from：從哪裡開始擠，近的先動、遠的晚一點
    func settle(_ to: [Rules.Cell]? = nil, from a: CGPoint? = nil, glide: Bool = true) {
        for (s, c) in zip(cats, to ?? cells) where s.note.folded { let p = point(c); if glide { Glide.to(s, p, wait: a.map { max(0, hypot(p.x - $0.x, p.y - $0.y) / Rules.across - 1) * 0.035 } ?? 0) } else { Glide.stop(s); s.put(p) } }
    }
    func save() {
        for (s, c) in zip(cats, cells) { let p = point(c); s.note.line = .init(id: id, col: c.c, row: c.r, x: p.x, y: p.y); if s.note.folded { s.note.x = p.x; s.note.y = p.y }; Store.later(s.note) }; Store.flush()
        Prefs.d.set([x, y], forKey: "lineAt"); Prefs.d.set(zip(cats, cells).map { "\($0.note.id) \($1.c) \($1.r)" }, forKey: "lineShape")
    }
    /// 點一隻，整群都到前面來
    func raise(_ s: Sheet) { for c in cats where c !== s && c.note.folded { c.order(.below, relativeTo: s.windowNumber) } }
    /// 排成一排、一列
    func lay(_ w: Rules.Way) { again(Rules.rows(cats.count, w, Self.most(w, CGPoint(x: x, y: y)), back: back(w))); inside(); settle(); sort() }
    /// 換成這些格子；沒說順序就照原本的由上而下、由左而右
    fileprivate func again(_ c: [Rules.Cell], _ o: [Int]? = nil) { let o = o ?? Rules.order(cells); cats = o.map { cats[$0] }; cells = c }
    /// 甩過去接在別隻後面，整條比螢幕還長：全部重排，貼著邊折成兩列
    fileprivate func fit(_ w: Rules.Way, _ p: CGPoint) {
        let k = cells.map(w == .row ? \.c : \.r), n = Self.most(w, p); guard k.max()! - k.min()! >= n else { return }; if w == .row { y = p.y } else { x = p.x }; again(Rules.rows(cats.count, w, n, back: Self.back(w, p)))
    }
    private func back(_ w: Rules.Way) -> Bool { Self.back(w, CGPoint(x: x, y: y)) }
    private static func back(_ w: Rules.Way, _ p: CGPoint) -> Bool { let v = Sheet.room(p); return w == .row ? p.y > v.midY : p.x > v.midX }
    /// 這個螢幕一排（一列）最多放幾隻
    private static func most(_ w: Rules.Way, _ p: CGPoint) -> Int { let v = Sheet.room(p); return max(2, Int(w == .row ? (v.width - 8) / Rules.across : (v.height - 8) / Rules.down)) }
    fileprivate var box: CGRect {
        let c = cells.map(\.c), r = cells.map(\.r), a = point(.init(c: c.min() ?? 0, r: r.min() ?? 0)), b = point(.init(c: c.max() ?? 0, r: r.max() ?? 0)); return CGRect(x: a.x, y: a.y, width: b.x - a.x + Shape.headSize.width, height: b.y - a.y + Shape.headSize.height)
    }
    /// 整群拉回螢幕裡
    func inside() { let b = box, v = Sheet.room(b.origin); x += max(v.minX + 4, min(b.minX, v.maxX - b.width - 4)) - b.minX; y += max(v.minY + 4, min(b.minY, v.maxY - b.height - 4)) - b.minY }
    /// 打開其中一張：放在整群旁邊，別的貓才點得到
    func beside(_ s: Sheet) -> CGRect {
        let p = point(s), n = s.note, b = box, v = Sheet.room(p); var q = p
        if b.width > b.height * 1.3 { q.y = b.maxY + 5; if q.y + n.h > v.maxY - 4 { q.y = b.minY - n.h - 5 } } else { q.x = b.maxX + 7; if q.x + n.w > v.maxX - 4 { q.x = b.minX - n.w - 7 } }
        return CGRect(x: max(v.minX, min(q.x, v.maxX - n.w - 4)), y: max(v.minY, min(q.y, v.maxY - n.h - 4)), width: n.w, height: n.h)
    }
    /// 這一隻的哪一邊是空的：提示的小字放那裡才不會蓋到別隻
    func free(_ s: Sheet) -> [Edge] { let c = cell(s); return [(Edge.right, 1, 0), (.below, 0, 1), (.above, 0, -1), (.left, -1, 0)].filter { !cells.contains(c + .init(c: $0.1, r: $0.2)) }.map(\.0) }
    enum Edge { case right, below, above, left }

    // MARK: 一鍵全部收好

    /// 一鍵排隊排成什麼樣子：照上次、一排、一列
    enum Kind: String, CaseIterable { case last = "", row, column }
    private struct Before { let folded: Bool, at: CGPoint, seat: Note.Seat? }
    private static var before: [String: Before] = [:]
    private static var sheets: [Sheet] { Store.shown.compactMap(Sheet.of) }
    private static var lined: Bool { let l = sheets; return !l.isEmpty && l.allSatisfy { $0.note.folded && ($0.line != nil || l.count == 1) } }
    /// 剛收好、還沒動過：再按一次就全部放回去
    static var canPutBack: Bool { !before.isEmpty && lined && sheets.allSatisfy { before[$0.note.id] != nil } }
    static func tidy() {
        if Sheet.hidden { Sheet.hideAll(false) }; let l = sheets; guard !l.isEmpty else { return }; if canPutBack { return putBack() }
        // 有現成的一群就照牠們的樣子和位置，沒有就照上次的；第一次在右上角排成一列
        let old = all.max { $0.cats.count < $1.cats.count }, kind = Kind(rawValue: Prefs.d.string(forKey: "lineAs") ?? "") ?? .last
        let was = old.map { q in zip(q.cats, q.cells).map { ($0.note.id, $1) } } ?? (Prefs.d.stringArray(forKey: "lineShape") ?? []).compactMap { let w = $0.split(separator: " "); return w.count == 3 ? Int(w[1]).flatMap { c in Int(w[2]).map { (String(w[0]), Rules.Cell(c: c, r: $0)) } } : nil }
        var o = old.map { CGPoint(x: $0.x, y: $0.y) }; if o == nil, let a = Prefs.d.array(forKey: "lineAt") as? [Double], a.count == 2, Sheet.onScreen(CGPoint(x: a[0], y: a[1])) { o = CGPoint(x: a[0], y: a[1]) }
        let v = Sheet.room(o ?? .zero), at = o ?? CGPoint(x: v.maxX - Shape.headSize.width - 14, y: v.minY + 14), first = Rules.order(was.map(\.1)).map { was[$0].0 }, order = first.compactMap { i in l.first { $0.note.id == i } } + l.filter { !first.contains($0.note.id) }
        func rows(_ w: Rules.Way) -> [Rules.Cell] { Rules.rows(order.count, w, most(w, at), back: back(w, at)) }
        var new = kind == .last && !was.isEmpty ? Rules.again(order.map(\.note.id), was.map { (id: $0.0, at: $0.1) }) : rows(kind == .row ? .row : .column)
        if kind == .last, (new.map(\.c).max()! - new.map(\.c).min()! + 1) > most(.row, at) || (new.map(\.r).max()! - new.map(\.r).min()! + 1) > most(.column, at) { new = rows(Set(new.map(\.r)).count == 1 ? .row : .column) }
        if lined, all.count < 2, order.count < 2 || zip(order, new).allSatisfy({ old?.cell($0) == $1 }) { for s in l { s.view.hello(0) }; return }   // 本來就排好了：大家眨個眼
        for s in l where s.line == nil || before[s.note.id] == nil { before[s.note.id] = Before(folded: s.note.folded, at: s.line != nil && s.note.folded ? s.line!.point(s) : s.spot, seat: s.note.line) }
        for s in l where !s.note.folded { s.fold() }; guard l.count > 1 else { return }
        for q in all { q.cats.forEach { $0.line = nil }; q.gone() }; let q = Line(at.x, at.y); q.join(order, new); q.inside(); q.settle(); q.sort()
    }
    private static func putBack() {
        let l = sheets, was = before; before = [:]; for q in all { q.cats.forEach { $0.line = nil }; q.gone() }
        for s in l { guard let b = was[s.note.id] else { continue }; s.note.line = b.seat; Glide.stop(s); if b.folded { s.note.x = b.at.x; s.note.y = b.at.y; Glide.to(s, b.at) } else { s.turn(false, CGRect(origin: b.at, size: CGSize(width: s.note.w, height: s.note.h))) }; Store.later(s.note) }
        restore(); Store.flush()
    }
}

/// 拖貓頭：平常拖一隻，整群一起走；按住 Shift 只帶走那一隻。靠近別隻就吸過去，靠到中間就把別隻擠開
@MainActor final class Carry {
    private let lead: Sheet, line: Line?, from: Line?, lines: [Line], cats: [Sheet], start: CGPoint; private var mine: [Rules.Cell]
    /// 帶走一隻時：原本的格子（牠那格空著）、補上之後的格子
    private var hole: [Rules.Cell] = [], shut: [Rules.Cell] = [], seat = Rules.Cell(c: 0, r: 0), home = false
    private var spot: Rules.Spot?, off = CGPoint.zero, since = 0.0, aim = CGPoint.zero, timer: Timer?, trail: [(t: Double, p: CGPoint)] = []
    init(_ s: Sheet, alone: Bool) {
        lead = s; let q = s.line; line = alone ? nil : q; from = alone ? q : nil; start = q.map { alone ? $0.point(s) : CGPoint(x: $0.x, y: $0.y) } ?? s.spot; mine = line?.cells ?? [.init(c: 0, r: 0)]
        if let from { let i = from.cats.firstIndex { $0 === s }!; seat = from.cells[i]; hole = from.cells; hole.remove(at: i); shut = Rules.without(from.cells, i); from.take(s, hole); home = true }
        let l = line; lines = Line.all.filter { $0 !== l }; cats = Sheet.all.filter { $0 !== s && $0.line == nil && $0.note.folded && $0.isVisible }
        for c in line?.cats ?? [s] { Glide.stop(c) }; aim = start; if s.spot != (line?.point(s) ?? start) { off = CGPoint(x: s.spot.x - (line?.point(s) ?? start).x, y: s.spot.y - (line?.point(s) ?? start).y); since = Glide.now }
    }
    private var near: [Rules.Group] { lines.map(\.group) + cats.map { .init(x: $0.note.x, y: $0.note.y, cells: [.init(c: 0, r: 0)]) } }
    /// d：滑鼠從按下去的地方走了多遠
    func to(_ d: CGPoint) {
        if trail.last?.p != d { trail.append((Glide.now, d)); if trail.count > 40 { trail.removeFirst(20) } }
        let p = CGPoint(x: start.x + d.x, y: start.y + d.y), back = from != nil && hypot(d.x, d.y) <= Rules.reach
        if let from, back != home { home = back; from.set(back ? hole : shut); if spot?.push != true || lines[spot!.group] !== from { from.settle(from: start) } }   // 走遠了，後面的才補上來
        let new = Prefs.d.bool(forKey: "lineUp") && !back ? Rules.snap(.init(x: p.x, y: p.y, cells: mine), near) : nil
        let there = back ? start : new.map { let g = near[$0.group]; return CGPoint(x: g.x + Double($0.at.c) * Rules.across, y: g.y + Double($0.at.r) * Rules.down) } ?? p
        if new != spot {
            if let o = spot, o.push, new?.push != true || new?.group != o.group { lines[o.group].settle(from: aim) }
            if let n = new, n.push { let q = lines[n.group]; q.settle(n.cells, from: there); for (i, s) in q.cats.enumerated() where n.cells[i] != q.cells[i] { s.view.hello(0) } }   // 被擠的瞇一下眼
        }
        if (new == nil) != (spot == nil) || new != nil && new != spot { let e = left; off = CGPoint(x: aim.x + e.x - there.x, y: aim.y + e.y - there.y); since = Glide.now }   // 吸過去、拉開都是滑的
        spot = new; aim = there; place()
    }
    /// 還差多少沒滑到
    private var left: CGPoint { let t = min(1, (Glide.now - since) / 0.13), k = pow(1 - t, 3); return Glide.still ? .zero : CGPoint(x: off.x * k, y: off.y * k) }
    private func place() {
        let e = left, p = CGPoint(x: aim.x + e.x, y: aim.y + e.y); if let line { line.move(p); line.settle(glide: false) } else { lead.put(p) }
        if e == .zero { timer?.invalidate(); timer = nil } else if timer == nil { let t = Timer(timeInterval: 1 / 120, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.place() } }; RunLoop.main.add(t, forMode: .common); timer = t }
    }
    /// 放開前那一瞬間有多快；停下來才放就是 0
    private var speed: CGPoint {
        let t = Glide.now, l = trail.filter { $0.t > t - 0.09 }; guard let a = l.first, let b = l.last, b.t > t - 0.05, b.t - a.t > 0.012 else { return .zero }; return CGPoint(x: (b.p.x - a.p.x) / (b.t - a.t), y: (b.p.y - a.p.y) / (b.t - a.t))
    }
    /// 甩出去：整群貼著螢幕邊排好；那裡有別隻就靠過去
    private func toss(_ v: CGPoint) -> (w: Rules.Way, p: CGPoint)? {
        guard !home, Prefs.d.bool(forKey: "lineUp") else { return nil }; let r = Sheet.room(aim), z = Shape.headSize, b = line?.box ?? CGRect(origin: aim, size: z)
        guard let t = Rules.toss((b.minX, b.minY, b.width, b.height), mine.count, (z.width, z.height), (v.x, v.y), (r.minX, r.minY, r.width, r.height)) else { return nil }; let l = near, (g, s) = Rules.land(t.g, l, t.way, t.lo, t.hi)
        if let o = spot, o.push, s?.push != true || s?.group != o.group { lines[o.group].settle(from: aim) }; line?.again(g.cells, Rules.Press.order(mine, t.way, (t.way == .column ? v.x : v.y) > 0)); mine = g.cells
        spot = s; aim = s.map { CGPoint(x: l[$0.group].x + Double($0.at.c) * Rules.across, y: l[$0.group].y + Double($0.at.r) * Rules.down) } ?? CGPoint(x: g.x, y: g.y); return (t.way, CGPoint(x: t.g.x, y: t.g.y))
    }
    /// 回傳是不是甩出去的
    @discardableResult func done() -> Bool {
        timer?.invalidate(); timer = nil; line?.move(aim); let v = speed, l = line, at = Dictionary(uniqueKeysWithValues: (l?.cats ?? [lead]).map { (ObjectIdentifier($0), l?.point($0) ?? aim) }), edge = toss(v), flung = edge != nil, movers = l?.cats ?? [lead]; l?.move(aim)
        func slide(_ to: [CGPoint]) { if let edge { Glide.toss(movers, movers.map { at[ObjectIdentifier($0)]! }, to, edge.w, v) } }
        if home, let from { from.join([lead], [seat]); from.settle(); from.sort(); return false }
        if let n = spot {
            let q = n.group < lines.count ? lines[n.group] : Line(near[n.group].x, near[n.group].y); if n.group >= lines.count { q.join([cats[n.group - lines.count]], n.cells) } else { q.set(n.cells) }
            line?.gone(); q.join(movers, mine.map { $0 + n.at }); if let edge { q.fit(edge.w, edge.p); q.inside() }; slide(movers.map(q.point)); q.settle(); q.sort(); for s in q.cats where s.note.folded && !(flung && movers.contains { $0 === s }) { s.view.hello(0) }   // 排好了，大家眨個眼
        } else if let line { slide(movers.map(line.point)); line.settle(); line.sort() } else { if flung { slide([aim]) } else { Glide.to(lead, aim) }; lead.note.x = aim.x; lead.note.y = aim.y; Store.save(lead.note) }
        if let from, !from.cats.isEmpty { from.sort() }; return flung
    }
}

/// 讓貓頭滑過去，不是跳過去：像彈簧一樣，慢慢讓開、稍微過頭再回來。都到了就停，不會一直跑
@MainActor enum Glide {
    private struct One { let s: Sheet; var p: CGPoint, v = CGPoint.zero, b: CGPoint, go: Double, w = 17.0, z = 0.74, way: ((Double) -> CGPoint?)? = nil }
    private static var going: [ObjectIdentifier: One] = [:], timer: Timer?, last = 0.0
    static var now: Double { ProcessInfo.processInfo.systemUptime }
    static var still: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    /// 半路改去別的地方，速度接著走，不會頓一下
    static func to(_ s: Sheet, _ b: CGPoint, wait: Double = 0) {
        let k = ObjectIdentifier(s); if var g = going[k] { if g.b != b { g.b = b; g.way = nil; going[k] = g }; return }; let a = s.spot; guard a != b else { return }
        guard s.isVisible, !still else { return s.put(b) }
        going[k] = One(s: s, p: a, b: b, go: now + min(wait, 0.2)); run()
    }
    /// 甩出去的：接著放開時的速度滑，一隻隻擠到邊上，不會衝過頭；撞到的時候瞇一下眼。a：現在排成的樣子，b：要去的地方
    static func toss(_ l: [Sheet], _ a: [CGPoint], _ b: [CGPoint], _ w: Rules.Way, _ v: CGPoint) {
        let p = Rules.Press(a.map { ($0.x, $0.y) }, (b[0].x, b[0].y), w, (v.x, v.y)), line = b.indices.allSatisfy { let d = Double($0); return hypot(b[$0].x - b[0].x - (w == .row ? d * Rules.across : 0), b[$0].y - b[0].y - (w == .row ? 0 : d * Rules.down)) < 1 }, k = 45.0
        for (i, s) in l.enumerated() where s.note.folded {
            guard s.isVisible, !still else { stop(s); s.put(b[i]); continue }; let x = b[i].x - s.spot.x, y = b[i].y - s.spot.y; func cap(_ v: Double, _ d: Double) -> Double { v * d <= 0 ? 0 : max(-k * abs(d), min(k * abs(d), v)) }   // 折成兩列的那種就各走各的
            going[ObjectIdentifier(s)] = One(s: s, p: s.spot, v: CGPoint(x: cap(v.x, x), y: cap(v.y, y)), b: b[i], go: now, w: line ? k : 14, z: 1, way: line ? { t in t < p.last ? { CGPoint(x: $0.x, y: $0.y) }(p.at(t, i)) : nil } : nil); s.view.hello(max(0.01, p.hit[i]))
        }; run()
    }
    private static func run() {
        if timer == nil { last = now; let t = Timer(timeInterval: 1 / 120, repeats: true) { _ in MainActor.assumeIsolated { step() } }; RunLoop.main.add(t, forMode: .common); timer = t }
    }
    static func stop(_ s: Sheet) { going[ObjectIdentifier(s)] = nil; if going.isEmpty { timer?.invalidate(); timer = nil } }
    private static func step() {
        let t = now, dt = min(0.05, t - last), n = max(1, Int((dt / 0.004).rounded(.up))), h = dt / Double(n); last = t
        for (k, g) in going where g.go <= t {
            var g = g; let w = g.w, z = g.z, on = g.way?(t - g.go), b = on ?? g.b; for _ in 0..<n { g.v.x += (-w * w * (g.p.x - b.x) - 2 * z * w * g.v.x) * h; g.v.y += (-w * w * (g.p.y - b.y) - 2 * z * w * g.v.y) * h; g.p.x += g.v.x * h; g.p.y += g.v.y * h }
            if on == nil, hypot(g.p.x - g.b.x, g.p.y - g.b.y) < 0.4, hypot(g.v.x, g.v.y) < 12 { stop(g.s); g.s.put(g.b) } else { going[k] = g; g.s.put(g.p) }
        }
    }
}
