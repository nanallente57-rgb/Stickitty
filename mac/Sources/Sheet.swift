import AppKit

/// 貼在螢幕上的一張便簽
@MainActor final class Sheet: NSPanel {
    private(set) static var all: [Sheet] = []
    private(set) static var hidden = false
    static let least = CGSize(width: 172, height: 96)
    /// 測試時可以換掉
    static var mouse: () -> NSPoint = { NSEvent.mouseLocation }
    let note: Note
    private(set) var view: SheetView!
    weak var line: Line?   // 排在哪一隊
    private var perch: (head: CGRect, open: CGRect)?   // 從貓頭打開時記住貓頭在哪；沒搬動就收回原位

    static func of(_ n: Note) -> Sheet? { all.first { $0.note === n } }
    @discardableResult static func show(_ n: Note, front: Bool = true) -> Sheet {
        if let s = of(n) { if front { s.orderFrontRegardless() }; return s }
        let s = Sheet(n); all.append(s); if front { s.orderFrontRegardless(); s.view.hello() }; return s
    }
    /// 新的一張，貼在滑鼠附近，馬上可以打字
    /// 新的一張：平常放在滑鼠旁邊；從哪一張按的，就依序找那一張的右邊、下邊、左邊，要放得下、沒有別張
    @discardableResult static func fresh(by from: Sheet? = nil) -> Sheet {
        let n = Note(); n.cat = Prefs.nextCat(); n.look = Note.Look(rawValue: Prefs.d.string(forKey: "look") ?? "") ?? .card; n.lines = Prefs.d.bool(forKey: "lines"); n.font = Prefs.d.string(forKey: "font") ?? ""; n.size = Prefs.d.double(forKey: "size")
        let m = mouse(), by = from?.note.folded == false ? from : nil, v = (by?.screen ?? NSScreen.screens.first { NSMouseInRect(m, $0.frame, false) } ?? NSScreen.screens[0]).visibleFrame
        var o = NSPoint(x: m.x - 60, y: m.y + 20 - n.h), edge: CGFloat = 12
        if let f = by?.frame {
            let l = [CGRect(x: f.maxX + 12, y: f.maxY - n.h, width: n.w, height: n.h), CGRect(x: f.minX, y: f.minY - 12 - n.h, width: n.w, height: n.h), CGRect(x: f.minX - 12 - n.w, y: f.maxY - n.h, width: n.w, height: n.h)].filter { v.contains($0) }
            if let q = l.first(where: { r in !all.contains { $0.isVisible && $0.frame.intersects(r) } }) ?? l.first { o = q.origin; edge = 0 }
        }
        func settle() { o.x = min(max(o.x, v.minX + edge), v.maxX - n.w - edge); o.y = min(max(o.y, v.minY + edge), v.maxY - n.h - edge) }
        settle(); for _ in 0..<12 where all.contains(where: { $0.isVisible && hypot($0.frame.minX - o.x, $0.frame.maxY - o.y - n.h) < 20 }) { o.x += 26; o.y -= 26; if o.y < v.minY + 12 || o.x > v.maxX - n.w - 12 { o.x = v.minX + 40; o.y = v.maxY - n.h - 40 } }
        settle(); n.x = o.x; n.y = zero - o.y - n.h; Store.add(n); let s = show(n); s.write(); return s
    }
    static func hideAll(_ h: Bool) { hidden = h; for s in all { if h { s.orderOut(nil) } else { s.orderFrontRegardless(); s.view.hello() }; if h { s.view.page.photos.forEach { $0.sleep() } } }; if h { Bubble.hide() } }
    /// 螢幕換了，跑到外面的拉回來
    static func gather() { for l in Line.all { l.inside(); l.settle(glide: false); l.save() }; for s in all where s.line == nil || !s.note.folded { let f = inside(s.frame); if f != s.frame { s.setFrame(f, display: true); s.keep() } } }

