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

    /// 每個字的樣子收成一個數字：1 粗、2 斜、再來三個位元是螢光筆、再三個是底線（0 沒有，1 起是第幾種顏色）
    static let bold = 1, slant = 2, marks = ["yellow", "pink", "green", "blue"], unders = ["red", "orange", "green", "blue"]
    static func mark(of k: Int) -> Int { k >> 2 & 7 }
    static func under(of k: Int) -> Int { k >> 5 & 7 }
    static func marked(_ k: Int, _ n: Int) -> Int { k & ~28 | n << 2 }
    static func undered(_ k: Int, _ n: Int) -> Int { k & ~224 | n << 5 }
    /// 存檔時寫成字：「bold mark-yellow」。看不懂的字跳過
    static func say(_ k: Int) -> String {
        ((k & bold != 0 ? ["bold"] : []) + (k & slant != 0 ? ["italic"] : []) + (mark(of: k) > 0 ? ["mark-" + marks[mark(of: k) - 1]] : []) + (under(of: k) > 0 ? ["line-" + unders[under(of: k) - 1]] : [])).joined(separator: " ")
    }
    static func hear(_ s: String) -> Int {
        var k = 0
        for w in s.split(separator: " ") {
            if w == "bold" { k |= bold } else if w == "italic" { k |= slant } else if w.hasPrefix("mark-"), let n = marks.firstIndex(of: String(w.dropFirst(5))) { k = marked(k, n + 1) } else if w.hasPrefix("line-"), let n = unders.firstIndex(of: String(w.dropFirst(5))) { k = undered(k, n + 1) }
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
    private static func merge(_ a: Int, _ b: Int) -> Int { (a | b) & 3 | (mark(of: b) > 0 ? b : a) & 28 | (under(of: b) > 0 ? b : a) & 224 }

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

    // MARK: 貓頭排隊

    /// 橫的一排、直的一列。位置都從左上角算，往右往下變大
    enum Way: String, Codable { case row, column }
    static let across = 49.0, down = 40.0, reach = 16.0
    static func step(_ w: Way) -> (x: Double, y: Double) { w == .row ? (across, 0) : (0, down) }
    /// 可以靠上去的：一隻（way 是 nil），或排好的一隊
    struct Group { var x: Double, y: Double, count: Int, way: Way? }
    /// 靠上去之後：靠在第幾個、排在第幾位、整隊從哪裡開始
    struct Spot: Equatable { var group: Int, at: Int, way: Way, x: Double, y: Double }
    /// 拖著的那隻（或那隊，count 隻）現在在 g 的位置，離誰夠近就吸過去；太遠回 nil。
    /// 只拖一隻的時候，可以插進隊伍中間
    static func snap(_ g: Group, _ near: [Group]) -> Spot? {
        var best: (d: Double, s: Spot)?
        func see(_ i: Int, _ at: Int, _ w: Way, _ x: Double, _ y: Double, inside: Bool = false) {
            let s = step(w), d = hypot(g.x - x - s.x * Double(at), g.y - y - s.y * Double(at)); if inside || d <= reach, d < best?.d ?? .infinity { best = (d, Spot(group: i, at: at, way: w, x: x, y: y)) }
        }
        for (i, t) in near.enumerated() {
            for w in [Way.row, .column] where (t.way ?? w) == w && (g.way ?? w) == w {
                let s = step(w); see(i, t.count, w, t.x, t.y); see(i, 0, w, t.x - s.x * Double(g.count), t.y - s.y * Double(g.count))
                if g.count == 1, t.way != nil {   // 在隊伍裡面滑：離哪個位子最近就是哪個，其他的讓開
                    let along = w == .row ? g.x - t.x : g.y - t.y, off = w == .row ? g.y - t.y : g.x - t.x, one = s.x + s.y
                    if abs(off) <= reach, along >= -reach, along <= one * Double(t.count) { see(i, min(t.count, max(0, Int((along / one).rounded()))), w, t.x, t.y, inside: true) }
                }
            }
        }
        return best?.s
    }
}
