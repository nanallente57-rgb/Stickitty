import AppKit
import ServiceManagement
import SwiftUI

/// 設定只有一頁：標籤靠右、選項靠左，毛玻璃底
@MainActor enum SettingsWindow {
    private(set) static var w: NSWindow?
    static func show() {
        if w == nil {
            let g = NSVisualEffectView(); g.material = .popover; g.blendingMode = .behindWindow; g.state = .active; let z = fill(g)
            let n = NSWindow(contentRect: CGRect(origin: .zero, size: z), styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
            n.title = T("settingsTitle"); n.titleVisibility = .hidden; n.titlebarAppearsTransparent = true; n.isReleasedWhenClosed = false; n.isRestorable = false; n.isOpaque = false; n.backgroundColor = .clear; n.isMovableByWindowBackground = true
            n.contentView = g; n.setContentSize(z); n.center(); w = n
            NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: n, queue: .main) { _ in MainActor.assumeIsolated { w = nil; NSApp.setActivationPolicy(.accessory) } }
        }
        front()
    }
    /// 換了語言：內容整個重做，上緣不動
    static func speak() {
        guard let w, let g = w.contentView else { return }; g.subviews.forEach { $0.removeFromSuperview() }; let z = fill(g), t = w.frame.maxY
        w.title = T("settingsTitle"); w.setContentSize(z); w.setFrameOrigin(NSPoint(x: w.frame.minX, y: t - w.frame.height))
    }
    private static func fill(_ g: NSView) -> CGSize { let h = NSHostingView(rootView: SettingsView()); h.safeAreaRegions = []; let z = h.fittingSize; h.sizingOptions = []; h.autoresizingMask = [.width, .height]; h.frame = g.bounds; g.addSubview(h); return z }
    private static func front() {
        NSApp.setActivationPolicy(.regular); NSApp.activate(); w?.makeKeyAndOrderFront(nil); w?.orderFrontRegardless()
    }
}

struct SettingsView: View {
    @AppStorage("cat") private var cat = ""
    @AppStorage("font") private var font = ""
    @AppStorage("size") private var size = Rules.normal
    @AppStorage("lineUp") private var lineUp = true
    @AppStorage("panel") private var panel = false
    @AppStorage("lang") private var lang = ""
    @State private var login = SMAppService.mainApp.status == .enabled
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            VStack(spacing: 5) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 76, height: 76)
                Text("Stickitty").font(.system(size: 17, weight: .semibold))
                Text(T("version", Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")).font(.system(size: 11.5)).foregroundStyle(.secondary)
            }.frame(maxWidth: .infinity).padding(.top, 30).padding(.bottom, 6)
            Divider().padding(.bottom, 3)
            line(T("startup")) {
                Toggle(T("login"), isOn: $login).onChange(of: login) { do { if login { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() } } catch { login = SMAppService.mainApp.status == .enabled } }
                Text(T("loginSay")).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            line(T("icon")) { Picker("", selection: $panel) { Text(T("menu")).tag(false); Text(T("panel")).tag(true) }.pickerStyle(.radioGroup).horizontalRadioGroupLayout().labelsHidden().onChange(of: panel) { App.shared.face() } }
            line(T("newCat")) { Picker("", selection: $cat) { Text(T("eachTime")).tag(""); Divider(); ForEach(Cat.allCases, id: \.self) { c in Label { Text(c.name) } icon: { Image(nsImage: Shape.icon(c, 18)) }.tag(c.rawValue) } }.labelsHidden().fixedSize() }
            line(T("words")) {
                HStack(spacing: 10) {
                    Picker("", selection: $font) { ForEach(Face.allCases, id: \.rawValue) { Text($0.name).tag($0.rawValue) } }.labelsHidden().fixedSize().onChange(of: font) { for s in Sheet.all { s.type(Face(rawValue: font) ?? .plain) } }
                    Sizes(cat: Cat(rawValue: cat) ?? Prefs.face, on: size) { z in size = z; for s in Sheet.all { s.type(size: z) } }
                }
                Text(T("wordsSay")).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            line(T("heads")) {
                Toggle(T("snap"), isOn: $lineUp)
                Text(T("snapSay", "⇧")).font(.system(size: 11)).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            line(T("keys")) { ForEach(Act.allCases) { KeyRow(act: $0, tint: Prefs.face.tint) } }
            line("Language") { Picker("", selection: $lang) { Text("System").tag(""); Divider(); ForEach([Lang.en, .tw, .cn, .ja], id: \.rawValue) { Text($0.name).tag($0.rawValue) } }.labelsHidden().fixedSize().onChange(of: lang) { DispatchQueue.main.async { App.shared.speak() } } }
        }.toggleStyle(.checkbox).tint(cat.isEmpty ? Prefs.face.accent : (Cat(rawValue: cat) ?? .orange).accent).padding(.bottom, 28).frame(width: 456).fixedSize()
    }
    private func line(_ s: String, @ViewBuilder _ v: () -> some View) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) { Text(s + (Words.now == .en ? ":" : "：")).frame(width: 136, alignment: .trailing); VStack(alignment: .leading, spacing: 8, content: v); Spacer(minLength: 0) }.font(.system(size: 13))
    }
}
private struct KeyRow: View {
    let act: Act, tint: Color
    @State private var key: Key?
    @State private var on = false
    @State private var taken = false
    @State private var watch: Any?
    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 10) {
                Button { on ? stop() : start() } label: {
                    Text(on ? T("press") : key?.label ?? T("none")).font(.system(size: 12, weight: key == nil || on ? .regular : .medium)).foregroundStyle(on ? AnyShapeStyle(tint) : key == nil ? AnyShapeStyle(.secondary) : AnyShapeStyle(.primary))
                        .frame(width: 122, height: 25).background(.background.opacity(0.85), in: .rect(cornerRadius: 7)).overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(on ? tint : .primary.opacity(0.12)))
                }.buttonStyle(.plain).overlay(alignment: .trailing) { if key != nil, !on { Button { put(nil) } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 11)) }.buttonStyle(.plain).foregroundStyle(.tertiary).padding(.trailing, 7).accessibilityLabel(T("clear")) } }
                Text(act.name)
            }
            if taken { Text(T("taken")).font(.system(size: 11)).foregroundStyle(.orange) }
        }.onAppear { key = Prefs.key(act) }.onDisappear { if on { stop() } }
    }
    private func start() {
        on = true; Hotkeys.shared.pause()
        watch = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { e in
            if e.type == .leftMouseDown { stop(); return e }
            if e.keyCode == 53 { stop(); return nil }; if let k = Key(e) { put(k); stop() } else { NSSound.beep() }; return nil
        }
    }
    private func stop() { on = false; if let watch { NSEvent.removeMonitor(watch) }; watch = nil; taken = Hotkeys.shared.reload().contains(act) }
    private func put(_ k: Key?) { key = k; Prefs.set(act, k); taken = Hotkeys.shared.reload().contains(act) }
}