    /// 主螢幕的上緣；存檔用左上角起算
    private static var zero: CGFloat { NSScreen.screens.first?.frame.maxY ?? 0 }
    /// 從左上角算、往下變大的座標：這一點所在的螢幕能用的範圍；沒有螢幕就用最近的
    static func room(_ p: CGPoint) -> CGRect {
        let l = NSScreen.screens.map { s in let v = s.visibleFrame; return CGRect(x: v.minX, y: zero - v.maxY, width: v.width, height: v.height) }; func far(_ r: CGRect) -> CGFloat { hypot(max(r.minX - p.x, 0, p.x - r.maxX), max(r.minY - p.y, 0, p.y - r.maxY)) }
        return l.min { far($0) < far($1) } ?? CGRect(x: 0, y: 0, width: 1000, height: 700)
    }
    static func onScreen(_ p: CGPoint) -> Bool { room(p).insetBy(dx: -8, dy: -8).contains(p) }
    var spot: CGPoint { CGPoint(x: frame.minX, y: Self.zero - frame.maxY) }
    func put(_ p: CGPoint) { setFrameOrigin(NSPoint(x: p.x, y: Self.zero - p.y - frame.height)) }
    private static func inside(_ f: CGRect) -> CGRect {
        let grip = CGRect(x: f.minX, y: f.maxY - 34, width: 56, height: 34)
        if NSScreen.screens.contains(where: { let i = $0.visibleFrame.intersection(grip); return i.width > 24 && i.height > 16 }) { return f }
        let c = NSPoint(x: f.midX, y: f.midY), v = NSScreen.screens.min { hypot($0.frame.midX - c.x, $0.frame.midY - c.y) < hypot($1.frame.midX - c.x, $1.frame.midY - c.y) }?.visibleFrame ?? f
        return CGRect(x: min(max(f.minX, v.minX + 12), max(v.minX + 12, v.maxX - f.width - 12)), y: min(max(f.minY, v.minY + 12), max(v.minY + 12, v.maxY - f.height - 12)), width: f.width, height: f.height)
    }

