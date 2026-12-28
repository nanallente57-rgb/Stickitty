import AppKit

/// 每一行一樣高，虛線才對得上；圓圈那個字換成固定寬度的空位，圈由 Page 自己畫
private final class Grid: NSLayoutManager {
    override func setExtraLineFragmentRect(_ r: NSRect, usedRect u: NSRect, textContainer c: NSTextContainer) {
        var r = r, u = u; r.size.height = Page.row; u.size.height = Page.row; super.setExtraLineFragmentRect(r, usedRect: u, textContainer: c)
    }
}

/// 寫字的地方：內容是純文字，行首的 ☐ ☑ 畫成圓圈
@MainActor final class Page: NSTextView, @preconcurrency NSLayoutManagerDelegate, @preconcurrency NSTextStorageDelegate {
    nonisolated static let row: CGFloat = 26, base: CGFloat = 18, indent: CGFloat = 23, ring: CGFloat = 15, inset = NSSize(width: 13, height: 9)
    var cat = Cat.white, fur = false, ruled = false
    /// 字改了；打了勾（true＝做完一件）
    var changed: () -> Void = {}, ticked: (Bool) -> Void = { _ in }, leave: () -> Void = {}
    private var own = false, goingLeft = false
    private let store = NSTextStorage()
    private var dark: Bool { fur && cat == .black }
    private var ink: NSColor { dark ? NSColor(white: 1, alpha: 0.92) : NSColor(white: 0.16, alpha: 1) }
    private var soft: NSColor { dark ? NSColor(white: 1, alpha: 0.45) : NSColor(white: 0.16, alpha: 0.42) }

