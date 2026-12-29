import Foundation

/// 待辦的打字規則。只碰文字，不碰畫面；Windows 版（windows/Rules.cs）是同一套，兩邊都要通過 shared/cases.json。
/// 便簽的內容就是一段純文字，行首有 ☐ 或 ☑ 的那一行就是待辦，所以復原、拷貝、存檔都不用另外處理。
/// 位置一律用 UTF-16 算，Swift 的 NSString 和 C# 的 string 才會一樣。
enum Rules {
    static let open: unichar = 0x2610, done: unichar = 0x2611
    static let longestTitle = 24, daysInBin = 30

    /// 把 range 換成 with，游標放到 caret
    struct Change: Equatable { var range: NSRange, with: String, caret: NSRange }

    static func isMark(_ c: unichar) -> Bool { c == open || c == done }
    static func lineStart(_ s: NSString, _ i: Int) -> Int { var i = i; while i > 0, s.character(at: i - 1) != 10 { i -= 1 }; return i }
    static func lineEnd(_ s: NSString, _ i: Int) -> Int { var i = i; while i < s.length, s.character(at: i) != 10 { i += 1 }; return i }
    /// 這一行是不是待辦；i 是行首
    static func mark(_ s: NSString, _ i: Int) -> unichar? { guard i < s.length, isMark(s.character(at: i)), i == 0 || s.character(at: i - 1) == 10 else { return nil }; return s.character(at: i) }
    private static func blank(_ s: String) -> Bool { s.allSatisfy { $0 == " " || $0 == "\t" || $0 == "\u{3000}" } }

    // MARK: Return

    /// 待辦裡按 Return 接下一項；空的一項再按一次就離開清單；plain（⇧Return）只換行
    static func enter(_ s: NSString, _ sel: NSRange, plain: Bool = false) -> Change {
        let a = sel.location, l = lineStart(s, a)
        guard !plain, a > l, mark(s, l) != nil else { return Change(range: sel, with: "\n", caret: NSRange(location: a + 1, length: 0)) }
        if sel.length == 0 {
            let e = lineEnd(s, a)
            if blank(s.substring(with: NSRange(location: l + 1, length: e - l - 1))) { return Change(range: NSRange(location: l, length: e - l), with: "", caret: NSRange(location: l, length: 0)) }
            if a == l + 1 { return Change(range: NSRange(location: l, length: 0), with: "☐\n", caret: NSRange(location: a + 2, length: 0)) }   // 游標在最前面：上面多一項，這一項原封不動
        }
        return Change(range: swallow(s, sel, "\n☐"), with: "\n☐", caret: NSRange(location: a + 2, length: 0))
    }

    // MARK: 其他的打字、刪除、貼上

