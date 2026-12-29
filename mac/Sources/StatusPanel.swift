import AppKit
import SwiftUI

/// 點選單列圖示出現的面板，和 Caterpret 同一個樣子；設定裡選「面板」才用，不然是系統的選單
@MainActor final class StatusPanel: NSPanel {
    static let shared = StatusPanel()
    /// 玻璃四周留給影子，不然會被視窗的方角切到；上面只留和選單列的間隔
    static let margin: CGFloat = 24, gap: CGFloat = 5
    private var watch: [Any] = [], shut = Date.distantPast; private weak var button: NSStatusBarButton?
    private init() {
        super.init(contentRect: CGRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isFloatingPanel = true; level = .popUpMenu; collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]; hidesOnDeactivate = false; isReleasedWhenClosed = false; backgroundColor = .clear; isOpaque = false; hasShadow = false; animationBehavior = .utilityWindow
    }
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { dismiss() }
    func toggle(under b: NSStatusBarButton) {
        guard !isVisible, Date().timeIntervalSince(shut) > 0.25, let w = b.window else { return dismiss() }   // 開著時點圖示：外面的點擊先收掉了，不要又打開
        button = b; let h = NSHostingView(rootView: StatusView(cat: Prefs.face) { [weak self] in self?.dismiss() }); h.sizingOptions = [.intrinsicContentSize]; h.safeAreaRegions = []; contentView = h; let z = h.fittingSize, i = w.convertToScreen(b.convert(b.bounds, to: nil)), v = (w.screen ?? NSScreen.screens[0]).visibleFrame
        setContentSize(z); setFrameTopLeftPoint(CGPoint(x: min(max(i.midX - z.width / 2, v.minX + 8 - Self.margin), v.maxX - z.width - 8 + Self.margin), y: min(i.minY, v.maxY))); makeKeyAndOrderFront(nil); b.highlight(true)
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        watch = [NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in MainActor.assumeIsolated { self?.dismiss() } }, NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak self] e in MainActor.assumeIsolated { if e.window !== self { self?.dismiss() } }; return e }].compactMap { $0 }
    }
    /// 展開最近刪除的：上緣不動，往下長
    fileprivate func fit() { DispatchQueue.main.async { [self] in guard let z = contentView?.fittingSize else { return }; let t = CGPoint(x: frame.minX, y: frame.maxY); setContentSize(z); setFrameTopLeftPoint(t) } }
    func dismiss() { guard isVisible else { return }; watch.forEach(NSEvent.removeMonitor); watch = []; button?.highlight(false); shut = Date(); orderOut(nil); contentView = nil }
}

struct StatusView: View {
    let cat: Cat, away: () -> Void
    @State private var open = false
    @State private var every = false
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                Image(nsImage: Shape.icon(cat, 27)); Text("Stickitty").font(.system(size: 15, weight: .semibold)); Spacer()
                small("gearshape", T("settings")) { SettingsWindow.show() }; small("power", T("quitApp")) { NSApp.terminate(nil) }.keyboardShortcut("q")
            }.padding(.leading, 5)
            VStack(spacing: 2) {
                row(T("new"), "plus", Prefs.key(.new)?.label) { App.shared.new() }
                row(Sheet.hidden ? T("showAll") : T("hideAll"), Sheet.hidden ? "eye" : "eye.slash", Prefs.key(.hide)?.label) { Sheet.hideAll(!Sheet.hidden) }.disabled(Store.shown.isEmpty)
                row(Line.canPutBack ? T("putBack") : T("lineUp"), Line.canPutBack ? "arrow.uturn.backward" : "square.stack.3d.down.right", Prefs.key(.line)?.label) { Line.tidy() }.disabled(Store.shown.isEmpty)
                let l = Store.shown; StatusRow(title: T("find"), symbol: "magnifyingglass", hint: l.isEmpty ? nil : T("sheets", l.count), tint: cat.tint, turn: l.isEmpty ? nil : every) { every.toggle(); StatusPanel.shared.fit() }.disabled(l.isEmpty)
                if every { ScrollView { VStack(spacing: 2) { ForEach(l, id: \.id) { n in let t = Rules.sum(n.text); StatusRow(title: t.title.isEmpty ? T("blank") : t.title, pic: Shape.icon(n.cat, 20), hint: t.left > 0 ? "\(t.left)" : nil, tint: cat.tint) { away(); Sheet.find(n) } } } }.frame(height: min(264, CGFloat(l.count) * 34)) }
            }
            Divider().padding(.horizontal, 7)
            VStack(spacing: 2) {
                let b = Store.bin
                StatusRow(title: T("bin"), symbol: "arrow.counterclockwise", hint: b.isEmpty ? nil : T("sheets", b.count), tint: cat.tint, turn: b.isEmpty ? nil : open) { open.toggle(); StatusPanel.shared.fit() }.disabled(b.isEmpty)
                if open {
                    ForEach(b.prefix(8), id: \.id) { n in StatusRow(title: Rules.sum(n.text).title, pic: Shape.icon(n.cat, 20), hint: n.gone!.formatted(.dateTime.month(.defaultDigits).day()), tint: cat.tint) { away(); Sheet.rescue(n) } }
                    StatusRow(title: T("empty"), symbol: "trash", tint: cat.tint) { away(); App.shared.clear() }
                }
            }
        }
        .font(.system(size: 13)).padding(12).frame(width: 268).fixedSize(horizontal: false, vertical: true).glassEffect(.regular, in: .rect(cornerRadius: 16, style: .continuous))
        .padding([.horizontal, .bottom], StatusPanel.margin).padding(.top, StatusPanel.gap)
    }
    private func row(_ t: String, _ s: String, _ k: String?, _ f: @escaping () -> Void) -> some View { StatusRow(title: t, symbol: s, hint: k, tint: cat.tint) { away(); f() } }
    private func small(_ s: String, _ t: String, _ f: @escaping () -> Void) -> some View { Button { away(); f() } label: { Image(systemName: s).frame(width: 26, height: 26).contentShape(.rect) }.buttonStyle(.plain).foregroundStyle(.secondary).help(t).accessibilityLabel(t) }
}
/// 一列：圖示、名字、快速鍵；滑過去有底色
private struct StatusRow: View {
    let title: String; var symbol: String?, pic: NSImage?, hint: String?; let tint: Color; var turn: Bool?; let act: () -> Void
    @State private var over = false
    @Environment(\.isEnabled) private var on
    var body: some View {
        Button(action: act) {
            HStack(spacing: 8) {
                Group { if let pic { Image(nsImage: pic) } else if let symbol { Image(systemName: symbol).foregroundStyle(tint) } }.frame(width: 20); Text(title).lineLimit(1); Spacer(minLength: 8); if let hint { Text(hint).foregroundStyle(.secondary) }
                if let turn { Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.secondary).rotationEffect(.degrees(turn ? 90 : 0)) }
            }.padding(.horizontal, 7).padding(.vertical, 6).background(over && on ? AnyShapeStyle(.primary.opacity(0.08)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 7)).contentShape(.rect).opacity(on ? 1 : 0.4)
        }.buttonStyle(.plain).onHover { over = $0 }
    }
}
