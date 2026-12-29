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
    /// 哪一種圖釘：看檔名，同一張圖永遠一樣，同一張便簽裡接連的幾張都不一樣。去背的圖沒有邊可以夾，只用貓爪、紙膠帶、貓手
    static func pin(_ file: String) -> Int { let (s, n) = marks(file); return file.hasSuffix(".png") ? [0, 5, 6][(s + n) % 3] : (s + n * 3) % 7 }
    /// 照片微微歪幾度（順時針是正），看檔名決定，所以每次打開都一樣。邊緣最多移動 3 點，碰不到上下的字
    static func lean(_ file: String, _ w: Double, _ h: Double) -> Double { let (s, n) = marks(file); return ((s + n) % 2 == 0 ? 1 : -1) * (0.45 + 0.055 * Double((s * 7 + n * 5) % 11)) * min(2.2, 6 / max(w, h) * 180 / .pi) }
    private static func marks(_ file: String) -> (Int, Int) { let p = file.split(separator: ".", omittingEmptySubsequences: false).map(String.init); return (p[0].utf8.reduce(0) { $0 + Int($1) }, p.count > 1 ? Int(p[p.count - 2]) ?? 0 : 0) }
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
    /// 甩出去：放開時夠快（每秒 1200 點以上），就順著甩的方向滑到螢幕邊，貼著邊排好：甩左右是一列，甩上下是一排，放不下就往裡面多排一列。
    /// a：那群的框，n：幾隻，head：一隻多大，v：放開時的速度，room：螢幕能用的範圍；lo、hi：沿著邊能放的範圍。太慢回 nil
    static func toss(_ a: (x: Double, y: Double, w: Double, h: Double), _ n: Int, _ head: (w: Double, h: Double), _ v: (x: Double, y: Double), _ room: (x: Double, y: Double, w: Double, h: Double)) -> (way: Way, g: Group, lo: Double, hi: Double)? {
        guard hypot(v.x, v.y) >= 1200 else { return nil }; let side = abs(v.x) >= abs(v.y), fore = (side ? v.x : v.y) > 0, most = max(2, Int(side ? (room.h - 8) / down : (room.w - 8) / across))
        let edge = side ? (fore ? room.x + room.w - 4 - head.w : room.x + 4) : (fore ? room.y + room.h - 4 - head.h : room.y + 4), t = max(0, side ? (edge - (fore ? a.x + a.w - head.w : a.x)) / v.x : (edge - (fore ? a.y + a.h - head.h : a.y)) / v.y)
        let long = Double(min(n, most) - 1) * (side ? down : across) + (side ? head.h : head.w), lo = (side ? room.y : room.x) + 4, hi = max(lo, (side ? room.y + room.h : room.x + room.w) - 4 - long)
        let at = min(hi, max(lo, floor((side ? a.y + a.h / 2 + v.y * t : a.x + a.w / 2 + v.x * t) - long / 2 + 0.5))); return (side ? .column : .row, Group(x: side ? edge : at, y: side ? at : edge, cells: rows(n, side ? .column : .row, most, back: fore)), lo, hi)
    }
    /// 甩過去怎麼擠成一列（一排）：整群先照原樣滑過去，最前面的撞到邊停住，後一隻頂上來從中間鑽進去，把前面的往兩邊推開，一隻接一隻。牠們圓圓的，碰到就滾開，不會疊在一起。
    /// a：現在的位置，照排好的順序；e：排好後第一隻的位置；v：放開時的速度
    struct Press {
        /// 擠好之後由上而下（由左而右）是原本的第幾隻。fore：往右、往下甩
        static func order(_ l: [Cell], _ w: Way, _ fore: Bool) -> [Int] {
            func lane(_ i: Int) -> Int { w == .column ? l[i].r : l[i].c }; func deep(_ i: Int) -> Int { (w == .column ? l[i].c : l[i].r) * (fore ? -1 : 1) }; let all = Set(l.indices.map(lane)).sorted()
            return all.enumerated().flatMap { n, x in
                var out: [Int] = [], up = n * 2 < all.count; for i in l.indices.filter({ lane($0) == x }).sorted(by: { deep($0) < deep($1) }) { let k = out.count; if k % 2 == 0 { out.insert(i, at: k / 2) } else { out.insert(i, at: up ? k / 2 : k / 2 + 1); up.toggle() } }; return out   // 正中間有一隻的時候，輪流從牠上面、下面鑽
            }
        }
        private let side: Bool, dir: Double, gap: Double, step: Double, m: [Double], lane: [Int], lead: [Bool], edge: Double, top: Double, land: Double, end: Double, far: Double, u: Double, pace: Double, slide: Double
        /// 每一隻什麼時候撞到邊、全部擠好要多久
        let hit: [Double], last: Double
        init(_ a: [(x: Double, y: Double)], _ e: (x: Double, y: Double), _ w: Way, _ v: (x: Double, y: Double)) {
            let side = w == .column, dir = (side ? v.x : v.y) < 0 ? -1.0 : 1, gap = side ? across : down, step = side ? down : across, m = a.map { (side ? $0.x : $0.y) * dir }, n = a.map { side ? $0.y : $0.x }, top = n.min()!, lane = n.map { Int((($0 - top) / step).rounded()) }
            lead = m.indices.map { i in !m.indices.contains { lane[$0] == lane[i] && m[$0] > m[i] + 1 } }; let edge = (side ? e.x : e.y) * dir, end = side ? e.y : e.x, far = max(0, edge - m.max()!), u = abs(side ? v.x : v.y), late = max(0, edge - m.min()! - far), lanes = lane.max()! + 1
            let pace = late == 0 ? 250 : max(450, late / 0.7), slide = min(0.45, 2 * far / (u + pace)); hit = m.map { max(0, slide + (edge - $0 - far) / pace) }; last = slide + late / pace
            land = min(end + step * Double(max(0, a.count - lanes)), max(end, top + (side ? v.y : v.x) * (u > 0 ? far / u : 0))); (self.lane, self.side, self.dir, self.gap, self.step, self.m, self.top, self.edge, self.end, self.far, self.u, self.pace, self.slide) = (lane, side, dir, gap, step, m, top, edge, end, far, u, pace, slide)
        }
        func at(_ t: Double, _ i: Int) -> (x: Double, y: Double) {
            let q = slide > 0 ? min(1, t / slide) : 1, go = t < slide ? far * q * q * (3 - 2 * q) + u * slide * q * (1 - q) * (1 - q) - pace * slide * q * q * (1 - q) : far + pace * (t - slide), to = m.map { min(edge, $0 + go) }
            let push = m.indices.map { k in lead[k] ? 1 : { 1 - $0 * $0 }(min(1, (edge - to[k]) / gap)).squareRoot() }, all = push.reduce(0, +), more = lead.filter { !$0 }.count
            // 整堆的上緣；自己那一排現在的正中間；擠進去之後的位置。還沒碰到邊的走正中間，一邊擠一邊過去
            let base = top + (land - top) * (far > 0 ? min(1, go / far) : 1) + (more > 0 ? (end - land) * (all - Double(m.count - more)) / Double(more) : 0), mine = m.indices.filter { lane[$0] == lane[i] }, mid = push.prefix(mine[0]).reduce(0, +) + mine.reduce(0) { $0 + push[$1] } / 2, seat = push.prefix(i).reduce(0, +) + push[i] / 2
            let n = base + step * (mid + (seat - mid) * push[i] - 0.5); return side ? (to[i] * dir, n) : (n, to[i] * dir)
        }
    }
    /// 滑到邊上時那裡已經有別隻：沿著邊往兩頭找最近的地方，靠得上去就靠，沒靠上也不會疊在一起。整條邊都沒空位，就接在那群的尾巴。w：邊是橫的還是直的；lo、hi：沿著邊能放的範圍
    static func land(_ g: Group, _ near: [Group], _ w: Way, _ lo: Double, _ hi: Double) -> (g: Group, s: Spot?) {
        func over(_ q: Group, _ near: [Group]) -> Bool { near.contains { t in t.cells.contains { a in q.cells.contains { b in abs(q.x - t.x + Double(b.c - a.c) * across) < across - 2 && abs(q.y - t.y + Double(b.r - a.r) * down) < down - 2 } } } }
        for k in 0..<500 { for s in k == 0 ? [0.0] : [1, -1] {
            var q = g; if w == .row { q.x += s * Double(k) * 8 } else { q.y += s * Double(k) * 8 }; let at = w == .row ? q.x : q.y; if k > 0, at < lo || at > hi { continue }
            if let s = snap(q, near) { return (q, s) }; if !over(q, near) { return (q, nil) }
        } }
        guard let i = near.firstIndex(where: { over(.init(x: g.x, y: g.y, cells: g.cells), [$0]) }) else { return (g, nil) }; let c = near[i].cells
        return (g, Spot(group: i, at: w == .row ? Cell(c: c.map(\.c).max()! + 1, r: c.map(\.r).min()!) : Cell(c: c.map(\.c).min()!, r: c.map(\.r).max()! + 1), cells: c))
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
