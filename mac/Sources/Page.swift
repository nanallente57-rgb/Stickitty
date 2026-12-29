import AppKit

/// 每一行一樣高，虛線才對得上；圓圈那個字換成固定寬度的空位，圈由 Page 自己畫
private final class Grid: NSLayoutManager {
    var row: CGFloat = 26
    override func setExtraLineFragmentRect(_ r: NSRect, usedRect u: NSRect, textContainer c: NSTextContainer) {
        var r = r, u = u; r.size.height = row; u.size.height = row; super.setExtraLineFragmentRect(r, usedRect: u, textContainer: c)
    }
}

/// 寫字的地方：內容是純文字，行首的 ☐ ☑ 畫成圓圈
@MainActor final class Page: NSTextView, @preconcurrency NSLayoutManagerDelegate, @preconcurrency NSTextStorageDelegate {
    nonisolated static let inset = NSSize(width: 13, height: 9)
    var cat = Cat.white, fur = false, ruled = false, face = Face.plain, size: CGFloat = Rules.normal
    /// 一行多高、字的底在哪、待辦內縮多少、圓圈多大，都跟著字的大小
    var row: CGFloat { Rules.row(size) }; private var base: CGFloat { Rules.base(size) }; private var indent: CGFloat { size + 9 }; var ring: CGFloat { size + 1 }
    /// 接下來打的字是什麼樣子
    private var pen = 0
    /// 圖片：內容、畫面上的圖、每一行尾巴下面要留多高（key 是行尾的位置）、最深到哪裡
    var pics: [Rules.Pic] = [], photos: [Photo] = [], gaps: [Int: CGFloat] = [:], laid: [Int: CGFloat] = [:], deep: CGFloat = 0, owner = ""
    /// 拖著圖時會落在第幾行下面、拖進來的是不是圖、改大小之前多大、佔滿之前多寬
    var aim: Int?, bringing = false, before: CGSize?, small: [String: Double] = [:], grew: () -> Void = {}
    /// 至少要多高（露在便簽上的範圍）
    var room = NSSize.zero { didSet { fit() } }
    /// 在空白的地方點一下多出來的幾行；沒寫字就離開的話，會收掉
    private var loose = 0
    /// 字改了；打了勾（true＝做完一件）
    var changed: () -> Void = {}, ticked: (Bool) -> Void = { _ in }, leave: () -> Void = {}
    private var own = false, goingLeft = false
    private let store = NSTextStorage()
    private var last = ""   // 改之前的字，拿來算圖該跟到哪一行
    private var dark: Bool { fur && cat == .black }
    private var ink: NSColor { dark ? NSColor(white: 1, alpha: 0.92) : NSColor(white: 0.16, alpha: 1) }
    private var soft: NSColor { dark ? NSColor(white: 1, alpha: 0.45) : NSColor(white: 0.16, alpha: 0.42) }

