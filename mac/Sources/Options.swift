import AppKit
import SwiftUI

/// 右鍵或「…」：換貓、換紙、透明度，再來才是一般的選單項目
@MainActor enum Options {
    static func menu(_ s: Sheet) -> NSMenu {
        let m = NSMenu(); m.autoenablesItems = false; m.minimumWidth = 252
        func row(_ v: some View) { let i = NSMenuItem(), h = NSHostingView(rootView: v.frame(width: 252)); h.frame.size = h.fittingSize; i.view = h; m.addItem(i) }
        func add(_ t: String, _ a: Selector, _ k: String = "", on: Bool = false) { let x = m.addItem(withTitle: t, action: a, keyEquivalent: k); x.target = s; x.state = on ? .on : .off }
        row(Looks(sheet: s, cat: s.note.cat)); m.addItem(.separator())
        add(T("onTop"), #selector(Sheet.toggleTop), on: s.note.top); add(s.note.folded ? T("open") : T("fold"), #selector(Sheet.fold), "w"); if !s.note.empty { add(T("copyAll"), #selector(Sheet.copyAll)) }; if !s.note.folded { add(T("addPic"), #selector(Sheet.addPicture)) }
        if let l = s.line { m.addItem(.separator()); if s.note.folded { if !l.straight(.row) { add(T("toRow"), #selector(Sheet.asRow)) }; if !l.straight(.column) { add(T("toColumn"), #selector(Sheet.asColumn)) } }; add(T("leaveLine"), #selector(Sheet.leaveLine)) }
        m.addItem(.separator()); add(T("another"), #selector(Sheet.another), "n"); add(T("delete"), #selector(Sheet.discard)); return m
    }

    /// 上半部：換了貓，紙和腳印的顏色跟著換
    struct Looks: View {
        let sheet: Sheet; @State var cat: Cat
        var body: some View {
            VStack(spacing: 0) {
                Cats(on: cat) { cat = $0; sheet.wear($0) }
                if !sheet.note.folded { Papers(sheet: sheet, cat: cat, look: sheet.note.look, lines: sheet.note.lines) }
                if !sheet.note.folded { Faces(cat: cat, on: sheet.note.face) { sheet.type($0) }.padding(.vertical, 4); HStack(spacing: 8) { Text(T("size")).font(.system(size: 13)).fixedSize(); Spacer(minLength: 0); Sizes(cat: cat, on: sheet.note.size) { sheet.type(size: $0) } }.padding(.horizontal, 14).padding(.vertical, 2) }
                HStack(spacing: 8) { Text(T("opacity")).font(.system(size: 13)); Trail(sheet: sheet, cat: cat).frame(height: 22) }.padding(.horizontal, 14).padding(.vertical, 5)
            }
        }
    }
    private struct Trail: NSViewRepresentable {
        let sheet: Sheet, cat: Cat
        func makeNSView(context: Context) -> Paws { Paws(sheet.note.alpha, cat.collar) { sheet.fade($0) } }
        func updateNSView(_ v: Paws, context: Context) { v.tint = cat.collar }
    }

    private struct Cats: View {
        let on: Cat; let pick: (Cat) -> Void
        var body: some View {
            HStack(spacing: 3) {
                ForEach(Cat.allCases, id: \.self) { c in
                    Button { pick(c) } label: {
                        Image(nsImage: Shape.icon(c, 29)).frame(width: 36, height: 34).background(on == c ? AnyShapeStyle(.primary.opacity(0.12)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 10)).contentShape(.rect)
                    }.buttonStyle(.plain).help(c.name).accessibilityLabel(c.name).accessibilityAddTraits(on == c ? .isSelected : [])
                }
            }.padding(.top, 4).padding(.bottom, 2)
        }
    }
    private struct Papers: View {
        let sheet: Sheet, cat: Cat; @State var look: Note.Look; @State var lines: Bool
        var body: some View {
            HStack(spacing: 6) {
                thumb(T("card"), .card, false, look == .card) { look = .card; sheet.paper(.card) }; thumb(T("fur"), .fur, false, look == .fur) { look = .fur; sheet.paper(.fur) }
                Divider().frame(height: 40).padding(.horizontal, 3)
                thumb(T("plain"), look, false, !lines) { lines = false; sheet.paper(lines: false) }; thumb(T("lined"), look, true, lines) { lines = true; sheet.paper(lines: true) }
            }.padding(.vertical, 4)
        }
        private func thumb(_ s: String, _ l: Note.Look, _ ruled: Bool, _ on: Bool, _ f: @escaping () -> Void) -> some View {
            let c = cat, line = l == .fur && c == .black ? Color.white.opacity(0.5) : Color.black.opacity(0.32)
            return Button(action: f) {
                VStack(spacing: 3) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6).fill(Color(cgColor: c.paper)); if l == .card { RoundedRectangle(cornerRadius: 4).fill(.white).padding(EdgeInsets(top: 6, leading: 2, bottom: 2, trailing: 2)) }
                        if ruled { VStack(spacing: 5) { ForEach(0..<3, id: \.self) { _ in Path { $0.move(to: .zero); $0.addLine(to: CGPoint(x: 28, y: 0)) }.stroke(line, style: StrokeStyle(lineWidth: 1, dash: [2.5, 2.5])).frame(width: 28, height: 1) } }.padding(.top, 5) }
                    }.frame(width: 42, height: 31).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.black.opacity(0.14), lineWidth: 0.5)).padding(2.5).overlay(RoundedRectangle(cornerRadius: 8.5).strokeBorder(on ? cat.accent : .clear, lineWidth: 2))
                    Text(s).font(.system(size: 11)).foregroundStyle(on ? .primary : .secondary)
                }.contentShape(.rect)
            }.buttonStyle(.plain).accessibilityLabel(s).accessibilityAddTraits(on ? .isSelected : [])
        }
    }
}
/// 選字體：每一格就用那種字體寫。名字只給滑鼠停著的時候和讀螢幕的軟體
struct Faces: View {
    let cat: Cat; @State var on: Face; let pick: (Face) -> Void
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Face.allCases, id: \.self) { f in
                Button { on = f; pick(f) } label: {
                    Text(Face.sample).font(Font(f.font(17) as CTFont)).lineLimit(1).fixedSize().frame(width: 38, height: 27).background(.white, in: .rect(cornerRadius: 6)).foregroundStyle(Color(white: 0.16)).overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.black.opacity(0.14), lineWidth: 0.5)).padding(2.5).overlay(RoundedRectangle(cornerRadius: 8.5).strokeBorder(on == f ? cat.accent : .clear, lineWidth: 2)).contentShape(.rect)
                }.buttonStyle(.plain).help(f.name).accessibilityLabel(f.name).accessibilityAddTraits(on == f ? .isSelected : [])
            }
        }
    }
}
/// 選大小：七隻由小到大的貓坐成一排，選到的那隻醒著
struct Sizes: View {
    let cat: Cat; @State var on: Double; let pick: (Double) -> Void
    static func side(_ i: Int) -> CGFloat { 14 + CGFloat(i) * 2 }
    var body: some View {
        let now = Rules.size(on, 0)
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(Array(Rules.sizes.enumerated()), id: \.0) { i, z in
                let k = Self.side(i), me = now == z
                Button { on = z; pick(z) } label: { Image(nsImage: me ? Shape.icon(cat, k) : Shape.shade(k)).renderingMode(me ? .original : .template).foregroundStyle(.primary.opacity(0.2)).padding(.bottom, -k * 0.2).frame(width: k + 1.5, height: 27, alignment: .bottom).padding(.bottom, 4).contentShape(.rect) }   // 圖示的下巴下面有空，往下挪才會坐在同一條線上
                    .buttonStyle(.plain).help("\(Int(z))").accessibilityLabel("\(Int(z))").accessibilityAddTraits(me ? .isSelected : [])
            }
        }
    }
}
/// 一鍵排隊排成什麼樣子
struct Ways: View {
    let cat: Cat; @AppStorage("lineAs") private var on = ""
    var body: some View {
        HStack(spacing: 8) { ForEach(Line.Kind.allCases, id: \.self) { k in
            let me = on == k.rawValue, c = k == .row ? [(-1.0, 0.0), (0, 0), (1, 0)] : k == .column ? [(0, -1), (0, 0), (0, 1)] : [(-0.5, -0.5), (0.5, -0.5), (0.5, 0.5)], s = k == .row ? T("asRow") : k == .column ? T("asColumn") : T("asLast")
            Button { on = k.rawValue } label: {
                VStack(spacing: 3) {
                    ZStack { ForEach(0..<3, id: \.self) { Image(nsImage: Shape.icon([Cat.white, .orange, .grey][$0], 14)).offset(x: c[$0].0 * 15.5, y: c[$0].1 * 12.5) } }.frame(width: 58, height: 44).background(.background.opacity(0.7), in: .rect(cornerRadius: 7)).overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.primary.opacity(0.12), lineWidth: 0.5)).padding(2.5).overlay(RoundedRectangle(cornerRadius: 9.5).strokeBorder(me ? cat.accent : .clear, lineWidth: 2))
                    Text(s).font(.system(size: 11)).foregroundStyle(me ? .primary : .secondary)
                }.contentShape(.rect)
            }.buttonStyle(.plain).accessibilityLabel(s).accessibilityAddTraits(me ? .isSelected : [])
        } }
    }
}
/// 調透明度：一排貓腳印，越多越清楚，一個是 5％
final class Paws: NSView {
    static let count = 15; static let least = 0.3
    private(set) var value: Double; var tint: CGColor { didSet { draw(old: value) } }
    private let change: (Double) -> Void, paws = (0..<count).map { _ in CAShapeLayer() }
    init(_ v: Double, _ c: CGColor, _ f: @escaping (Double) -> Void) {
        value = v; tint = c; change = f; super.init(frame: CGRect(x: 0, y: 0, width: 176, height: 22)); wantsLayer = true; toolTip = T("paws"); setAccessibilityElement(true); setAccessibilityRole(.slider); setAccessibilityLabel(T("opacity")); setAccessibilityHelp(T("paws"))
        for (i, l) in paws.enumerated() { l.path = Shape.paw; l.setAffineTransform(CGAffineTransform(rotationAngle: i % 2 == 0 ? -0.12 : -0.5).scaledBy(x: 0.92, y: 0.92)); layer!.addSublayer(l) }; draw(old: v)
    }
    required init?(coder: NSCoder) { nil }
    static func steps(_ v: Double) -> Int { min(count, max(1, Int(((v - least) / 0.05).rounded()) + 1)) }
    private var step: CGFloat { bounds.width / CGFloat(Self.count) }
    private func draw(old: Double) {
        CATransaction.begin(); CATransaction.setDisableActions(true); let n = Self.steps(value), was = Self.steps(old)
        for (i, l) in paws.enumerated() {
            l.fillColor = tint; l.position = CGPoint(x: (CGFloat(i) + 0.5) * step, y: bounds.midY + (i % 2 == 0 ? 2 : -2)); l.opacity = i < n ? 1 : 0.22
            if i < n, i >= was, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { let k = CAKeyframeAnimation(keyPath: "transform.scale"); k.values = [0.5, 1.25, 1].map { $0 * 0.92 }; k.keyTimes = [0, 0.6, 1]; k.duration = 0.2; l.add(k, forKey: "step") }   // 剛踩上去的彈一下
        }
        CATransaction.commit(); setAccessibilityValue("\(Int((value * 100).rounded()))%")
    }
    override func setFrameSize(_ s: NSSize) { super.setFrameSize(s); draw(old: value) }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    private func set(_ n: Int) { let v = Self.least + 0.05 * Double(min(Self.count, max(1, n)) - 1), old = value; guard abs(v - old) > 0.001 else { return }; value = v; draw(old: old); change(v) }
    /// 點到或滑到第幾個，就留到第幾個
    override func mouseDown(with e: NSEvent) { var n: NSEvent? = e; while let x = n { set(Int((convert(x.locationInWindow, from: nil).x / step).rounded(.down)) + 1); if x.type == .leftMouseUp { break }; n = window?.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) } }
    override func accessibilityPerformIncrement() -> Bool { set(Self.steps(value) + 1); return true }
    override func accessibilityPerformDecrement() -> Bool { set(Self.steps(value) - 1); return true }
}