    private init(_ n: Note) {
        note = n; n.w = max(n.w, Self.least.width); n.h = max(n.h, Self.least.height)
        let z = n.folded ? Shape.headSize : CGSize(width: n.w, height: n.h)
        super.init(contentRect: Self.inside(CGRect(x: n.x, y: Self.zero - n.y - z.height, width: z.width, height: z.height)), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false; backgroundColor = .clear; hasShadow = true; isReleasedWhenClosed = false; hidesOnDeactivate = false; becomesKeyOnlyIfNeeded = true; animationBehavior = .none; isExcludedFromWindowsMenu = true; isRestorable = false   // 位置和內容都在便簽檔裡，不讓系統另外記一份
        acceptsMouseMovedEvents = true; alphaValue = n.alpha; float(); view = SheetView(self); contentView = view; initialFirstResponder = view.page; title = "Stickitty"
    }
    private func float() { level = note.top ? .floating : .normal; collectionBehavior = note.top ? [.canJoinAllSpaces, .fullScreenAuxiliary] : [.canJoinAllSpaces] }
    override var canBecomeKey: Bool { !note.folded }
    override func sendEvent(_ e: NSEvent) { if e.type == .leftMouseDown { orderFrontRegardless(); if note.folded { line?.raise(self) } }; super.sendEvent(e) }

    /// 開始打字
    func write() { guard !note.folded else { return }; makeKeyAndOrderFront(nil); makeFirstResponder(view.page) }
    override func resignKey() { super.resignKey(); Pens.hide(); view.page.tidy() }
    /// 寫完了：鍵盤還給原本在用的 App
    func leave() { guard isKeyWindow else { return }; makeFirstResponder(nil); orderOut(nil); if !Self.hidden { orderFrontRegardless() } }
    /// 記住現在的位置和大小
    func keep() { let p = note.folded ? line?.point(self) ?? spot : spot; note.x = p.x; note.y = p.y; if !note.folded { note.w = frame.width; note.h = frame.height }; Store.save(note) }

    // MARK: 選單裡的動作

    @objc func fold() {
        let old = frame, folding = !note.folded; Glide.stop(self); if folding { leave() }
        if let line {   // 在隊伍裡：打開放在隊伍旁邊，收起來回自己的位子
            if folding { turn(true, CGRect(origin: spot, size: Shape.headSize)); Glide.to(self, line.point(self)) } else { turn(false, line.beside(self)) }; return
        }
        var f: CGRect
        if folding {
            f = CGRect(x: old.minX, y: old.maxY - Shape.headSize.height, width: Shape.headSize.width, height: Shape.headSize.height)
            if let p = perch, p.open == old { f = p.head }; perch = (f, old)
        } else {
            if let p = perch, p.head == old { f = p.open } else {
            f = CGRect(x: old.minX, y: old.maxY - note.h, width: note.w, height: note.h); let v = (screen ?? NSScreen.screens[0]).visibleFrame
            f.origin.x = max(v.minX, min(f.minX, v.maxX - f.width - 8)); f.origin.y = min(v.maxY - f.height, max(f.minY, v.minY + 8)) }; perch = (old, f)
        }
        turn(folding, CGRect(x: f.minX, y: Self.zero - f.maxY, width: f.width, height: f.height))
    }
    /// 換成貓頭或打開；f 從左上角算
    func turn(_ folding: Bool, _ f: CGRect) {
        note.folded = folding; Bubble.hide(); view.redo { self.setFrame(CGRect(x: f.minX, y: Self.zero - f.maxY, width: f.width, height: f.height), display: true) }; keep(); view.hello(); if !folding { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in if let s = self, !s.note.folded { s.view.peek() } } }
    }
    func wear(_ c: Cat) { note.cat = c; Store.save(note); view.dress(); view.hello() }
    func paper(_ l: Note.Look? = nil, lines: Bool? = nil) {
        if let l { note.look = l; Prefs.d.set(l.rawValue, forKey: "look") }; if let lines { note.lines = lines; Prefs.d.set(lines, forKey: "lines") }; Store.save(note); view.dress()
    }
    func type(_ f: Face? = nil, size: Double? = nil) { if let f { note.font = f.rawValue; f.fetch { for s in Sheet.all where s.note.face == f { s.view.dress() } } }; if let size { note.size = size }; Store.later(note); view.dress() }
    @objc func bigger() { type(size: Rules.size(note.size, 1)) }
    @objc func smaller() { type(size: Rules.size(note.size, -1)) }
    @objc func evenly() { type(size: Prefs.d.double(forKey: "size")) }
    @objc func leaveLine() { line?.drop(self); keep() }
    @objc func asRow() { line?.lay(.row) }
    @objc func asColumn() { line?.lay(.column) }
    func fade(_ a: Double) { note.alpha = min(1, max(LongCat.least, a)); alphaValue = note.alpha; Store.later(note) }
    @objc func toggleTop() { note.top.toggle(); float(); orderFrontRegardless(); Store.save(note) }
    func copyAll() { guard !note.empty else { return }; view.page.copyAll(); view.copied() }
    @objc func another() { Sheet.fresh(by: self) }
    /// 丟掉；有內容的先放進「最近刪除的」
    @objc func discard() {
        Bubble.hide(); Glide.stop(self); orderOut(nil); let l = line; l?.drop(self); Self.all.removeAll { $0 === self }
        if note.empty { Store.erase(note) } else { note.gone = Date(); Store.save(note); Toast.show(note, at: frame) }
    }
    /// 從清單裡點一張：打開、拿到最前面
    static func find(_ n: Note) { if hidden { hideAll(false) }; let s = show(n); if n.folded { s.fold() }; s.write() }
    static func rescue(_ n: Note) { n.gone = nil; if Store.has(n) { Store.save(n) } else { Store.add(n) }; if hidden { hideAll(false) }; let s = show(n); s.keep() }
}

@MainActor final class SheetView: NSView {
    unowned let sheet: Sheet
    let page: Page
    private let scroll = NSScrollView(), paper = CAShapeLayer(), box = CALayer(), grip = CAShapeLayer(), label = NSTextField(labelWithString: "")
    private var face: CALayer?, eyes: CALayer?, tools: [Tool] = [], over = false, busy = false
    private var note: Note { sheet.note }