    init(_ text: String) {
        let g = Grid(), c = NSTextContainer(size: NSSize(width: 200, height: CGFloat.greatestFiniteMagnitude)); c.widthTracksTextView = true; c.lineFragmentPadding = 0
        store.addLayoutManager(g); g.addTextContainer(c); super.init(frame: NSRect(x: 0, y: 0, width: 200, height: 100), textContainer: c)
        g.delegate = self; store.delegate = self; delegate = self
        isVerticallyResizable = true; autoresizingMask = [.width]; maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude); textContainerInset = Self.inset
        isRichText = false; importsGraphics = false; allowsUndo = true; drawsBackground = false; usesFontPanel = false; usesFindBar = false; isAutomaticQuoteSubstitutionEnabled = false; isAutomaticDashSubstitutionEnabled = false
        isAutomaticSpellingCorrectionEnabled = false; isContinuousSpellCheckingEnabled = false; isAutomaticLinkDetectionEnabled = false; inlinePredictionType = .no; writingToolsBehavior = .none; focusRingType = .none
        store.replaceCharacters(in: NSRange(location: 0, length: 0), with: text); dress(); setSelectedRange(NSRange(location: (text as NSString).length, length: 0)); setAccessibilityLabel(T("content"))
    }
    required init?(coder: NSCoder) { nil }
    override init(frame: NSRect, textContainer c: NSTextContainer?) { super.init(frame: frame, textContainer: c) }
    private var s: NSString { string as NSString }

    /// 換貓、換紙之後重新上色
    func dress() {
        appearance = NSAppearance(named: dark ? .darkAqua : .aqua); insertionPointColor = NSColor(cgColor: cat.collar)!
        selectedTextAttributes = [.backgroundColor: NSColor(cgColor: cat.collar)!.withAlphaComponent(dark ? 0.45 : 0.26)]
        typingAttributes = [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: ink]
        store.beginEditing(); style(NSRange(location: 0, length: store.length)); store.endEditing(); needsDisplay = true
    }
    /// 標題大一點；待辦內縮；做完的變淡、畫掉
    private func style(_ r: NSRange) {
        let t = store.string as NSString, title = Rules.titleLength(t); var i = Rules.lineStart(t, r.location); let end = max(Rules.lineEnd(t, r.location + r.length), i)
        while i < t.length, i <= end {
            let e = Rules.lineEnd(t, i), line = NSRange(location: i, length: min(e + 1, t.length) - i), m = Rules.mark(t, i), big = i == 0 && title > 0, p = NSMutableParagraphStyle()
            if m != nil { p.headIndent = Self.indent }; p.lineBreakMode = .byWordWrapping
            store.addAttributes([.font: NSFont.systemFont(ofSize: big ? 16 : 14, weight: big ? .semibold : .regular), .foregroundColor: m == Rules.done ? soft : ink, .paragraphStyle: p], range: line); store.removeAttribute(.strikethroughStyle, range: line)
            if m == Rules.done, e > i + 1 { store.addAttributes([.strikethroughStyle: NSUnderlineStyle.single.rawValue, .strikethroughColor: soft], range: NSRange(location: i + 1, length: e - i - 1)) }
            i = e + 1
        }
    }
    func textStorage(_ t: NSTextStorage, willProcessEditing m: NSTextStorageEditActions, range r: NSRange, changeInLength d: Int) {
        guard m.contains(.editedCharacters) else { return }; style(r); if r.location > 0, Rules.lineStart(t.string as NSString, r.location) > 0 { style(NSRange(location: 0, length: 0)) }
    }

    // MARK: 排版

    func layoutManager(_ l: NSLayoutManager, shouldSetLineFragmentRect r: UnsafeMutablePointer<NSRect>, lineFragmentUsedRect u: UnsafeMutablePointer<NSRect>, baselineOffset b: UnsafeMutablePointer<CGFloat>, in c: NSTextContainer, forGlyphRange g: NSRange) -> Bool {
        r.pointee.size.height = Self.row; u.pointee.size.height = Self.row; b.pointee = Self.base; return true
    }
    func layoutManager(_ l: NSLayoutManager, shouldGenerateGlyphs g: UnsafePointer<CGGlyph>, properties p: UnsafePointer<NSLayoutManager.GlyphProperty>, characterIndexes i: UnsafePointer<Int>, font f: NSFont, forGlyphRange r: NSRange) -> Int {
        let t = store.string as NSString; guard (0..<r.length).contains(where: { Rules.mark(t, i[$0]) != nil }) else { return 0 }
        var q = Array(UnsafeBufferPointer(start: p, count: r.length)); for n in 0..<r.length where Rules.mark(t, i[n]) != nil { q[n] = .controlCharacter }
        l.setGlyphs(g, properties: &q, characterIndexes: i, font: f, forGlyphRange: r); return r.length
    }
    func layoutManager(_ l: NSLayoutManager, shouldUse a: NSLayoutManager.ControlCharacterAction, forControlCharacterAt i: Int) -> NSLayoutManager.ControlCharacterAction { Rules.mark(store.string as NSString, i) != nil ? .whitespace : a }
    func layoutManager(_ l: NSLayoutManager, boundingBoxForControlGlyphAt g: Int, for c: NSTextContainer, proposedLineFragment r: NSRect, glyphPosition p: NSPoint, characterIndex i: Int) -> NSRect { NSRect(x: p.x, y: p.y, width: Self.indent, height: Self.row) }

    // MARK: 畫圓圈和虛線

    /// 看得到的圓圈：行首的位置、圓的框
    private func rings(in r: NSRect) -> [(Int, NSRect)] {
        guard let l = layoutManager, let c = textContainer, s.length > 0 else { return [] }
        let g = l.glyphRange(forBoundingRect: r.offsetBy(dx: -textContainerOrigin.x, dy: -textContainerOrigin.y), in: c), q = l.characterRange(forGlyphRange: g, actualGlyphRange: nil), t = s
        var i = Rules.lineStart(t, min(q.location, t.length)), out: [(Int, NSRect)] = []
        while i < min(q.location + q.length + 1, t.length) {
            if Rules.mark(t, i) != nil { let f = l.lineFragmentRect(forGlyphAt: l.glyphIndexForCharacter(at: i), effectiveRange: nil); out.append((i, NSRect(x: textContainerOrigin.x, y: textContainerOrigin.y + f.minY + (Self.row - Self.ring) / 2, width: Self.ring, height: Self.ring))) }
            i = Rules.lineEnd(t, i) + 1
        }
        return out
    }
    override func drawBackground(in r: NSRect) {
        super.drawBackground(in: r); guard let c = NSGraphicsContext.current?.cgContext else { return }
        if ruled {
            c.setStrokeColor(dark ? CGColor(gray: 1, alpha: 0.2) : CGColor(gray: 0.1, alpha: fur ? 0.2 : 0.17)); c.setLineWidth(1); c.setLineDash(phase: 0, lengths: [3.5, 3.5])
            let first = textContainerOrigin.y + Self.row - 1.5; var y = first + max(0, ((r.minY - first) / Self.row).rounded(.down)) * Self.row
            while y < r.maxY + 1 { c.move(to: CGPoint(x: Self.inset.width - 1, y: y)); c.addLine(to: CGPoint(x: bounds.width - Self.inset.width + 1, y: y)); y += Self.row }
            c.strokePath(); c.setLineDash(phase: 0, lengths: [])
        }
        c.setLineCap(.round); c.setLineJoin(.round)
        for (i, b) in rings(in: r) {
            if s.character(at: i) == Rules.done {
                c.setFillColor(cat.collar.copy(alpha: dark ? 0.8 : 0.6)!); c.fillEllipse(in: b); c.setStrokeColor(.white); c.setLineWidth(1.7)
                c.addLines(between: [CGPoint(x: b.minX + 4.3, y: b.midY + 0.2), CGPoint(x: b.minX + 6.7, y: b.midY + 2.7), CGPoint(x: b.maxX - 4.1, y: b.midY - 2.6)]); c.strokePath()
            } else { c.setStrokeColor(dark ? CGColor(gray: 1, alpha: 0.5) : CGColor(gray: 0.16, alpha: 0.36)); c.setLineWidth(1.4); c.strokeEllipse(in: b.insetBy(dx: 0.7, dy: 0.7)) }
        }
        if s.length == 0, !hasMarkedText() { (T("write") as NSString).draw(at: NSPoint(x: textContainerOrigin.x + 1, y: textContainerOrigin.y + 3.5), withAttributes: [.font: NSFont.systemFont(ofSize: 14), .foregroundColor: soft.withAlphaComponent(0.3)]) }
    }

    // MARK: 打字

    private func put(_ c: Rules.Change) {
        own = true; defer { own = false }
        guard shouldChangeText(in: c.range, replacementString: c.with) else { return }
        store.replaceCharacters(in: c.range, with: c.with); didChangeText(); setSelectedRange(c.caret); needsDisplay = true
    }
    override func insertNewline(_ x: Any?) { put(Rules.enter(s, selectedRange())); scrollRangeToVisible(selectedRange()) }
    override func insertLineBreak(_ x: Any?) { put(Rules.enter(s, selectedRange(), plain: true)); scrollRangeToVisible(selectedRange()) }
    override func insertNewlineIgnoringFieldEditor(_ x: Any?) { insertLineBreak(x) }
    override func moveLeft(_ x: Any?) { goingLeft = true; super.moveLeft(x); goingLeft = false }
    override func moveBackward(_ x: Any?) { goingLeft = true; super.moveBackward(x); goingLeft = false }
    override func cancelOperation(_ x: Any?) { leave() }
    override func complete(_ x: Any?) { leave() }
    override func didChangeText() { super.didChangeText(); needsDisplay = true; changed() }

    @objc func toggleList(_ x: Any?) { window?.makeFirstResponder(self); put(Rules.list(s, selectedRange())); breakUndoCoalescing() }
    @objc func toggleTick(_ x: Any?) { tick(selectedRange().location) }
    private func tick(_ i: Int) {
        guard let c = Rules.tick(s, i) else { return }; let old = selectedRange(); breakUndoCoalescing(); put(c); setSelectedRange(old); breakUndoCoalescing(); ticked(c.with == "☑")
    }
    private func ring(at e: NSEvent) -> Int? { let p = convert(e.locationInWindow, from: nil); return rings(in: visibleRect).first { $0.1.insetBy(dx: -5, dy: -5.5).contains(p) }?.0 }
    override func mouseDown(with e: NSEvent) { if let i = ring(at: e) { tick(i) } else { super.mouseDown(with: e) } }
    override func mouseMoved(with e: NSEvent) { if ring(at: e) != nil { NSCursor.pointingHand.set() } else { super.mouseMoved(with: e) } }
    override func cursorUpdate(with e: NSEvent) { if ring(at: e) != nil { NSCursor.pointingHand.set() } else { super.cursorUpdate(with: e) } }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }

    override func copy(_ x: Any?) {
        let r = selectedRange(); guard r.length > 0 else { return }
        NSPasteboard.general.clearContents(); NSPasteboard.general.setString(Rules.forCopy(s.substring(with: r)), forType: .string)
    }
    override func cut(_ x: Any?) { guard selectedRange().length > 0 else { return }; copy(x); put(Rules.edit(s, selectedRange(), "") ?? .init(range: selectedRange(), with: "", caret: NSRange(location: selectedRange().location, length: 0))) }
    override func paste(_ x: Any?) { pasteAsPlainText(x) }
}

extension Page: NSTextViewDelegate {
    func textView(_ v: NSTextView, shouldChangeTextIn r: NSRange, replacementString w: String?) -> Bool {
        guard let w, !own, !hasMarkedText(), undoManager?.isUndoing != true, undoManager?.isRedoing != true, let c = Rules.edit(s, r, w) else { return true }
        put(c); return false
    }
    func textView(_ v: NSTextView, willChangeSelectionFromCharacterRange a: NSRange, toCharacterRange b: NSRange) -> NSRange {
        guard b.length == 0, !hasMarkedText(), b.location <= s.length else { return b }
        return NSRange(location: Rules.caret(s, b.location, left: goingLeft && a.length == 0 && a.location == b.location + 1), length: 0)
    }
}