extension NSMenuItem {
    /// macOS 27 起選單圖示預設藏起來，要指定才顯示
    func showIcon() { if responds(to: Selector(("setPreferredImageVisibility:"))) { setValue(1, forKey: "preferredImageVisibility") } }
}

/// 剛刪掉的那一張：留幾秒讓人反悔
@MainActor enum Toast {
    private static var w: NSPanel?, t: Timer?
    static func show(_ n: Note, at f: CGRect) {
        hide(); let v = NSHostingView(rootView: Row(cat: n.cat) { hide(); Sheet.rescue(n) }), z = v.fittingSize, s = (NSScreen.screens.first { $0.frame.intersects(f) } ?? NSScreen.screens[0]).visibleFrame
        let p = NSPanel(contentRect: CGRect(x: min(max(f.minX, s.minX + 12), s.maxX - z.width - 12), y: min(max(f.maxY - z.height - 10, s.minY + 12), s.maxY - z.height - 12), width: z.width, height: z.height), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = true; p.level = .floating; p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]; p.isReleasedWhenClosed = false; p.becomesKeyOnlyIfNeeded = true; p.hidesOnDeactivate = false; p.animationBehavior = .none
        let g = NSVisualEffectView(); g.material = .popover; g.blendingMode = .behindWindow; g.state = .active; g.maskImage = NSImage(size: NSSize(width: 41, height: 41), flipped: false) { NSColor.black.setFill(); NSBezierPath(roundedRect: $0, xRadius: 20, yRadius: 20).fill(); return true }; g.maskImage!.capInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20); g.maskImage!.resizingMode = .stretch
        v.autoresizingMask = [.width, .height]; v.frame = CGRect(origin: .zero, size: z); g.frame = v.frame; g.addSubview(v); p.contentView = g; p.orderFrontRegardless(); w = p
        let k = Timer(timeInterval: 6, repeats: false) { _ in MainActor.assumeIsolated { hide() } }; RunLoop.main.add(k, forMode: .common); t = k
    }
    static func hide() { t?.invalidate(); t = nil; w?.orderOut(nil); w = nil }
    #if SELFTEST
    static var window: NSWindow? { w }
    #endif
    private struct Row: View {
        let cat: Cat, back: () -> Void
        var body: some View {
            HStack(spacing: 9) { Image(nsImage: Shape.icon(cat, 24)); Text(T("gone")); Button(T("rescue"), action: back).buttonStyle(.plain).fontWeight(.semibold).foregroundStyle(cat.tint).padding(.vertical, 6).contentShape(.rect) }.font(.system(size: 13)).padding(.leading, 13).padding(.trailing, 16).frame(height: 41).fixedSize()
        }
    }
}