    init(_ text: String, _ looks: [Int] = []) {
        let g = Grid(), c = NSTextContainer(size: NSSize(width: 200, height: CGFloat.greatestFiniteMagnitude)); c.widthTracksTextView = true; c.lineFragmentPadding = 0
        store.addLayoutManager(g); g.addTextContainer(c); super.init(frame: NSRect(x: 0, y: 0, width: 200, height: 100), textContainer: c)
        g.delegate = self; store.delegate = self; delegate = self
        isVerticallyResizable = true; autoresizingMask = [.width]; maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude); textContainerInset = Self.inset
        isRichText = true; importsGraphics = false; allowsUndo = true; drawsBackground = false; usesFontPanel = false; usesFindBar = false; isAutomaticQuoteSubstitutionEnabled = false; isAutomaticDashSubstitutionEnabled = false
        isAutomaticSpellingCorrectionEnabled = false; isContinuousSpellCheckingEnabled = false; isAutomaticLinkDetectionEnabled = false; inlinePredictionType = .no; writingToolsBehavior = .none; focusRingType = .none
        store.replaceCharacters(in: NSRange(location: 0, length: 0), with: text); for x in Rules.runs(looks) where x.at + x.len <= store.length { store.addAttribute(.look, value: Rules.hear(x.look), range: NSRange(location: x.at, length: x.len)) }; dress(); setSelectedRange(NSRange(location: (text as NSString).length, length: 0)); setAccessibilityLabel(T("content"))
    }
    required init?(coder: NSCoder) { nil }
    override init(frame: NSRect, textContainer c: NSTextContainer?) { super.init(frame: frame, textContainer: c) }
    private var s: NSString { string as NSString }

    /// 換貓、換紙之後重新上色
    func dress() {
        appearance = NSAppearance(named: dark ? .darkAqua : .aqua); insertionPointColor = NSColor(cgColor: cat.collar)!
        selectedTextAttributes = [.backgroundColor: NSColor(cgColor: cat.collar)!.withAlphaComponent(dark ? 0.45 : 0.26)]
        (layoutManager as! Grid).row = row; dip()
        store.beginEditing(); style(NSRange(location: 0, length: store.length)); store.endEditing(); needsDisplay = true; arrange()
    }
    /// 高度：至少蓋滿便簽，圖比字低的時候再長一點
    func fit() { minSize = NSSize(width: room.width, height: max(room.height, deep)); sizeToFit() }
    override func setFrameSize(_ s: NSSize) { let w = frame.width; super.setFrameSize(s); if w != s.width, !pics.isEmpty { arrange() } }
    private func dip() { typingAttributes = face.style(size, title: false, pen).merging([.foregroundColor: ink, .look: pen]) { $1 } }
    /// 標題大一點；待辦內縮；做完的變淡、畫掉；粗、斜各自照每個字的樣子
    private func style(_ r: NSRange) {
        let t = store.string as NSString, title = Rules.titleLength(t); var i = Rules.lineStart(t, r.location); let end = max(Rules.lineEnd(t, r.location + r.length), i)
        while i < t.length, i <= end {
            let e = Rules.lineEnd(t, i), line = NSRange(location: i, length: min(e + 1, t.length) - i), m = Rules.mark(t, i), big = i == 0 && title > 0, p = NSMutableParagraphStyle()
            if m != nil { p.headIndent = indent }; p.lineBreakMode = .byWordWrapping
            store.addAttributes([.foregroundColor: m == Rules.done ? soft : ink, .paragraphStyle: p], range: line); store.removeAttribute(.strikethroughStyle, range: line)
            if m != nil { store.removeAttribute(.look, range: NSRange(location: i, length: 1)) }; if e < t.length { store.removeAttribute(.look, range: NSRange(location: e, length: 1)) }   // 圓圈和換行沒有樣子
            each(line, { $0 }) { store.addAttributes(face.style(big ? Rules.title(size) : size, title: big, $1), range: $0); if $1 & Rules.struck != 0 { store.addAttributes([.strikethroughStyle: NSUnderlineStyle.single.rawValue, .strikethroughColor: m == Rules.done ? soft : ink], range: $0) } }
            if m == Rules.done, e > i + 1 { store.addAttributes([.strikethroughStyle: NSUnderlineStyle.single.rawValue, .strikethroughColor: soft], range: NSRange(location: i + 1, length: e - i - 1)) }
            i = e + 1
        }
    }
    /// 一段一段看：pick 挑出要看的部分，一樣的連成一段
    private func each(_ r: NSRange, _ pick: (Int) -> Int, _ f: (NSRange, Int) -> Void) {
        var l: [(NSRange, Int)] = []; store.enumerateAttribute(.look, in: r) { v, q, _ in let k = pick(v as? Int ?? 0); if let z = l.last, z.1 == k { l[l.count - 1].0.length += q.length } else { l.append((q, k)) } }; for x in l { f(x.0, x.1) }
    }
    /// 每個字的樣子，存檔用
    var looks: [Int] { var l = [Int](repeating: 0, count: store.length); each(NSRange(location: 0, length: store.length), { $0 }) { q, k in if k != 0 { for i in q.location..<NSMaxRange(q) { l[i] = k } } }; return l }
    func textStorage(_ t: NSTextStorage, willProcessEditing m: NSTextStorageEditActions, range r: NSRange, changeInLength d: Int) {
        guard m.contains(.editedCharacters) else { return }; follow(r, d); style(r); if r.location > 0, Rules.lineStart(t.string as NSString, r.location) > 0 { style(NSRange(location: 0, length: 0)) }
    }

    // MARK: 排版

    func layoutManager(_ l: NSLayoutManager, shouldSetLineFragmentRect r: UnsafeMutablePointer<NSRect>, lineFragmentUsedRect u: UnsafeMutablePointer<NSRect>, baselineOffset b: UnsafeMutablePointer<CGFloat>, in c: NSTextContainer, forGlyphRange g: NSRange) -> Bool {
        var h = row; if !gaps.isEmpty { let q = l.characterRange(forGlyphRange: g, actualGlyphRange: nil), e = NSMaxRange(q), t = store.string as NSString; h += (e > 0 && e <= t.length && t.character(at: e - 1) == 10 ? gaps[e - 1] : e == t.length ? gaps[e] : nil) ?? 0 }   // 下面釘著圖的行，把圖的位子也算進來
        r.pointee.size.height = h; u.pointee.size.height = row; b.pointee = base; return true
    }
    func layoutManager(_ l: NSLayoutManager, shouldGenerateGlyphs g: UnsafePointer<CGGlyph>, properties p: UnsafePointer<NSLayoutManager.GlyphProperty>, characterIndexes i: UnsafePointer<Int>, font f: NSFont, forGlyphRange r: NSRange) -> Int {
        let t = store.string as NSString; guard (0..<r.length).contains(where: { Rules.mark(t, i[$0]) != nil }) else { return 0 }
        var q = Array(UnsafeBufferPointer(start: p, count: r.length)); for n in 0..<r.length where Rules.mark(t, i[n]) != nil { q[n] = .controlCharacter }
        l.setGlyphs(g, properties: &q, characterIndexes: i, font: f, forGlyphRange: r); return r.length
    }
    func layoutManager(_ l: NSLayoutManager, shouldUse a: NSLayoutManager.ControlCharacterAction, forControlCharacterAt i: Int) -> NSLayoutManager.ControlCharacterAction { Rules.mark(store.string as NSString, i) != nil ? .whitespace : a }
    func layoutManager(_ l: NSLayoutManager, boundingBoxForControlGlyphAt g: Int, for c: NSTextContainer, proposedLineFragment r: NSRect, glyphPosition p: NSPoint, characterIndex i: Int) -> NSRect { NSRect(x: p.x, y: p.y, width: indent, height: row) }

    // MARK: 畫圓圈和虛線

    /// 看得到的圓圈：行首的位置、圓的框
    private func rings(in r: NSRect) -> [(Int, NSRect)] {
        guard let l = layoutManager, let c = textContainer, s.length > 0 else { return [] }
        let g = l.glyphRange(forBoundingRect: r.offsetBy(dx: -textContainerOrigin.x, dy: -textContainerOrigin.y), in: c), q = l.characterRange(forGlyphRange: g, actualGlyphRange: nil), t = s
        var i = Rules.lineStart(t, min(q.location, t.length)), out: [(Int, NSRect)] = []
        while i < min(q.location + q.length + 1, t.length) {
            if Rules.mark(t, i) != nil { let f = l.lineFragmentRect(forGlyphAt: l.glyphIndexForCharacter(at: i), effectiveRange: nil); out.append((i, NSRect(x: textContainerOrigin.x, y: textContainerOrigin.y + f.minY + (row - ring) / 2, width: ring, height: ring))) }
            i = Rules.lineEnd(t, i) + 1
        }
        return out
    }
    override func drawBackground(in r: NSRect) {
        super.drawBackground(in: r); guard let c = NSGraphicsContext.current?.cgContext else { return }; strokes(in: r, c)
        if ruled {
            c.setStrokeColor(dark ? CGColor(gray: 1, alpha: 0.2) : CGColor(gray: 0.1, alpha: fur ? 0.2 : 0.17)); c.setLineWidth(1); c.setLineDash(phase: 0, lengths: [3.5, 3.5])
            let first = textContainerOrigin.y + row - 1.5; var y = first + max(0, ((r.minY - first) / row).rounded(.down)) * row
            while y < r.maxY + 1 { c.move(to: CGPoint(x: Self.inset.width - 1, y: y)); c.addLine(to: CGPoint(x: bounds.width - Self.inset.width + 1, y: y)); y += row }
            c.strokePath(); c.setLineDash(phase: 0, lengths: [])
        }
        c.setLineCap(.round); c.setLineJoin(.round); let k = ring / 15
        for (i, b) in rings(in: r) {
            if s.character(at: i) == Rules.done {
                c.setFillColor(cat.collar.copy(alpha: dark ? 0.8 : 0.6)!); c.fillEllipse(in: b); c.setStrokeColor(.white); c.setLineWidth(1.7 * k)
                c.addLines(between: [CGPoint(x: b.minX + 4.3 * k, y: b.midY + 0.2 * k), CGPoint(x: b.minX + 6.7 * k, y: b.midY + 2.7 * k), CGPoint(x: b.maxX - 4.1 * k, y: b.midY - 2.6 * k)]); c.strokePath()
            } else { c.setStrokeColor(dark ? CGColor(gray: 1, alpha: 0.5) : CGColor(gray: 0.16, alpha: 0.36)); c.setLineWidth(1.4 * k); c.strokeEllipse(in: b.insetBy(dx: 0.7, dy: 0.7)) }
        }
        if s.length == 0, !hasMarkedText() { (T("write") as NSString).draw(at: NSPoint(x: textContainerOrigin.x + 1, y: textContainerOrigin.y + base - face.font(size).ascender), withAttributes: [.font: face.font(size), .foregroundColor: soft.withAlphaComponent(0.3)]) }
    }

    override func draw(_ r: NSRect) { super.draw(r); if aim != nil, let c = NSGraphicsContext.current?.cgContext { drawAim(c) } }
    /// 字多一行、少一行，圖跟著它的那一行走
    private func follow(_ r: NSRange, _ d: Int) {
        defer { last = store.string }; guard !pics.isEmpty else { return }
        if undoManager?.isUndoing != true, undoManager?.isRedoing != true {   // 復原時圖有自己的紀錄
            let new = pics.map { p in var p = p; p.line = p.line.map { Rules.follow($0, last as NSString, NSRange(location: r.location, length: r.length - d), (store.string as NSString).substring(with: r)) }; return p }
            if new != pics { let old = pics; undoManager?.registerUndo(withTarget: self) { $0.back(old) }; pics = new }
        }
        measure()
    }
    private func back(_ l: [Rules.Pic]) { let old = pics; undoManager?.registerUndo(withTarget: self) { $0.back(old) }; pics = l; measure() }

    /// 螢光筆和底線畫在字的後面，像筆塗上去的
    private func strokes(in r: NSRect, _ c: CGContext) {
        guard let l = layoutManager, let box = textContainer, store.length > 0 else { return }; let o = textContainerOrigin, q = l.characterRange(forGlyphRange: l.glyphRange(forBoundingRect: r.offsetBy(dx: -o.x, dy: -o.y), in: box), actualGlyphRange: nil)
        func rects(_ x: NSRange, _ f: @escaping (NSRect) -> Void) { l.enumerateEnclosingRects(forGlyphRange: l.glyphRange(forCharacterRange: x, actualCharacterRange: nil), withinSelectedGlyphRange: NSRange(location: NSNotFound, length: 0), in: box) { b, _ in
            var b = b; let u = l.lineFragmentUsedRect(forGlyphAt: l.glyphIndex(for: NSPoint(x: b.midX, y: b.midY), in: box), effectiveRange: nil); if b.maxX > u.maxX { b.size.width = max(0, u.maxX - b.minX) }; f(b.offsetBy(dx: o.x, dy: o.y)) } }   // 換行的地方只塗到字尾
        let base = base, size = size
        each(q, Rules.mark(of:)) { x, n in if n > 0 { c.setFillColor(Pen.marks[n - 1].withAlphaComponent(dark ? 0.5 : 0.72).cgColor); rects(x) { b in c.addPath(CGPath(roundedRect: CGRect(x: b.minX - 1.5, y: b.minY + base - size * 0.96, width: b.width + 3, height: size * 1.22), cornerWidth: 3.5, cornerHeight: 3.5, transform: nil)); c.fillPath() } } }
        each(q, Rules.under(of:)) { x, n in if n > 0 { c.setStrokeColor(Pen.unders[n - 1].cgColor); c.setLineWidth(size / 7); c.setLineCap(.round); rects(x) { b in let y = b.minY + base + size * 0.27; c.move(to: CGPoint(x: b.minX + 1, y: y)); c.addLine(to: CGPoint(x: max(b.minX + 1, b.maxX - 1), y: y)); c.strokePath() } } }
    }

    // MARK: 粗、斜、刪除線、螢光筆、底線

    enum Look { case bold, slant, strike, mark(Int), under(Int) }
    /// 選到的字共同的樣子；沒選字就是接下來要打的樣子
    var worn: Int {
        let r = selectedRange(); guard r.length > 0 else { return pen }; var all: Int?
        let t = s; each(r, { $0 }) { q, k in
            guard (q.location..<NSMaxRange(q)).contains(where: { t.character(at: $0) != 10 && Rules.mark(t, $0) == nil }) else { return }
            guard let a = all else { all = k; return }; all = a & k & Rules.plain | (Rules.mark(of: a) == Rules.mark(of: k) ? a & 28 : 0) | (Rules.under(of: a) == Rules.under(of: k) ? a & 224 : 0)
        }
        return all ?? 0
    }
    /// 已經是這樣就拿掉。沒選字的話，從下一個字開始
    func wear(_ w: Look) {
        guard !hasMarkedText() else { return }; let now = worn, f: (Int) -> Int
        switch w {
        case .bold: f = { now & Rules.bold == 0 ? $0 | Rules.bold : $0 & ~Rules.bold }
        case .slant: f = { now & Rules.slant == 0 ? $0 | Rules.slant : $0 & ~Rules.slant }
        case .strike: f = { now & Rules.struck == 0 ? $0 | Rules.struck : $0 & ~Rules.struck }
        case .mark(let n): f = { Rules.marked($0, Rules.mark(of: now) == n ? 0 : n) }; Prefs.d.set(n, forKey: "mark")
        case .under(let n): f = { Rules.undered($0, Rules.under(of: now) == n ? 0 : n) }; Prefs.d.set(n, forKey: "under")
        }
        let r = selectedRange(); guard r.length > 0 else { pen = f(pen); dip(); return }
        breakUndoCoalescing(); guard shouldChangeText(in: r, replacementString: nil) else { return }; own = true; defer { own = false }
        store.beginEditing(); each(r, { $0 }) { store.addAttribute(.look, value: f($1), range: $0) }; style(r); store.endEditing(); didChangeText(); breakUndoCoalescing(); pen = f(pen); dip()
    }
    @objc func toggleBold(_ x: Any?) { wear(.bold) }
    @objc func toggleSlant(_ x: Any?) { wear(.slant) }
    @objc func toggleStrike(_ x: Any?) { wear(.strike) }
    /// 快速鍵用上次的顏色；已經有別的顏色就拿掉
    @objc func toggleMark(_ x: Any?) { let n = Rules.mark(of: worn); wear(.mark(n > 0 ? n : min(4, max(1, Prefs.d.integer(forKey: "mark"))))) }
    @objc func toggleUnder(_ x: Any?) { let n = Rules.under(of: worn); wear(.under(n > 0 ? n : min(4, max(1, Prefs.d.integer(forKey: "under"))))) }
    func textViewDidChangeSelection(_ n: Notification) {
        let r = selectedRange(), t = s; if !hasMarkedText() { let i = r.length > 0 ? r.location : r.location > 0 && t.character(at: r.location - 1) != 10 && Rules.mark(t, r.location - 1) == nil ? r.location - 1 : r.location; pen = i < t.length ? store.attribute(.look, at: i, effectiveRange: nil) as? Int ?? 0 : 0; dip() }
        if r.length == 0 { Pens.hide() } else { Pens.refresh() }; if loose > 0, !own, r.location < t.length - loose { DispatchQueue.main.async { [weak self] in self?.tidy() } }
    }

    // MARK: 打字

    private func put(_ c: Rules.Change) {
        own = true; defer { own = false }
        guard shouldChangeText(in: c.range, replacementString: c.with) else { return }
        let old = s.substring(with: c.range), was = Array(looks[c.range.location..<NSMaxRange(c.range)]), new = NSMutableAttributedString(string: c.with); for (i, k) in Rules.carry(old, was, c.with, pen).enumerated() where k != 0 { new.addAttribute(.look, value: k, range: NSRange(location: i, length: 1)) }
        store.replaceCharacters(in: c.range, with: new); didChangeText(); setSelectedRange(c.caret); needsDisplay = true
    }
    override func insertNewline(_ x: Any?) { put(Rules.enter(s, selectedRange())); scrollRangeToVisible(selectedRange()) }
    override func insertLineBreak(_ x: Any?) { put(Rules.enter(s, selectedRange(), plain: true)); scrollRangeToVisible(selectedRange()) }
    override func insertNewlineIgnoringFieldEditor(_ x: Any?) { insertLineBreak(x) }
    override func moveLeft(_ x: Any?) { goingLeft = true; super.moveLeft(x); goingLeft = false }
    override func moveBackward(_ x: Any?) { goingLeft = true; super.moveBackward(x); goingLeft = false }
    override func cancelOperation(_ x: Any?) { leave() }
    override func complete(_ x: Any?) { leave() }
    override func didChangeText() { super.didChangeText(); loose = 0; needsDisplay = true; if !pics.isEmpty { arrange(); fit() }; if selectedRange().length == 0 { Pens.hide() }; changed() }

    @objc func toggleList(_ x: Any?) { window?.makeFirstResponder(self); put(Rules.list(s, selectedRange())); breakUndoCoalescing() }
    @objc func toggleTick(_ x: Any?) { tick(selectedRange().location) }
    private func tick(_ i: Int) {
        guard let c = Rules.tick(s, i) else { return }; let old = selectedRange(); breakUndoCoalescing(); put(c); setSelectedRange(old); breakUndoCoalescing(); ticked(c.with == "☑")
    }
    private func ring(at e: NSEvent) -> Int? { let p = convert(e.locationInWindow, from: nil); return rings(in: visibleRect).first { $0.1.insetBy(dx: -5, dy: -5.5).contains(p) }?.0 }
    override func mouseDown(with e: NSEvent) {
        Pens.hide(); if let i = ring(at: e) { return tick(i) }; let y = convert(e.locationInWindow, from: nil).y - textContainerOrigin.y; tidy()
        super.mouseDown(with: e); if selectedRange().length > 0 { if !hasMarkedText() { Pens.show(self) } } else if e.clickCount == 1 { reach(y) }   // 用滑鼠選好字，筆就在旁邊
    }
    /// 點在最後一行下面：補幾行空的，游標就在點的那一行。空白、又沒有虛線的便簽從第一行寫起
    private func reach(_ y: CGFloat) {
        let n = Int(((y - end) / row).rounded(.up)); guard n > 0, !hasMarkedText(), s.length > 0 || ruled else { return }
        breakUndoCoalescing(); put(.init(range: NSRange(location: s.length, length: 0), with: String(repeating: "\n", count: n), caret: NSRange(location: s.length + n, length: 0))); breakUndoCoalescing(); loose = n
    }
    /// 補出來的空行沒用到，就當作沒點過
    func tidy() {
        guard loose > 0, !hasMarkedText() else { return }; let r = selectedRange(), n = s.length - loose; loose = 0; undoManager?.undo(); setSelectedRange(NSRange(location: min(r.location, n), length: max(0, min(NSMaxRange(r), n) - min(r.location, n))))
    }
    override func mouseMoved(with e: NSEvent) { if ring(at: e) != nil { NSCursor.pointingHand.set() } else { super.mouseMoved(with: e) } }
    override func cursorUpdate(with e: NSEvent) { if ring(at: e) != nil { NSCursor.pointingHand.set() } else { super.cursorUpdate(with: e) } }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func scrollWheel(with e: NSEvent) { Pens.hide(); super.scrollWheel(with: e) }
    override func resignFirstResponder() -> Bool { Pens.hide(); tidy(); return super.resignFirstResponder() }
    /// 系統的右鍵選單裡，換字體那幾項用不到
    override func menu(for e: NSEvent) -> NSMenu? {
        let m = super.menu(for: e), no = [#selector(NSFontManager.orderFrontFontPanel(_:)), #selector(NSTextView.changeLayoutOrientation(_:))]
        for i in m?.items ?? [] where i.submenu?.items.contains(where: { $0.action.map(no.contains) ?? false }) == true { m!.removeItem(i) }; return m
    }
    /// 別的 App 拖進來、貼進來的都只收文字
    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] { [.string] }

    override func copy(_ x: Any?) {
        let r = selectedRange(); guard r.length > 0 else { return }
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(Rules.forCopy(s.substring(with: r)), forType: .string)
    }
    override func cut(_ x: Any?) { guard selectedRange().length > 0 else { return }; copy(x); put(Rules.edit(s, selectedRange(), "") ?? .init(range: selectedRange(), with: "", caret: NSRange(location: selectedRange().location, length: 0))) }
    override func paste(_ x: Any?) { let l = Pics.read(.general); if !l.isEmpty { loose = 0; add(l) } else if let t = NSPasteboard.general.string(forType: .string) { breakUndoCoalescing(); insertText(t, replacementRange: selectedRange()); breakUndoCoalescing(); scrollRangeToVisible(selectedRange()) } }
    override func validateUserInterfaceItem(_ i: NSValidatedUserInterfaceItem) -> Bool { i.action == #selector(paste(_:)) && NSPasteboard.general.canReadObject(forClasses: [NSImage.self], options: nil) || super.validateUserInterfaceItem(i) }
}

extension Page: NSTextViewDelegate {
    func textView(_ v: NSTextView, shouldChangeTextIn r: NSRange, replacementString w: String?) -> Bool {
        guard let w, !hasMarkedText(), undoManager?.isUndoing != true, undoManager?.isRedoing != true else { return true }; if !pics.isEmpty, w.contains("\n") || s.substring(with: r).contains("\n") { breakUndoCoalescing() }
        guard !own, let c = Rules.edit(s, r, w) else { return true }
        put(c); return false
    }
    func textView(_ v: NSTextView, willChangeSelectionFromCharacterRange a: NSRange, toCharacterRange b: NSRange) -> NSRange {
        guard b.length == 0, !hasMarkedText(), b.location <= s.length else { return b }
        return NSRange(location: Rules.caret(s, b.location, left: goingLeft && a.length == 0 && a.location == b.location + 1), length: 0)
    }
}