    init(_ s: Sheet) {
        sheet = s; page = Page(s.note.text, Rules.looks(s.note.styles, s.note.text.utf16.count)); page.owner = s.note.id; page.pics = s.note.pictures.filter { Pics.there($0.file) }; super.init(frame: CGRect(origin: .zero, size: s.frame.size)); wantsLayer = true; autoresizesSubviews = false
        box.cornerCurve = .continuous; box.cornerRadius = Shape.round - Shape.edge; box.backgroundColor = .white; box.borderWidth = 0.5; box.borderColor = CGColor(gray: 0, alpha: 0.09); paper.zPosition = -2; box.zPosition = -1
        layer!.addSublayer(paper); layer!.addSublayer(box)
        scroll.drawsBackground = false; scroll.hasVerticalScroller = true; scroll.scrollerStyle = .overlay; scroll.autohidesScrollers = true; scroll.borderType = .noBorder; scroll.wantsLayer = true; scroll.layer!.cornerRadius = box.cornerRadius; scroll.layer!.cornerCurve = .continuous; scroll.layer!.masksToBounds = true
        scroll.documentView = page; addSubview(scroll)
        label.font = .systemFont(ofSize: 11, weight: .medium); label.alignment = .right; addSubview(label)
        tools = [Tool(.trash) { [unowned s] in s.discard() }, Tool(.more) { [unowned self] in options(at: NSPoint(x: bounds.maxX - 60, y: bounds.maxY - Shape.ear - Shape.strip - 2)) },
                 Tool(.cat) { [unowned s] in s.another() }, Tool(.copy) { [unowned s] in s.copyAll() }, Tool(.list) { [unowned self] in sheet.write(); page.toggleList(nil) }]
        for t in tools { t.alphaValue = 0; addSubview(t) }
        grip.lineWidth = 1.3; grip.lineCap = .round; grip.fillColor = nil; grip.opacity = 0; grip.zPosition = 3; layer!.addSublayer(grip)
        page.changed = { [unowned self] in note.text = page.string; note.styles = Rules.runs(page.looks); note.pictures = page.pics; note.changed = Date(); Store.later(note); count() }
        page.ticked = { [unowned self] in if $0 { hello(0) } }; page.leave = { [unowned s] in s.leave() }; page.grew = { [unowned self] in grow() }
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self)); dress(); speak()
        setAccessibilityElement(true); setAccessibilityRole(.group)
    }
    required init?(coder: NSCoder) { nil }

    // MARK: 樣子

    func dress() {
        let c = note.cat, fur = note.look == .fur, w = NSColor(cgColor: c.words)!
        CATransaction.begin(); CATransaction.setDisableActions(true); face?.removeFromSuperlayer(); paper.fillColor = c.paper; box.isHidden = fur || note.folded
        let (f, e) = Shape.face(c, Shape.k, alone: note.folded); f.zPosition = 2; layer!.addSublayer(f); face = f; eyes = e; if mood != .plain { mood = c.mood; Shape.wear(e, c, mood) }; grip.strokeColor = (fur && c == .black) ? CGColor(gray: 1, alpha: 0.5) : CGColor(gray: 0, alpha: 0.28)
        CATransaction.commit()
        for t in tools { t.tint(w) }; label.textColor = w; page.cat = c; page.fur = fur; page.ruled = note.lines; page.face = note.face; page.size = note.size; page.dress(); scroll.scrollerKnobStyle = fur && c == .black ? .light : .dark
        for v in [scroll, label] as [NSView] + tools { v.isHidden = note.folded }; if note.folded { page.photos.forEach { $0.sleep() } }; place()
    }
    /// 收起、打開：先換大小再重畫，中間不閃
    func redo(_ f: () -> Void) { busy = true; f(); busy = false; over = false; for t in tools { t.alphaValue = 0 }; label.alphaValue = 1; grip.opacity = 0; dress() }
    private func place() {
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit(); sheet.invalidateShadow() }
        let b = bounds; if note.folded { paper.path = Shape.head(at: CGPoint(x: 0, y: Shape.headTop), Shape.k); face?.position = CGPoint(x: 0, y: Shape.headTop); return }
        let top = b.height - Shape.ear, in_ = CGRect(x: Shape.edge, y: Shape.edge, width: b.width - Shape.edge * 2, height: top - Shape.strip - Shape.edge)
        paper.path = Shape.outline(b.width, top); face?.position = CGPoint(x: 0, y: top); box.frame = in_; scroll.frame = in_
        if page.frame.width != in_.width { page.setFrameSize(NSSize(width: in_.width, height: page.frame.height)) }; page.room = in_.size
        for (n, t) in tools.enumerated() { t.frame = CGRect(x: b.width - 30 - CGFloat(n) * 23, y: top - Shape.strip - 1, width: 22, height: Shape.strip) }
        label.sizeToFit(); label.frame = CGRect(x: 60, y: top - Shape.strip + 1, width: b.width - 60 - 13, height: 15)
        let g = CGMutablePath(); for d in [CGFloat(4), 8] { g.move(to: CGPoint(x: b.width - 8 - d, y: 8)); g.addLine(to: CGPoint(x: b.width - 8, y: 8 + d)) }; grip.path = g
    }
    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); if !busy, face != nil { place() } }
    /// 放了圖之後便簽太矮：往下長到看得到，下面沒位子就往上挪，最多 560
    private func grow() {
        let need = page.frame.height - scroll.frame.height; guard need > 1, let v = sheet.screen?.visibleFrame else { return }; let f = sheet.frame, h = min(max(f.height, min(560, v.height - 8)), f.height + need); sheet.setFrame(CGRect(x: f.minX, y: max(min(v.minY + 4, f.minY), f.maxY - h), width: f.width, height: h), display: true); sheet.keep()
    }
    /// 拷貝好了：圖示變成勾，貓眨一下
    func copied() { tools[3].flash(.check); hello(0) }
    /// 換成現在的語言
    func speak() { for (t, s) in zip(tools, [T("delete"), T("tip.more"), T("another"), T("copyAll"), T("tip.todo", "⇧⌘L")]) { t.toolTip = s; t.setAccessibilityLabel(s) }; page.setAccessibilityLabel(T("content")); page.needsDisplay = true; count(); place() }
    private func count() { let s = Rules.sum(note.text); label.stringValue = Words.left(s.left, s.done); let t = note.empty ? T("note") : note.name; sheet.title = t; setAccessibilityLabel(T("noteNamed", t)) }

    /// 眨一下眼；滑鼠在上面時一直瞇著
    func hello(_ after: Double = 0.35) { DispatchQueue.main.asyncAfter(deadline: .now() + after) { [weak self] in guard let self else { return }; wear(note.cat.mood == .wink ? .glad : .wink); DispatchQueue.main.asyncAfter(deadline: .now() + (after == 0 ? 0.6 : 0.28)) { [weak self] in if let self { wear(over ? note.cat.mood : .plain) } } } }
    private(set) var mood = Mood.plain
    private func wear(_ m: Mood) { mood = m; if let eyes { Shape.wear(eyes, note.cat, m) } }

    // MARK: 滑鼠

    /// 滑鼠現在是不是真的在這張上面。收起、打開的瞬間系統不會再報一次進出，得自己看
    private var here: Bool { let p = Sheet.mouse(); return sheet.isVisible && bounds.contains(convert(sheet.convertPoint(fromScreen: p), from: nil)) && NSWindow.windowNumber(at: p, belowWindowWithWindowNumber: 0) == sheet.windowNumber }
    func look() { let on = here; if on != over { hover(on) } }
    /// 剛打開時用：只把按鈕叫出來，不收掉。電腦忙時系統會晚一點才認得視窗，這時說「不在」不能信；滑鼠真的離開會另外通知
    func peek() { if !over, here { hover(true) } }
    override func mouseEntered(with e: NSEvent) { hover(true) }
    override func mouseExited(with e: NSEvent) { if note.folded { hover(false) } else { look() } }
    func hover(_ on: Bool) {
        if on != over { wear(on ? note.cat.mood : .plain) }; over = on
        if note.folded { if on { let s = Rules.sum(note.text); Bubble.show([note.name, Words.left(s.left, s.done)].filter { !$0.isEmpty }.joined(separator: "・"), beside: sheet) } else { Bubble.hide() }; return }
        NSAnimationContext.runAnimationGroup { $0.duration = 0.12; for t in tools { t.animator().alphaValue = on ? 1 : 0 }; label.animator().alphaValue = on ? 0 : 1 }; grip.opacity = on ? 1 : 0
    }
    override var needsPanelToBecomeKey: Bool { false }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    private struct Sides: OptionSet { let rawValue: Int; static let left = Sides(rawValue: 1), right = Sides(rawValue: 2), low = Sides(rawValue: 4) }
    /// 拉大小的地方：左右和下面的邊、下面兩個角
    private func sides(_ p: NSPoint) -> Sides {
        guard !note.folded, bounds.contains(p), p.y < bounds.height - Shape.ear - Shape.strip else { return [] }
        let b = bounds, c: CGFloat = 15; if p.y < c { if p.x < c { return [.left, .low] }; if p.x > b.width - c { return [.right, .low] } }
        return p.y < 6 ? .low : p.x < 6 ? .left : p.x > b.width - 6 ? .right : []
    }
    private func cursor(_ s: Sides) -> NSCursor? {
        guard !s.isEmpty else { return nil }
        return .frameResize(position: s == .low ? .bottom : s == .left ? .left : s == .right ? .right : s.contains(.left) ? .bottomLeft : .bottomRight, directions: .all)
    }
    private func onHead(_ p: NSPoint) -> Bool { note.folded || (p.x < 90 * Shape.k && p.y > bounds.height - Shape.ear - Shape.strip) }
    override func mouseMoved(with e: NSEvent) { if !over, !note.folded { hover(true) }; let p = convert(e.locationInWindow, from: nil); if let c = cursor(sides(p)) { c.set() } else if onHead(p) { NSCursor.pointingHand.set() } else if p.y > bounds.height - Shape.ear - Shape.strip { NSCursor.arrow.set() } }
    override func hitTest(_ p: NSPoint) -> NSView? { let q = convert(p, from: superview); if !bounds.contains(q) { return nil }; if !sides(q).isEmpty || note.folded { return self }; return super.hitTest(p) }

    override func mouseDown(with e: NSEvent) {
        let p = convert(e.locationInWindow, from: nil), s = sides(p), f = sheet.frame, a = sheet.convertPoint(toScreen: e.locationInWindow); var moved = false, carry: Carry?; Bubble.hide(); Pens.hide()
        while let n = sheet.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            let m = Sheet.mouse(), d = CGPoint(x: m.x - a.x, y: m.y - a.y); if hypot(d.x, d.y) > 3 { moved = true }
            if moved, note.folded { if carry == nil { carry = Carry(sheet, alone: !e.modifierFlags.union(n.modifierFlags).isDisjoint(with: .shift)) }; carry!.to(CGPoint(x: d.x, y: -d.y)) }
            else if moved, s.isEmpty { sheet.setFrameOrigin(NSPoint(x: f.minX + d.x, y: f.minY + d.y)) }
            else if moved {
                var r = f; if s.contains(.right) { r.size.width = max(Sheet.least.width, f.width + d.x) }
                if s.contains(.left) { r.size.width = max(Sheet.least.width, f.width - d.x); r.origin.x = f.maxX - r.width }
                if s.contains(.low) { r.size.height = max(Sheet.least.height, f.height - d.y); r.origin.y = f.maxY - r.height }
                sheet.setFrame(CGRect(x: r.minX.rounded(), y: r.minY.rounded(), width: r.width.rounded(), height: r.height.rounded()), display: true)
            }
            if n.type == .leftMouseUp { break }
        }
        if let carry { if carry.done() { hover(false) } else { look() } } else if moved { sheet.keep(); if note.folded, over { hover(true) } } else if s.isEmpty, onHead(p), e.clickCount == 1 { sheet.fold() }   // 點貓頭：收起來／打開
    }
    override func menu(for e: NSEvent) -> NSMenu? { Options.menu(sheet) }
    private func options(at p: NSPoint) { Options.menu(sheet).popUp(positioning: nil, at: p, in: self); if note.folded { over = here; if !over { hover(false) } } else { hover(here) } }
}

