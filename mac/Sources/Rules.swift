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
}
