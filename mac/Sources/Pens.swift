import AppKit

/// 用滑鼠選好字，旁邊跳出來的一排筆：粗、斜、刪除線、四種螢光筆、四種底線
@MainActor enum Pens {
    private(set) static var w: NSPanel?
    private static weak var page: Page?
    private static let side: CGFloat = 23, gap: CGFloat = 9
    static let all: [Page.Look] = [.bold, .slant, .strike] + (1...4).map { .mark($0) } + (1...4).map { .under($0) }

    static func show(_ p: Page) {
        hide(); guard let host = p.window, p.selectedRange().length > 0 else { return }; page = p
        let b = NSView(); b.wantsLayer = true; b.layer!.backgroundColor = .white; b.layer!.cornerRadius = 10; b.layer!.cornerCurve = .continuous; b.appearance = NSAppearance(named: .aqua); var x: CGFloat = 5
        for (i, l) in all.enumerated() {
            if i == 3 || i == 7 { let s = NSView(frame: CGRect(x: x + gap / 2 - 0.5, y: 8, width: 1, height: 15)); s.wantsLayer = true; s.layer!.backgroundColor = CGColor(gray: 0, alpha: 0.12); b.addSubview(s); x += gap }
            let c = Nib(l) { p.wear(l); refresh() }; c.frame = CGRect(x: x, y: 4, width: side, height: side); b.addSubview(c); x += side
        }
        let z = CGSize(width: x + 5, height: side + 8), at = p.firstRect(forCharacterRange: p.selectedRange(), actualRange: nil), v = (host.screen ?? NSScreen.screens[0]).visibleFrame, f = host.frame
        var y = min(max(at.maxY, f.minY), f.maxY) + 5; if y + z.height > v.maxY { y = max(v.minY, min(at.minY, f.maxY) - z.height - 5) }
        let n = NSPanel(contentRect: CGRect(x: min(max(at.midX - z.width / 2, v.minX + 6), v.maxX - z.width - 6), y: y, width: z.width, height: z.height), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        n.isOpaque = false; n.backgroundColor = .clear; n.hasShadow = true; n.level = NSWindow.Level(max(host.level.rawValue, NSWindow.Level.floating.rawValue) + 1); n.collectionBehavior = host.collectionBehavior; n.isReleasedWhenClosed = false; n.animationBehavior = .none; n.hidesOnDeactivate = false; n.becomesKeyOnlyIfNeeded = true; n.isExcludedFromWindowsMenu = true
        n.contentView = b; w = n; refresh(); n.orderFrontRegardless()
    }
    static func hide() { w?.orderOut(nil); w = nil; page = nil }
    /// 選到的字現在是什麼樣子，那枝筆就有底色
    static func refresh() {
        guard let page, let w else { return }; let k = page.worn
        for case let c as Nib in w.contentView!.subviews {
            let on: Bool; switch c.look { case .bold: on = k & Rules.bold != 0; case .slant: on = k & Rules.slant != 0; case .strike: on = k & Rules.struck != 0; case .mark(let n): on = Rules.mark(of: k) == n; case .under(let n): on = Rules.under(of: k) == n }
            c.state = on ? .on : .off; c.needsDisplay = true
        }
    }

    /// 一枝筆
    final class Nib: NSButton {
        let look: Page.Look; private let act: () -> Void; private var over = false
        init(_ l: Page.Look, _ a: @escaping () -> Void) {
            look = l; act = a; super.init(frame: .zero); isBordered = false; title = ""; setButtonType(.pushOnPushOff); refusesFirstResponder = true; target = self; action = #selector(go)
            let s: String; switch l { case .bold: s = T("bold", "⌘B"); case .slant: s = T("slant", "⌘I"); case .strike: s = T("strike", "⇧⌘X"); case .mark: s = T("mark", "⇧⌘H"); case .under: s = T("under", "⌘U") }
            toolTip = s; setAccessibilityLabel(s); addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self))
        }
        required init?(coder: NSCoder) { nil }
        @objc private func go() { act() }
        override var needsPanelToBecomeKey: Bool { false }
        override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
        override func mouseEntered(with e: NSEvent) { over = true; needsDisplay = true }
        override func mouseExited(with e: NSEvent) { over = false; needsDisplay = true }
        override func draw(_ r: NSRect) {
            let b = bounds; if state == .on || over { NSColor(white: 0, alpha: state == .on ? 0.13 : 0.06).setFill(); NSBezierPath(roundedRect: b.insetBy(dx: 0.5, dy: 0.5), xRadius: 6, yRadius: 6).fill() }
            let ink = NSColor(white: 0.18, alpha: 1); var s = "A", a: [NSAttributedString.Key: Any] = [.foregroundColor: ink, .font: Face.round.font(13, 1)], dy: CGFloat = 0
            switch look {
            case .bold: s = "B"; a[.font] = Face.round.font(14, 3)
            case .slant: s = "I"; a[.font] = Face.round.font(14, 0); a[.obliqueness] = 0.22
            case .strike: s = "S"; a[.font] = Face.round.font(14, 1); a[.strikethroughStyle] = NSUnderlineStyle.single.rawValue; a[.strikethroughColor] = ink
            case .mark(let n): Pen.marks[n - 1].setFill(); NSBezierPath(roundedRect: CGRect(x: b.midX - 7.5, y: b.midY - 7.5, width: 15, height: 15), xRadius: 4.5, yRadius: 4.5).fill(); a[.font] = Face.round.font(11, 1)
            case .under(let n): Pen.unders[n - 1].setStroke(); let p = NSBezierPath(); p.lineWidth = 2.4; p.lineCapStyle = .round; p.move(to: CGPoint(x: b.midX - 5, y: b.midY + 7)); p.line(to: CGPoint(x: b.midX + 5, y: b.midY + 7)); p.stroke(); a[.font] = Face.round.font(12, 1); dy = -2
            }
            let z = (s as NSString).size(withAttributes: a); (s as NSString).draw(at: NSPoint(x: b.midX - z.width / 2, y: b.midY - z.height / 2 + dy), withAttributes: a)
        }
        override var isFlipped: Bool { true }
    }
}