/// 便簽上緣的小按鈕
@MainActor final class Tool: NSButton {
    private let act: () -> Void, name: Icons.Name
    init(_ n: Icons.Name, _ a: @escaping () -> Void) {
        act = a; name = n; super.init(frame: .zero); image = Icons.image(n, 16, bold: 2); imagePosition = .imageOnly; isBordered = false; refusesFirstResponder = true; target = self; action = #selector(go); wantsLayer = true; layer!.cornerRadius = 6
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { nil }
    func tint(_ c: NSColor) { contentTintColor = c }
    /// 先換成別的圖示，一秒後換回來
    func flash(_ n: Icons.Name) { image = Icons.image(n, 16, bold: 2.4); DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in if let s = self { s.image = Icons.image(s.name, 16, bold: 2) } } }
    @objc private func go() { act() }
    override var needsPanelToBecomeKey: Bool { false }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override func mouseEntered(with e: NSEvent) { layer!.backgroundColor = contentTintColor?.withAlphaComponent(0.16).cgColor }
    override func mouseExited(with e: NSEvent) { layer!.backgroundColor = nil }
}

/// 收起來的貓頭旁邊的小字：這是哪一張
@MainActor enum Bubble {
    private(set) static var w: NSPanel?
    static func show(_ s: String, beside p: NSWindow) {
        hide(); let l = NSTextField(labelWithString: s); l.font = .systemFont(ofSize: 12, weight: .medium); l.textColor = NSColor(white: 0.16, alpha: 1); l.sizeToFit()
        let z = NSSize(width: l.frame.width + 20, height: 26), v = (p.screen ?? NSScreen.screens[0]).visibleFrame, f = p.frame, s = p as? Sheet
        // 放在旁邊沒有貓的那一邊；都有貓或超出螢幕，就換下一邊
        let all: [(Line.Edge, NSPoint)] = [(.right, NSPoint(x: f.maxX + 6, y: f.midY - z.height / 2 - 3)), (.below, NSPoint(x: f.midX - z.width / 2, y: f.minY - z.height - 5)), (.above, NSPoint(x: f.midX - z.width / 2, y: f.maxY + 3)), (.left, NSPoint(x: f.minX - 6 - z.width, y: f.midY - z.height / 2 - 3))], open = s.flatMap { s in s.line?.free(s) } ?? [.right, .left]
        func fits(_ q: NSPoint, _ e: Line.Edge) -> Bool { switch e { case .right: q.x + z.width < v.maxX; case .left: q.x > v.minX; case .below: q.y > v.minY; case .above: q.y + z.height < v.maxY } }
        let at = all.first { open.contains($0.0) && fits($0.1, $0.0) } ?? all.first { fits($0.1, $0.0) } ?? all[0]
        let n = NSPanel(contentRect: CGRect(x: min(max(at.1.x, v.minX + 4), v.maxX - z.width - 4), y: at.1.y, width: z.width, height: z.height), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        n.isOpaque = false; n.backgroundColor = .clear; n.hasShadow = true; n.ignoresMouseEvents = true; n.level = p.level; n.collectionBehavior = p.collectionBehavior; n.isReleasedWhenClosed = false; n.animationBehavior = .none; n.hidesOnDeactivate = false
        let b = NSView(); b.wantsLayer = true; b.layer!.backgroundColor = .white; b.layer!.cornerRadius = 9; b.layer!.cornerCurve = .continuous; n.contentView = b; l.setFrameOrigin(NSPoint(x: 10, y: (z.height - l.frame.height) / 2)); b.addSubview(l); n.orderFrontRegardless(); w = n
    }
    static func hide() { w?.orderOut(nil); w = nil }
}
