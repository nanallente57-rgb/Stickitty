import AppKit
import SwiftUI

/// 右鍵或「…」：換貓、換紙、透明度，再來才是一般的選單項目
@MainActor enum Options {
    static func menu(_ s: Sheet) -> NSMenu {
        let m = NSMenu(); m.autoenablesItems = false; m.minimumWidth = 252
        func row(_ v: some View) { let i = NSMenuItem(), h = NSHostingView(rootView: v.frame(width: 252)); h.frame.size = h.fittingSize; i.view = h; m.addItem(i) }
        func add(_ t: String, _ a: Selector, _ k: String = "", on: Bool = false) { let x = m.addItem(withTitle: t, action: a, keyEquivalent: k); x.target = s; x.state = on ? .on : .off }
        row(Looks(sheet: s, cat: s.note.cat)); m.addItem(.separator())
        add(T("onTop"), #selector(Sheet.toggleTop), on: s.note.top); add(s.note.folded ? T("open") : T("fold"), #selector(Sheet.fold), "w")
        if let l = s.line { m.addItem(.separator()); if s.note.folded { if !l.straight(.row) { add(T("toRow"), #selector(Sheet.asRow)) }; if !l.straight(.column) { add(T("toColumn"), #selector(Sheet.asColumn)) } }; add(T("leaveLine"), #selector(Sheet.leaveLine)) }
        m.addItem(.separator()); add(T("another"), #selector(Sheet.another), "n"); add(T("delete"), #selector(Sheet.discard)); return m
    }

    /// 上半部：換了貓，下面的紙、腳印和長長貓都跟著換
    struct Looks: View {
        let sheet: Sheet; @State var cat: Cat
        var body: some View {
            VStack(spacing: 0) {
                Cats(on: cat) { cat = $0; sheet.wear($0) }
                if !sheet.note.folded { Papers(sheet: sheet, cat: cat, look: sheet.note.look, lines: sheet.note.lines) }
                if !sheet.note.folded { Faces(cat: cat, on: sheet.note.face) { sheet.type($0) }.padding(.vertical, 4); HStack(spacing: 8) { Text(T("size")).font(.system(size: 13)).fixedSize(); Spacer(minLength: 0); Sizes(cat: cat, on: sheet.note.size) { sheet.type(size: $0) } }.padding(.horizontal, 14).padding(.vertical, 2) }
                HStack(spacing: 8) { Text(T("opacity")).font(.system(size: 13)); Trail(sheet: sheet, cat: cat).frame(height: LongCat.high) }.padding(.horizontal, 14).padding(.vertical, 2)
            }
        }
    }
    private struct Trail: NSViewRepresentable {
        let sheet: Sheet, cat: Cat
        func makeNSView(context: Context) -> LongCat { LongCat(sheet.note.alpha, cat) { sheet.fade($0) } }
        func updateNSView(_ v: LongCat, context: Context) { v.cat = cat }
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
/// 選字的大小：腳印就是貓寫的字，由小到大七個
struct Sizes: View {
    let cat: Cat; @State var on: Double; let pick: (Double) -> Void
    static let wide: [CGFloat] = [8.5, 10.5, 12.5, 14.5, 17, 19.5, 22.5]
    var body: some View {
        let now = Rules.size(on, 0)
        HStack(alignment: .bottom, spacing: 0) {
            ForEach(Array(Rules.sizes.enumerated()), id: \.0) { i, z in
                let w = Self.wide[i], me = now == z
                Button { on = z; pick(z) } label: { Print().fill(me ? AnyShapeStyle(cat.accent) : AnyShapeStyle(.primary.opacity(0.2))).frame(width: w, height: w * 0.8).rotationEffect(.radians(i % 2 == 0 ? 0.1 : -0.1)).padding(.bottom, 5).frame(width: w + 6, height: 29, alignment: .bottom).contentShape(.rect) }
                    .buttonStyle(.plain).help("\(Int(z))").accessibilityLabel("\(Int(z))").accessibilityAddTraits(me ? .isSelected : [])
            }
        }
    }
    private struct Print: SwiftUI.Shape { func path(in r: CGRect) -> Path { let b = Shape.paw.boundingBoxOfPath, k = r.width / b.width; return Path(Shape.paw).applying(CGAffineTransform(translationX: r.midX - b.midX * k, y: r.midY + b.midY * k).scaledBy(x: k, y: -k)) } }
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
/// 調透明度：抓著尾巴往右拉，貓就變長，頭留在左邊。貓越長，便簽越清楚；普通長度的貓是 20％，整條拉滿是 100％
final class LongCat: NSView {
    static let least = 0.2, high: CGFloat = 31, short: CGFloat = 62
    private(set) var value: Double; var cat: Cat { didSet { needsDisplay = true } }
    private let change: (Double) -> Void; private var shown: Double, tick: Timer?
    private(set) var mood = Mood.roll(Mood.allCases) { didSet { needsDisplay = true } }      // 每次打開選單、每次拉牠都換一種表情
    init(_ v: Double, _ c: Cat, _ f: @escaping (Double) -> Void) { value = v; shown = v; cat = c; change = f; super.init(frame: CGRect(x: 0, y: 0, width: 176, height: Self.high)); setAccessibilityElement(true); setAccessibilityRole(.slider); setAccessibilityLabel(T("opacity")); speak() }
    required init?(coder: NSCoder) { nil }
    private func speak() { setAccessibilityValue("\(Int((value * 100).rounded()))%") }
    override func draw(_ r: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }; let h = -Shape.longLow * Shape.longK; NSColor.labelColor.withAlphaComponent(0.08).setFill(); NSBezierPath(roundedRect: NSRect(x: 1, y: 1, width: bounds.width - 2, height: h), xRadius: h / 2, yRadius: h / 2).fill()
        c.translateBy(x: 1, y: 1); Shape.long(c, cat, long(shown) - 2, mood)
    }
    /// 透明度和貓的長度互換
    private func long(_ v: Double) -> CGFloat { Self.short + (bounds.width - Self.short) * (v - Self.least) / (1 - Self.least) }
    private func clear(_ l: CGFloat) -> Double { Self.least + (1 - Self.least) * (l - Self.short) / max(1, bounds.width - Self.short) }
    /// glide：點在遠處時慢慢長過去
    func set(_ v: Double, glide: Bool = false) {
        let v = (min(1, max(Self.least, v > 0.975 ? 1 : v)) * 100).rounded() / 100; if v != value { value = v; speak(); change(v) }; tick?.invalidate(); tick = nil
        guard glide, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { shown = value; needsDisplay = true; return }
        let from = shown, start = CACurrentMediaTime(), t = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] t in MainActor.assumeIsolated { guard let self else { return t.invalidate() }; let u = min(1, (CACurrentMediaTime() - start) / 0.22); self.shown = from + (self.value - from) * (1 - pow(1 - u, 3)); self.needsDisplay = true; if u == 1 { t.invalidate() } } }; RunLoop.main.add(t, forMode: .common); tick = t
    }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    /// 抓住尾巴就跟著手走；點別的地方，尾巴會過去
    override func mouseDown(with e: NSEvent) {
        let x = convert(e.locationInWindow, from: nil).x, l = long(value), tail = (l - 22...l + 6).contains(x), hold = tail ? l - x : 9; mood = .other(than: mood); if !tail { set(clear(x + hold), glide: true) }
        while let n = window?.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) { let y = convert(n.locationInWindow, from: nil).x; if n.type == .leftMouseDragged { set(clear(y + hold)) } else { break } }
    }
    override func accessibilityPerformIncrement() -> Bool { set(value + 0.05); return true }
    override func accessibilityPerformDecrement() -> Bool { set(value - 0.05); return true }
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