    /// 要換行接在一起時，把後面那行行首的圓圈一起吃掉，圓圈才不會跑到句子中間
    private static func swallow(_ s: NSString, _ r: NSRange, _ with: String) -> NSRange {
        let e = r.location + r.length
        guard r.length > 0, mark(s, e) != nil, !with.hasSuffix("\n"), !(with.isEmpty && r.location == lineStart(s, r.location)) else { return r }
        return NSRange(location: r.location, length: r.length + 1)
    }
    /// 每次改動先過這裡；回 nil 就是照原樣改
    static func edit(_ s: NSString, _ range: NSRange, _ insert: String) -> Change? {
        var r = range, t = insert.replacingOccurrences(of: "\r\n", with: "\n"); for c in ["\r", "\u{2028}", "\u{2029}"] { t = t.replacingOccurrences(of: c, with: "\n") }
        let l = lineStart(s, r.location); var todo = r.location > l && mark(s, l) != nil
        if r.length == 0, r.location == l, mark(s, l) != nil, !t.isEmpty, !t.hasSuffix("\n") { r.location += 1; todo = true }
        if (t as NSString).length > 1 {
            var out: [String] = []
            for (n, x) in t.components(separatedBy: "\n").enumerated() {
                let (m, body) = peel(x)
                if n == 0 { out.append((r.location == l && !todo ? m : "") + body) } else { out.append((m.isEmpty && todo && !blank(body) ? "☐" : m) + body) }
            }
            t = out.joined(separator: "\n")
        }
        r = swallow(s, r, t)
        return r == range && t == insert ? nil : Change(range: r, with: t, caret: NSRange(location: r.location + (t as NSString).length, length: 0))
    }
    /// 「- [ ] 買牛奶」「☐ 買牛奶」→（☐，買牛奶）
    static func peel(_ x: String) -> (mark: String, body: String) {
        for (p, m) in [(#"^\s*(?:[-*+]\s+)?\[ \]\s+"#, "☐"), (#"^\s*(?:[-*+]\s+)?\[[xX]\]\s+"#, "☑"), (#"^\s*[☐□]\s?"#, "☐"), (#"^\s*[☑☒✅]\s?"#, "☑")] {
            if let r = x.range(of: p, options: .regularExpression) { return (m, String(x[r.upperBound...])) }
        }
        return ("", x)
    }

    // MARK: 按鈕

    /// 清單按鈕：選到的幾行全部變待辦；已經都是的話就變回普通文字
    static func list(_ s: NSString, _ sel: NSRange) -> Change {
        var last = sel.location + sel.length; if sel.length > 0, s.character(at: last - 1) == 10 { last -= 1 }
        let a = lineStart(s, sel.location), e = lineEnd(s, last), old = s.substring(with: NSRange(location: a, length: e - a)).components(separatedBy: "\n")
        func has(_ x: String) -> Bool { x.utf16.first.map(isMark) ?? false }
        let some = old.contains { !blank($0) }, hit = old.filter { !some || !blank($0) }, off = hit.allSatisfy(has)
        let t = old.map { off ? (has($0) ? String($0.dropFirst()) : $0) : (has($0) || (some && blank($0)) ? $0 : "☐" + $0) }.joined(separator: "\n")
        let whole = NSRange(location: a, length: e - a), n = (t as NSString).length
        if sel.length > 0 { return Change(range: whole, with: t, caret: NSRange(location: a, length: n)) }
        return Change(range: whole, with: t, caret: NSRange(location: max(a, sel.location + n - whole.length), length: 0))
    }
    /// 打勾／取消；i 是這一行的任何位置
    static func tick(_ s: NSString, _ i: Int) -> Change? {
        let l = lineStart(s, i); guard let m = mark(s, l) else { return nil }
        return Change(range: NSRange(location: l, length: 1), with: m == open ? "☑" : "☐", caret: NSRange(location: i, length: 0))
    }
    /// 游標不能停在圓圈前面。left＝往左走過來的，就到上一行的尾巴
    static func caret(_ s: NSString, _ i: Int, left: Bool = false) -> Int { mark(s, i) == nil ? i : left && i > 0 ? i - 1 : i + 1 }

    // MARK: 摘要

    /// 第一行短的話當標題，字大一點
    static func titleLength(_ s: NSString) -> Int { let e = lineEnd(s, 0); return e <= longestTitle && mark(s, 0) == nil ? e : 0 }
    /// 標題（收起來、最近刪除時顯示）、還剩幾件、做完幾件
    static func sum(_ text: String) -> (title: String, left: Int, done: Int) {
        var title = "", a = 0, b = 0
        for x in text.components(separatedBy: "\n") {
            let m = x.utf16.first ?? 0; if m == open { a += 1 } else if m == done { b += 1 }
            if title.isEmpty { title = (isMark(m) ? String(x.dropFirst()) : x).trimmingCharacters(in: .whitespaces) }
        }
        if (title as NSString).length > longestTitle { title = String(title.prefix(longestTitle - 1)) + "…" }
        return (title, a, b)
    }
    /// 拷貝到別的地方時，圓圈後面空一格比較好讀
    static func forCopy(_ s: String) -> String { s.components(separatedBy: "\n").map { x in x.utf16.first.map(isMark) == true ? "\(x.first!) \(x.dropFirst())" : x }.joined(separator: "\n") }

    // MARK: 字的樣子

    /// 每個字的樣子收成一個數字：1 粗、2 斜、再來三個位元是螢光筆、再三個是底線（0 沒有，1 起是第幾種顏色）、256 刪除線
    static let bold = 1, slant = 2, struck = 256, plain = 1 | 2 | 256, marks = ["yellow", "pink", "green", "blue"], unders = ["red", "orange", "green", "blue"]
    static func mark(of k: Int) -> Int { k >> 2 & 7 }
    static func under(of k: Int) -> Int { k >> 5 & 7 }
    static func marked(_ k: Int, _ n: Int) -> Int { k & ~28 | n << 2 }
    static func undered(_ k: Int, _ n: Int) -> Int { k & ~224 | n << 5 }
    /// 存檔時寫成字：「bold mark-yellow」。看不懂的字跳過
    static func say(_ k: Int) -> String {
        ((k & bold != 0 ? ["bold"] : []) + (k & slant != 0 ? ["italic"] : []) + (k & struck != 0 ? ["strike"] : []) + (mark(of: k) > 0 ? ["mark-" + marks[mark(of: k) - 1]] : []) + (under(of: k) > 0 ? ["line-" + unders[under(of: k) - 1]] : [])).joined(separator: " ")
    }
    static func hear(_ s: String) -> Int {
        var k = 0
        for w in s.split(separator: " ") {
            if w == "bold" { k |= bold } else if w == "italic" { k |= slant } else if w == "strike" { k |= struck } else if w.hasPrefix("mark-"), let n = marks.firstIndex(of: String(w.dropFirst(5))) { k = marked(k, n + 1) } else if w.hasPrefix("line-"), let n = unders.firstIndex(of: String(w.dropFirst(5))) { k = undered(k, n + 1) }
        }
        return k
    }
    /// 一段連在一起、樣子一樣的字
    struct Run: Codable, Equatable { var at: Int, len: Int, look: String; enum CodingKeys: String, CodingKey { case at, len, look = "as" } }
    static func runs(_ l: [Int]) -> [Run] {
        var out: [Run] = [], i = 0; while i < l.count { var e = i + 1; while e < l.count, l[e] == l[i] { e += 1 }; if l[i] != 0 { out.append(Run(at: i, len: e - i, look: say(l[i]))) }; i = e }; return out
    }
    /// 攤成一個字一個數字；檔案被改過、超出文字的部分不管
    static func looks(_ r: [Run], _ count: Int) -> [Int] {
        var l = [Int](repeating: 0, count: count); func near(_ n: Int) -> Int { min(1 << 30, max(-1 << 30, n)) }
        for x in r { let k = hear(x.look), a = max(0, near(x.at)), e = min(count, near(x.at) + near(x.len)); if a < e { for i in a..<e { l[i] = merge(l[i], k) } } }; return l
    }
    private static func merge(_ a: Int, _ b: Int) -> Int { (a | b) & plain | (mark(of: b) > 0 ? b : a) & 28 | (under(of: b) > 0 ? b : a) & 224 }

    /// 一段字換成另一段之後，新的每個字是什麼樣子：只是加減圓圈的行照舊，其他用正在用的樣子
    static func carry(_ old: String, _ looks: [Int], _ new: String, _ pen: Int) -> [Int] {
        let a = old.components(separatedBy: "\n"), b = new.components(separatedBy: "\n"); var out: [Int] = [], at = 0
        func cut(_ x: String) -> (Int, String) { let m = x.utf16.first.map(isMark) == true; return (m ? 1 : 0, m ? String(x.dropFirst()) : x) }
        for (i, x) in b.enumerated() {
            if i > 0 { out.append(0) }; let (m, body) = cut(x), n = body.utf16.count; out += [Int](repeating: 0, count: m)
            if a.count == b.count { let (k, was) = cut(a[i]); out += was == body ? looks[(at + k)..<(at + k + n)] : ArraySlice(repeating: pen, count: n); at += a[i].utf16.count + 1 } else { out += [Int](repeating: pen, count: n) }
        }
        return out
    }

    // MARK: 字的大小

    static let sizes = [12.0, 14, 16, 18, 21, 24, 28], normal = 14.0
    static func size(_ s: Double, _ step: Int) -> Double { let i = sizes.enumerated().min { abs($0.1 - s) < abs($1.1 - s) }!.0; return sizes[min(sizes.count - 1, max(0, i + step))] }
    /// 一行多高、字的底在哪、標題多大
    static func row(_ s: Double) -> Double { (s * 1.5 + 5).rounded() }
    static func base(_ s: Double) -> Double { (row(s) - s * 0.5 - 1).rounded() }
    static func title(_ s: Double) -> Double { (s * 8 / 7).rounded() }

    // MARK: 圖片

    /// 便簽上的一張圖。line 有數字＝釘在那一行（0 起算）下面，自己佔幾行；沒有＝拿下釘子，放在 x、y，不佔行
    struct Pic: Codable, Equatable { var file: String, w: Double, h: Double, line: Int?, x = 0.0, y = 0.0; enum CodingKeys: String, CodingKey { case file, w, h, line = "under", x, y } }
    static let picGap = 8.0, picLeast = 48.0
    /// 同一行下面的幾張圖：由左排到右，放不下就換下一層；每一層佔整數行，下面的字才會踩在虛線上
    static func flow(_ z: [(w: Double, h: Double)], _ width: Double, _ row: Double) -> (at: [(x: Double, y: Double)], rows: Int) {
        var at: [(x: Double, y: Double)] = [], rows = 0, i = 0
        while i < z.count {
            var e = i, x = 0.0, high = 0.0; while e < z.count, e == i || x + z[e].w <= width { x += z[e].w + picGap; high = max(high, z[e].h); e += 1 }
            let n = Int(((high + picGap) / row).rounded(.up)); x = 0
            for k in i..<e { at.append((x, Double(rows) * row + (Double(n) * row - high) / 2)); x += z[k].w + picGap }; rows += n; i = e
        }
        return (at, rows)
    }
    /// 改字之後，釘在第 line 行下面的圖該跟到第幾行。在一行的尾巴按 Return，圖留在原地，新的一行在圖下面
    static func follow(_ line: Int, _ old: NSString, _ r: NSRange, _ with: String) -> Int {
        func count(_ s: String) -> Int { s.utf16.reduce(0) { $0 + ($1 == 10 ? 1 : 0) } }
        let a = count(old.substring(to: r.location)), b = a + count(old.substring(with: r)), k = count(with); if line < a { return line }; if line > b { return line + k - (b - a) }
        return with.hasPrefix("\n") && lineEnd(old, NSMaxRange(r)) == NSMaxRange(r) && line == b ? a : a + k
    }

    // MARK: 貓頭排隊

    /// 貓頭放在格子上，一隻一格，往右往下變大
    struct Cell: Hashable { var c: Int, r: Int; static func + (a: Cell, b: Cell) -> Cell { Cell(c: a.c + b.c, r: a.r + b.r) }; static func - (a: Cell, b: Cell) -> Cell { Cell(c: a.c - b.c, r: a.r - b.r) } }
    enum Way: String, Codable { case row, column; var step: Cell { self == .row ? Cell(c: 1, r: 0) : Cell(c: 0, r: 1) } }
    static let across = 49.0, down = 40.0, reach = 16.0
    private static func touch(_ a: Cell, _ b: Cell) -> Bool { abs(a.c - b.c) + abs(a.r - b.r) == 1 }
    /// 靠在一起的各算一塊；回傳每一塊有哪幾隻
    static func parts(_ l: [Cell]) -> [[Int]] {
        var left = Array(l.indices), out: [[Int]] = []
        while let f = left.first { var p = [f], k = 0; left.removeFirst(); while k < p.count { let n = left.filter { touch(l[$0], l[p[k]]) }; p += n; left.removeAll(where: n.contains); k += 1 }; out.append(p.sorted()) }
        return out
    }
    static func whole(_ l: [Cell]) -> Bool { parts(l).count < 2 }
    static func clear(_ l: [Cell]) -> Bool { Set(l).count == l.count }
    /// 由上而下、由左而右
    static func order(_ l: [Cell]) -> [Int] { l.indices.sorted { (l[$0].r, l[$0].c) < (l[$1].r, l[$1].c) } }

    /// 一群貓頭（一隻也算）：0,0 那一格的左上角在 x、y
    struct Group { var x: Double, y: Double, cells: [Cell] }
    /// 靠上去之後：靠在第幾群、拖著的那群的 0,0 在哪一格、原本那群各自該在哪一格（插隊時會被擠開）
    struct Spot: Equatable { var group: Int, at: Cell, cells: [Cell], push = false }
    /// 拖著的那群現在在 g 的位置，離誰夠近就吸過去；太遠回 nil。四面都能靠；同一排、同一列的可以插進中間，把後面的擠開
    static func snap(_ g: Group, _ near: [Group]) -> Spot? {
        var best: (d: Double, s: Spot)?; let m = g.cells
        func see(_ d: Double, _ s: Spot) { if d < best?.d ?? .infinity { best = (d, s) } }
        for (i, t) in near.enumerated() {
            let dx = (g.x - t.x) / across, dy = (g.y - t.y) / down; guard abs(dx) < 1000, abs(dy) < 1000 else { continue }
            let o = Cell(c: Int(dx.rounded()), r: Int(dy.rounded())), put = m.map { $0 + o }, d = hypot((dx - Double(o.c)) * across, (dy - Double(o.r)) * down)
            if d <= reach, !put.contains(where: t.cells.contains), put.contains(where: { a in t.cells.contains { touch(a, $0) } }) { see(d, Spot(group: i, at: o, cells: t.cells)) }
            for w in [Way.row, .column] {   // 插隊：拖著的那群正好疊在兩隻中間
                let l = m.sorted { ($0.c, $0.r) < ($1.c, $1.r) }; guard zip(l, l.dropFirst()).allSatisfy({ $1 - $0 == w.step }) else { continue }; let half = Double(l.count) / 2
                for c in t.cells where t.cells.contains(c + w.step) {
                    let o = c + w.step - l[0], x = (dx - Double(o.c) + (w == .row ? half : 0)) * across, y = (dy - Double(o.r) + (w == .column ? half : 0)) * down
                    guard w == .row ? abs(x) <= across / 2 && abs(y) <= 14 : abs(y) <= down / 2 && abs(x) <= 14 else { continue }
                    let put = m.map { $0 + o }, new = pushed(t.cells, put, w); if whole(new + put) { see(w == .row ? hypot(x / 2, y) : hypot(x, y / 2), Spot(group: i, at: o, cells: new, push: true)) }
                }
            }
        }
        return best?.s
    }
    /// 有貓插進來：擋到的往右（或往下）讓，讓的時候又擠到後面的
    private static func pushed(_ l: [Cell], _ put: [Cell], _ w: Way) -> [Cell] {
        var out = l, there = Set(put)
        for i in l.indices.sorted(by: { w == .row ? l[$0].c < l[$1].c : l[$0].r < l[$1].r }) { while there.contains(out[i]) { out[i] = out[i] + w.step }; if out[i] != l[i] { there.insert(out[i]) } }
        return out
    }
    /// 帶走第 i 隻：同一排後面的往前補；後面沒有就換下面的往上補。補了反而會散掉的話，整塊一起靠過來；都不行就留著空位
    static func without(_ l: [Cell], _ i: Int) -> [Cell] {
        let p = l[i]; var rest = l; rest.remove(at: i)
        for s in [Way.row.step, Way.column.step] {
            var run: Set<Cell> = [], q = p + s; while rest.contains(q) { run.insert(q); q = q + s }; let new = rest.map { run.contains($0) ? $0 - s : $0 }; if !run.isEmpty, clear(new), whole(new) { return new }
            let b = parts(rest); if b.count == 2 { let far = Set(b[1]), new = rest.indices.map { far.contains($0) ? rest[$0] - s : rest[$0] }; if clear(new), whole(new) { return new } }
        }
        return rest
    }
    /// 排成一排（一列）；一排放 most 隻，排不下就再來一排。back：往左（往上）加
    static func rows(_ n: Int, _ w: Way, _ most: Int = .max, back: Bool = false) -> [Cell] {
        (0..<n).map { let a = $0 % most, b = $0 / most * (back ? -1 : 1); return w == .row ? Cell(c: a, r: b) : Cell(c: b, r: a) }
    }
    /// 照上次的樣子：上次就在的回自己那格，新來的補空位，再有多的接在後面
    static func again(_ ids: [String], _ was: [(id: String, at: Cell)]) -> [Cell] {
        var out: [String: Cell] = [:]; for x in was where ids.contains(x.id) { out[x.id] = x.at }
        let old = order(was.map(\.at)).map { was[$0] }; var free = old.filter { !ids.contains($0.id) }.map(\.at)
        for x in ids where out[x] == nil {
            if !free.isEmpty { out[x] = free.removeFirst(); continue }; let l = Array(out.values); guard let low = l.map(\.r).max() else { out[x] = Cell(c: 0, r: 0); continue }
            let last = l.filter { $0.r == low }.map(\.c), wide = l.map(\.c).max()!, one = Set(l.map(\.c)).count == 1 && l.count > 1
            out[x] = !one && (Set(l.map(\.r)).count == 1 || last.max()! < wide) ? Cell(c: last.max()! + 1, r: low) : Cell(c: last.min()!, r: low + 1)
        }
        let l = ids.map { out[$0]! }; if clear(l), whole(l) { return l }
        let some = old.prefix(ids.count).map(\.at); if some.count == ids.count, whole(some), clear(some) { return some }
        return rows(ids.count, Set(was.map(\.at.r)).count > Set(was.map(\.at.c)).count ? .column : .row)
    }
}
