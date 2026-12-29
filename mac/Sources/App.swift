import AppKit

@main struct Main { static func main() { let a = NSApplication.shared; a.delegate = App.shared; a.setActivationPolicy(.accessory); a.run() } }

@MainActor final class App: NSObject, NSApplicationDelegate, NSMenuDelegate {
    static let shared = App()
    private var item: NSStatusItem!
    private let menu = NSMenu(), bin = NSMenu(), list = NSMenu()

    func applicationDidFinishLaunching(_ n: Notification) {
        Prefs.setup(); Store.load(); Hotkeys.shared.fire = { [weak self] a in switch a { case .new: self?.new(); case .hide: Sheet.hideAll(!Sheet.hidden); case .line: Line.tidy() } }; Hotkeys.shared.reload()
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength); item.autosaveName = "stickitty"; item.button?.image = Icons.image(.note, 19, bold: 1.8); item.button?.setAccessibilityLabel("Stickitty"); item.button?.toolTip = "Stickitty"
        menu.delegate = self; bin.delegate = self; list.delegate = self; list.autoenablesItems = false; menu.autoenablesItems = false; bin.autoenablesItems = false; face(); NSApp.mainMenu = Self.bar()
        if !Prefs.d.bool(forKey: "met") { Prefs.d.set(true, forKey: "met"); if Store.notes.isEmpty { welcome() } }
        for n in Store.shown { Sheet.show(n) }; Line.restore()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Sheet.gather() } }
        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main) { _ in MainActor.assumeIsolated { Store.sweep(); Store.stray() } }
        #if SELFTEST
        SelfTest.go()
        #endif
    }
    /// 選單列圖示點下去是系統的選單還是面板
    func face() {
        item.menu = Prefs.panel ? nil : menu; guard let b = item.button else { return }; b.target = Prefs.panel ? self : nil; b.action = Prefs.panel ? #selector(tapped) : nil; if Prefs.panel { b.sendAction(on: [.leftMouseDown, .rightMouseDown]) }
    }
    /// 設定裡換了語言：畫面上的字全部換掉
    func speak() { Words.refresh(); NSApp.mainMenu = Self.bar(); for s in Sheet.all { s.view.speak() }; SettingsWindow.speak() }
    @objc func tapped() { Store.sweep(); if let b = item.button { StatusPanel.shared.toggle(under: b) } }
    func applicationWillTerminate(_ n: Notification) { for s in Sheet.all { s.view.page.tidy() }; Store.flush() }
    func applicationSupportsSecureRestorableState(_ a: NSApplication) -> Bool { true }
    /// 已經開著又點一次 App：全部顯示；一張都沒有就新增一張
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows v: Bool) -> Bool { if Store.shown.isEmpty { new() } else { Sheet.hideAll(false) }; return true }

    private func welcome() {
        let n = Note(), v = NSScreen.screens[0]; n.cat = .orange; Prefs.d.set(Cat.orange.rawValue, forKey: "lastCat"); n.w = 262; n.h = 222; n.x = v.visibleFrame.maxX - n.w - 60; n.y = v.frame.maxY - v.visibleFrame.maxY + 60
        n.text = T("hello"); Store.add(n)
    }
    @objc func new() { if Sheet.hidden { Sheet.hideAll(false) }; Sheet.fresh() }

    // MARK: 選單

    #if SELFTEST
    func openMenu() { menuNeedsUpdate(menu) }
    #endif
    func menuNeedsUpdate(_ m: NSMenu) {
        if m === menu { Store.sweep() }
        m.removeAllItems()
        func add(_ s: String, _ f: Selector?, _ k: Key? = nil, on: Bool = true) -> NSMenuItem {
            let x = m.addItem(withTitle: s, action: f, keyEquivalent: k?.letter ?? ""); x.keyEquivalentModifierMask = k?.flags ?? []; x.target = self; x.isEnabled = on; return x
        }
        if m === list { for n in Store.shown { let x = add(n.name, #selector(find)); x.image = Shape.icon(n.cat, 22); x.showIcon(); x.representedObject = n }; return }
        if m === bin {
            for n in Store.bin.prefix(12) { let x = add(n.name, #selector(rescue)); x.image = Shape.icon(n.cat, 22); x.showIcon(); x.representedObject = n; x.toolTip = T("goneAt", n.gone!.formatted(date: .abbreviated, time: .shortened)) }
            m.addItem(.separator()); _ = add(T("empty"), #selector(clear)); return
        }
        m.minimumWidth = 232; _ = add(T("new"), #selector(new), Prefs.key(.new)); m.addItem(.separator())
        let any = !Store.shown.isEmpty; _ = add(Sheet.hidden ? T("showAll") : T("hideAll"), #selector(turn), Prefs.key(.hide), on: any)
        _ = add(Line.canPutBack ? T("putBack") : T("lineUp"), #selector(tidy), Prefs.key(.line), on: any); let every = add(T("find"), nil, on: any); if any { every.submenu = list }
        let b = Store.bin; let x = add(T("bin"), nil, on: !b.isEmpty); if !b.isEmpty { x.submenu = bin }
        m.addItem(.separator()); _ = add(T("settingsMore"), #selector(settings), Key(code: 43, mods: 256)); _ = add(T("quit"), #selector(quit))
    }
    @objc private func tidy() { Line.tidy() }
    @objc private func find(_ i: NSMenuItem) { if let n = i.representedObject as? Note { Sheet.find(n) } }
    @objc private func turn() { Sheet.hideAll(!Sheet.hidden) }
    @objc private func rescue(_ i: NSMenuItem) { if let n = i.representedObject as? Note { Sheet.rescue(n) } }
    @objc func clear() {
        let n = Store.bin, a = NSAlert(); a.messageText = T("emptyAsk", n.count); a.informativeText = T("emptySay", Rules.daysInBin); a.addButton(withTitle: T("emptyYes")).hasDestructiveAction = true; a.addButton(withTitle: T("cancel")); NSApp.activate()
        if a.runModal() == .alertFirstButtonReturn { n.forEach(Store.erase) }
    }
    @objc private func settings() { SettingsWindow.show() }
    @objc private func quit() { NSApp.terminate(nil) }
    @objc private func close() { if let s = NSApp.keyWindow as? Sheet { s.fold() } else { NSApp.keyWindow?.performClose(nil) } }

    /// 平常看不到，但 ⌘C、⌘V、⌘Z 靠它才有作用
    static func bar() -> NSMenu {
        let b = NSMenu(), c = NSEvent.ModifierFlags.command
        func sub(_ t: String, _ l: [(String, Selector, String, NSEvent.ModifierFlags)?]) {
            let i = b.addItem(withTitle: t, action: nil, keyEquivalent: ""), m = NSMenu(title: t); i.submenu = m
            for x in l { if let x { m.addItem(withTitle: x.0, action: x.1, keyEquivalent: x.2).keyEquivalentModifierMask = x.3 } else { m.addItem(.separator()) } }
        }
        sub("Stickitty", [(T("settingsMore"), #selector(settings), ",", c), nil, (T("quitApp"), #selector(NSApplication.terminate), "q", c)])
        sub(T("file"), [(T("new"), #selector(new), "n", c), (T("fold"), #selector(close), "w", c)])
        sub(T("edit"), [(T("undo"), Selector(("undo:")), "z", c), (T("redo"), Selector(("redo:")), "z", [.command, .shift]), nil, (T("cut"), #selector(NSText.cut), "x", c), (T("copy"), #selector(NSText.copy(_:)), "c", c), (T("paste"), #selector(NSText.paste), "v", c), (T("selectAll"), #selector(NSText.selectAll), "a", c), nil, (T("todo"), #selector(Page.toggleList), "l", [.command, .shift]), (T("tick"), #selector(Page.toggleTick), "u", [.command, .shift]), nil, (T("bold"), #selector(Page.toggleBold), "b", c), (T("slant"), #selector(Page.toggleSlant), "i", c), (T("strike"), #selector(Page.toggleStrike), "x", [.command, .shift]), (T("under"), #selector(Page.toggleUnder), "u", c), (T("mark"), #selector(Page.toggleMark), "h", [.command, .shift]), nil, (T("bigger"), #selector(Sheet.bigger), "+", c), (T("bigger"), #selector(Sheet.bigger), "=", c), (T("smaller"), #selector(Sheet.smaller), "-", c), (T("evenly"), #selector(Sheet.evenly), "0", c)])
        return b
    }
}
