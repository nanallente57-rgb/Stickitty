import AppKit
import Carbon.HIToolbox

/// 測試版才有：自己操作自己。STEP=1 做一輪並存檔，STEP=2 重開後核對，STEP=show 擺好給人看
@MainActor enum SelfTest {
    static var bad = 0, n = 0
    static func ok(_ s: String, _ b: Bool, _ more: @autoclosure () -> String = "") { n += 1; if !b { bad += 1 }; print((b ? "✓ " : "✗ ") + s + (b ? "" : "　" + more())) }
    static func same(_ s: String, _ a: String, _ b: String) { ok(s, a == b, "要 \(b.debugDescription) 得 \(a.debugDescription)") }
    static func wait(_ t: Double) async {   // 塞一個空事件，系統才會把前後的動作分開算（真的在用時每次按鍵都是一個事件）
        NSApp.postEvent(NSEvent.otherEvent(with: .applicationDefined, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: 0, context: nil, subtype: 0, data1: 0, data2: 0)!, atStart: false); try? await Task.sleep(nanoseconds: UInt64(t * 1e9)) }
    static func done() { print("\(n - bad)/\(n) 通過"); fflush(stdout); NSApp.terminate(nil) }

    /// 測試的便簽會接走鍵盤，所以等人停手 8 秒才開始；中途有人真的按鍵就馬上結束，把鍵盤還回去
    static var mine = false
    static var leave: () -> Void = {}
    static func quiet() async {
        for i in 0... { if CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) > 8 { break }; if i == 240 { print("✗ 一直有人在打字，這次不測"); fflush(stdout); exit(3) }; await wait(0.25) }
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { e in if !mine { leave(); print("✗ 有人在打字，測試停在這裡"); fflush(stdout); exit(3) }; return e }
    }
    static func key(_ w: NSWindow, _ c: UInt16, _ s: String, _ f: NSEvent.ModifierFlags = []) {
        mine = true; defer { mine = false }
        if f.contains(.command) {   // 讓系統自己換算字元，才和真的按鍵一樣
            for d in [true, false] { let g = CGEvent(keyboardEventSource: nil, virtualKey: c, keyDown: d)!; g.flags = CGEventFlags(rawValue: UInt64(f.rawValue)); NSApp.sendEvent(NSEvent(cgEvent: g)!) }; return
        }
        for t in [NSEvent.EventType.keyDown, .keyUp] { NSApp.sendEvent(NSEvent.keyEvent(with: t, location: .zero, modifierFlags: f, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, characters: s, charactersIgnoringModifiers: s, isARepeat: false, keyCode: c)!) }
    }
    /// 從 a 拖到 b（視窗裡的位置）；一樣就是點一下
    static func drag(_ w: NSWindow, _ a: NSPoint, by d: CGPoint = .zero, _ f: NSEvent.ModifierFlags = []) {
        let o = w.convertPoint(toScreen: a); Sheet.mouse = { o }
        func e(_ t: NSEvent.EventType) -> NSEvent { NSEvent.mouseEvent(with: t, location: a, modifierFlags: f, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }
        if d != .zero { for _ in 0..<2 { NSApp.postEvent(e(.leftMouseDragged), atStart: false) } }; NSApp.postEvent(e(.leftMouseUp), atStart: false)
        let down = e(.leftMouseDown); Sheet.mouse = { CGPoint(x: o.x + d.x, y: o.y + d.y) }; w.sendEvent(down); Sheet.mouse = { NSEvent.mouseLocation }
    }
    static func ring(_ p: Page, line: Int) -> NSPoint { p.convert(NSPoint(x: Page.inset.width + 7, y: Page.inset.height + (CGFloat(line) + 0.5) * p.row), to: nil) }

    static func go() { setvbuf(stdout, nil, _IOLBF, 0); let s = ProcessInfo.processInfo.environment["STEP"] ?? ""; Task { await wait(0.6); if s == "look" { Pictures.look(); return done() }; if s == "film" { await Pictures.film(); return done() }; if s == "heavy" { await heavy(); return done() }; await quiet(); if s == "1" { await one() } else if s == "2" { await two() } else if s == "show" { show() } else if s == "ime" { await ime() } } }

    static func one() async {
        for x in Sheet.all { x.discard() }; Toast.hide(); for x in Store.notes { Store.erase(x) }; NSApp.deactivate(); await wait(0.5); let quiet = !NSApp.isActive, front = NSWorkspace.shared.frontmostApplication?.localizedName ?? ""
        let a = Sheet.fresh(), p = a.view.page; await wait(0.2)
        let lost = NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: a, queue: nil) { _ in print("鍵盤被別的視窗拿走，重來"); fflush(stdout); exit(4) }; if !a.isKeyWindow { print("鍵盤被別的視窗拿走，重來"); fflush(stdout); exit(4) }
        ok("新增後馬上可以打字", a.isKeyWindow && a.firstResponder === p); ok("沒有把 App 叫到前景", !quiet || NSWorkspace.shared.frontmostApplication?.localizedName == front, "\(front) → \(NSWorkspace.shared.frontmostApplication?.localizedName ?? "")，isActive \(NSApp.isActive)"); if !quiet { print("（測試 App 一開始就在前景，這項沒測到）") }
        if ProcessInfo.processInfo.environment["UNDO"] != nil {
            func ins(_ x: String) { p.insertText(x, replacementRange: NSRange(location: NSNotFound, length: 0)) }
            let u = p.undoManager!; func say(_ x: String) { print(x, p.string.debugDescription, "level", u.groupingLevel, "undo", u.canUndo, "redo", u.canRedo, "byEvent", u.groupsByEvent) }
            if ProcessInfo.processInfo.environment["UNDO"] == "ime" { p.setMarkedText("ㄓ", selectedRange: NSRange(location: 1, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0)); say("mark"); await wait(0.1) }
            ins("這"); say("a"); await wait(0.1); ins("週"); say("b"); await wait(0.1); key(a, 36, "\r"); say("ret"); await wait(0.1); ins("甲"); say("c"); await wait(0.1); p.toggleList(nil); say("list"); await wait(0.1); p.toggleTick(nil); say("tick"); await wait(0.1)
            for _ in 0..<7 { u.undo(); say("undo"); await wait(0.05) }; for _ in 0..<7 { u.redo(); say("redo"); await wait(0.05) }; return done()
        }
        // 注音：先是還沒選好的字，再選字
        p.setMarkedText("ㄓㄜˋ", selectedRange: NSRange(location: 3, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0)); ok("組字中有底線", p.hasMarkedText())
        p.setMarkedText("這週", selectedRange: NSRange(location: 2, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0)); p.insertText("這週", replacementRange: NSRange(location: NSNotFound, length: 0)); await wait(0.03); same("組字後的內容", p.string, "這週"); ok("組完了", !p.hasMarkedText())
        key(a, 36, "\r"); await wait(0.03); key(a, 37, "L", [.command, .shift]); await wait(0.03); same("⇧⌘L 變待辦", p.string, "這週\n☐")
        p.setMarkedText("ㄏㄨㄟˊ", selectedRange: NSRange(location: 4, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0)); await wait(0.03); same("待辦裡組字", p.string, "這週\n☐ㄏㄨㄟˊ"); p.insertText("回信給阿姨", replacementRange: NSRange(location: NSNotFound, length: 0)); await wait(0.03); same("待辦裡選字", p.string, "這週\n☐回信給阿姨")
        key(a, 36, "\r"); p.insertText("買咖啡豆", replacementRange: NSRange(location: NSNotFound, length: 0)); await wait(0.03); key(a, 36, "\r"); await wait(0.03); same("Return 接下一項", p.string, "這週\n☐回信給阿姨\n☐買咖啡豆\n☐")
        key(a, 36, "\r"); await wait(0.03); same("空的一項再按就離開", p.string, "這週\n☐回信給阿姨\n☐買咖啡豆\n"); p.insertText("普通的字", replacementRange: NSRange(location: NSNotFound, length: 0))
        await wait(0.2); drag(a, ring(p, line: 1)); await wait(0.03); same("點圓圈打勾", p.string, "這週\n☑回信給阿姨\n☐買咖啡豆\n普通的字")
        let st = p.textStorage!; ok("做完的畫掉", st.attribute(.strikethroughStyle, at: 5, effectiveRange: nil) != nil && st.attribute(.strikethroughStyle, at: 12, effectiveRange: nil) == nil); ok("標題比較大", (st.attribute(.font, at: 0, effectiveRange: nil) as? NSFont)?.pointSize == 16)
        key(a, 6, "z", .command); await wait(0.03); same("⌘Z 復原打勾", p.string, "這週\n☐回信給阿姨\n☐買咖啡豆\n普通的字"); key(a, 6, "Z", [.command, .shift]); await wait(0.03); same("⇧⌘Z 重做", p.string, "這週\n☑回信給阿姨\n☐買咖啡豆\n普通的字")
        for _ in 0..<30 { key(a, 6, "z", .command); await wait(0.01) }; await wait(0.03); same("一路復原到空的", p.string, ""); for _ in 0..<30 { key(a, 6, "Z", [.command, .shift]); await wait(0.01) }; await wait(0.03); same("一路重做回來", p.string, "這週\n☑回信給阿姨\n☐買咖啡豆\n普通的字")
        // 游標不停在圓圈前面
        p.setSelectedRange(NSRange(location: 4, length: 0)); p.moveLeft(nil); ok("往左走過圓圈到上一行", p.selectedRange().location == 2, "\(p.selectedRange())"); p.moveRight(nil); ok("往右走過圓圈", p.selectedRange().location == 4, "\(p.selectedRange())")
        p.setSelectedRange(NSRange(location: 4, length: 0)); key(a, 51, "\u{7f}"); await wait(0.03); same("退格拿掉圓圈", p.string, "這週\n回信給阿姨\n☐買咖啡豆\n普通的字"); key(a, 6, "z", .command); await wait(0.03); same("復原退格", p.string, "這週\n☑回信給阿姨\n☐買咖啡豆\n普通的字")
        p.setSelectedRange(NSRange(location: (p.string as NSString).length, length: 0)); p.insertText("\n- [ ] 貼一\n- [x] 貼二", replacementRange: NSRange(location: NSNotFound, length: 0)); await wait(0.03); same("貼上 Markdown 待辦", p.string, "這週\n☑回信給阿姨\n☐買咖啡豆\n普通的字\n☐貼一\n☑貼二")
        NotificationCenter.default.removeObserver(lost)
        // 拖、拉大小、收起、打開
        let f = a.frame; drag(a, NSPoint(x: 120, y: f.height - 24), by: CGPoint(x: -40, y: -30)); ok("拖著走", a.frame.origin == CGPoint(x: f.minX - 40, y: f.minY - 30) && a.frame.size == f.size, "\(f) → \(a.frame)"); ok("拖的時候不收起來", !a.note.folded)
        var g = a.frame; drag(a, NSPoint(x: g.width - 3, y: 3), by: CGPoint(x: 50, y: -40)); ok("拉右下角變大", a.frame.width == g.width + 50 && a.frame.height == g.height + 40 && a.frame.maxY == g.maxY, "\(g) → \(a.frame)")
        g = a.frame; drag(a, NSPoint(x: 2, y: 90), by: CGPoint(x: 900, y: 0)); ok("不會小過最小", a.frame.width == Sheet.least.width && a.frame.maxX == g.maxX); drag(a, NSPoint(x: 2, y: 90), by: CGPoint(x: -100, y: 0)); g = a.frame
        drag(a, NSPoint(x: 22, y: g.height - 24)); ok("點貓頭收起來", a.note.folded && a.frame.size == Shape.headSize && a.frame.origin.x == g.minX && a.frame.maxY == g.maxY, "\(a.frame)"); ok("收起來後不佔鍵盤", !a.isKeyWindow)
        a.view.hover(true); await wait(0.1); a.view.hover(false); drag(a, NSPoint(x: 20, y: 20)); ok("再點打開，大小位置一樣", a.frame == g, "\(g) → \(a.frame)")
        a.fold(); let v = a.screen!.visibleFrame; a.setFrameOrigin(NSPoint(x: v.maxX - 50, y: v.minY + 5)); a.keep(); let head = a.frame; a.fold(); ok("在角落打開不會跑出螢幕", v.contains(a.frame), "\(a.frame)"); a.fold(); ok("沒搬動就收回原位", a.frame == head, "\(head) → \(a.frame)"); a.fold(); a.setFrameOrigin(g.origin); a.keep()
        // 滑鼠停在上面，連續收起、打開：右上角的按鈕要回得來
        do {
            func tools() -> Bool { a.view.subviews.compactMap { $0 as? Tool }.allSatisfy { $0.alphaValue == 1 && !$0.isHidden } && a.view.subviews.compactMap { $0 as? NSTextField }.allSatisfy { $0.alphaValue == 0 } }
            func moved() { a.view.mouseMoved(with: NSEvent.mouseEvent(with: .mouseMoved, location: NSPoint(x: 24, y: a.frame.height - 24), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: a.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0)!) }
            let head = CGPoint(x: a.frame.minX + 24, y: a.frame.maxY - 24); a.orderFrontRegardless(); Sheet.mouse = { head }; a.view.hover(true); await wait(0.25); ok("滑過去按鈕出來", tools())
            for _ in 0..<6 { a.fold(); await wait(0.03) }; await wait(0.4); ok("快速收合後按鈕還在", !a.note.folded && tools())
            var lost = 0; for i in 0..<25 { a.fold(); a.fold(); moved(); if i % 2 == 0 { a.orderOut(nil); await wait(0.07); a.orderFrontRegardless() } else { await wait(0.07) }; await wait(0.15); if !tools() { lost += 1 } }   // 一半的次數讓系統這時找不到視窗，像電腦很忙的時候
            ok("收合後滑鼠一動按鈕就在，電腦忙也一樣", lost == 0, "25 次有 \(lost) 次不見")
            // 貓頭按鈕：多一張空白的，依序放在右、下、左；螢幕邊放不下的跳過
            let home = a.frame, room = a.screen!.visibleFrame, others = Sheet.all.filter { $0 !== a && $0.isVisible }; others.forEach { $0.orderOut(nil) }; Sheet.mouse = { CGPoint(x: room.minX + 5, y: room.minY + 5) }; func plus() async -> Sheet { a.view.subviews.compactMap { $0 as? Tool }.first { $0.toolTip == T("another") }?.performClick(nil); await wait(0.1); return Sheet.all.last! }
            func side(_ b: Sheet) -> String { let f = a.frame, g = b.frame; return b === a ? "沒有" : g.maxY == f.maxY && g.minX == f.maxX + 12 ? "右" : g.minX == f.minX && g.maxY == f.minY - 12 ? "下" : g.maxY == f.maxY && g.maxX == f.minX - 12 ? "左" : "\(g)" }
            for (x, want) in [(room.midX - home.width / 2, "右下左"), (room.maxX - home.width - 8, "下左"), (room.minX + 8, "右下")] {
                a.setFrameOrigin(NSPoint(x: x, y: room.maxY - home.height - 8)); var got = "", made: [Sheet] = []; for _ in want { let b = await plus(); got += side(b); if b !== a { made.append(b) } }
                ok("貓頭按鈕多一張，依序放在\(want)", got == want && made.allSatisfy { $0.note.empty && !$0.note.folded } && made.last?.isKeyWindow == true && !a.note.folded, "\(got) \(a.frame) \(room)"); made.forEach { $0.discard() }
            }
            others.forEach { $0.orderFrontRegardless() }; Sheet.mouse = { head }
            a.setFrame(home, display: true); a.keep(); a.write(); await wait(0.1); a.view.hover(true)
            Sheet.mouse = { CGPoint(x: head.x - 300, y: head.y) }; a.fold(); a.fold(); await wait(0.4); ok("滑鼠不在上面就只有件數", !tools()); a.view.hover(false); Sheet.mouse = { NSEvent.mouseLocation }
        }
        // 表情：每隻貓固定一種，滑鼠移上去才看得到
        do { await wait(0.4); a.view.hover(false); let was = a.view.mood;   // 先等剛剛收合的那一下眨眼過去
            a.view.hover(true); let on = a.view.mood; a.view.hover(false); ok("滑鼠移上去是這隻貓的表情，移開變回來", was == .plain && on == a.note.cat.mood && a.view.mood == .plain && Set(Cat.allCases.map(\.mood)).count == 6, "\(was) \(on)") }
        // 花斑要照耳朵的形狀剪。畫在視窗上才會跑出去，用 PDF 畫一次也看得出來
        do {
            func spill(_ cat: Cat, _ paint: (CGContext) -> Void) -> Int {
                let d = NSMutableData(); var b = CGRect(x: 0, y: 0, width: 180, height: 44); let c = CGContext(consumer: CGDataConsumer(data: d)!, mediaBox: &b, nil)!; c.beginPDFPage(nil); c.translateBy(x: 6, y: 4); paint(c); c.endPDFPage(); c.closePDF()
                let z = CGContext(data: nil, width: 360, height: 88, bitsPerComponent: 8, bytesPerRow: 1440, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!; z.scaleBy(x: 2, y: 2); z.drawPDFPage(CGPDFDocument(CGDataProvider(data: d)!)!.page(at: 1)!)
                let q = z.data!.assumingMemoryBound(to: UInt8.self); var n = 0; for y in 0..<88 { for x in 0..<360 where (y < 20 || x < 10) && q[y * 1440 + x * 4 + 3] > 0 { n += 1 } }; return n
            }
            let out = Cat.allCases.map { cat in spill(cat) { Shape.long($0, cat, 170) } }; ok("長長貓的花斑沒有跑到耳朵外面", out.allSatisfy { $0 == 0 }, "\(out)")
        }
        // 透明度：抓著尾巴拉長、縮短，點在遠處尾巴會過去
        do {
            var got: [Double] = []; let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 150, height: 31), styleMask: .borderless, backing: .buffered, defer: false); w.isReleasedWhenClosed = false; let v = LongCat(1, .orange) { got.append(($0 * 100).rounded() / 100) }; w.contentView = v
            func tap(_ x: CGFloat, to y: CGFloat?) { func e(_ t: NSEvent.EventType, _ x: CGFloat) -> NSEvent { NSEvent.mouseEvent(with: t, location: NSPoint(x: x, y: 11), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }; if let y { NSApp.postEvent(e(.leftMouseDragged, y), atStart: false) }; NSApp.postEvent(e(.leftMouseUp, y ?? x), atStart: false); v.mouseDown(with: e(.leftMouseDown, x)) }
            tap(140, to: nil); ok("按著尾巴不拉，長度不變", got.isEmpty, "\(got)"); tap(140, to: 85); ok("拉到一半", got == [0.5], "\(got)"); tap(88, to: -80); ok("縮到最短是普通的貓", got.last == 0.2, "\(got)"); tap(108, to: nil); ok("點遠一點，尾巴過去", got.last == 0.7, "\(got)"); tap(108, to: 400); ok("拉到最長是全部", got.last == 1, "\(got)")
        }
        // 語言
        ok("照系統猜語言", ["zh-Hant-TW", "zh-HK", "zh-Hans-CN", "zh-Hans-HK", "ja-JP", "en-GB", "fr-FR"].map { Lang.of($0) } == [.tw, .tw, .cn, .cn, .ja, .en, .en]); let was = Prefs.d.string(forKey: "lang")
        for (l, w) in [(Lang.en, "New Note"), (.ja, "新しいふせん"), (.cn, "新建便签"), (.tw, "新增便簽")] { Prefs.d.set(l.rawValue, forKey: "lang"); App.shared.speak(); ok("換成 \(l.name)", T("new") == w && NSApp.mainMenu!.items[1].submenu!.items[0].title == w && a.view.subviews.compactMap { ($0 as? Tool)?.toolTip }.contains(T("another"))) }
        Prefs.d.set(was, forKey: "lang"); App.shared.speak()
        ok("還有幾件", [Words.left(2, 1), Words.left(0, 3), Words.left(0, 0)] == [T("left", 2), T("allDone"), ""] && T("left", 2).contains("2"))
        // 選單列圖示：選單和面板換著用
        Prefs.d.set(true, forKey: "panel"); App.shared.face(); App.shared.tapped(); await wait(0.2); let sp = StatusPanel.shared; ok("點圖示打開面板", sp.isVisible && sp.frame.height > 150, "\(sp.frame)"); App.shared.tapped(); ok("再點收起來", !sp.isVisible)
        Prefs.d.set(false, forKey: "panel"); App.shared.face(); a.makeKey(); await wait(0.05)
        // 換貓、換紙、透明度、浮不浮
        a.wear(.siamese); a.paper(.fur); a.paper(lines: true); a.fade(0.6); a.toggleTop(); ok("不浮在上面", a.level == .normal)
        await looks(); await lines(); await flicks(); await pictures()
        // 好幾張
        let b = Sheet.fresh(), c = Sheet.fresh(); ok("新的一張不會蓋在一起", b.frame.origin != c.frame.origin); ok("新的跟著上次的紙、換一隻貓", b.note.look == .fur && b.note.lines && b.note.cat != c.note.cat); b.view.page.insertText("第二張\n第二行", replacementRange: NSRange(location: NSNotFound, length: 0)); b.fold()
        c.discard(); ok("空白的直接丟", Store.bin.isEmpty && Store.shown.count == 2); let d = Sheet.fresh(); d.view.page.insertText("要丟掉的", replacementRange: NSRange(location: NSNotFound, length: 0)); let dn = d.note; d.discard(); ok("有字的進最近刪除", Store.bin.count == 1 && Toast.window != nil); await wait(0.3); Sheet.rescue(dn); Toast.hide(); ok("救回來", Store.bin.isEmpty && Sheet.of(dn) != nil && Sheet.of(dn)!.view.page.string == "要丟掉的"); Sheet.of(dn)!.discard(); Toast.hide()
        Sheet.hideAll(true); ok("全部隱藏", Sheet.all.allSatisfy { !$0.isVisible }); Sheet.hideAll(false); ok("全部顯示", Sheet.all.allSatisfy { $0.isVisible })
        Line.tidy(); a.fold(); await clean(); a.write(); a.view.page.setSelectedRange(NSRange(location: 0, length: 2)); a.view.page.wear(.mark(2)); a.type(.round, size: 16); a.view.page.setSelectedRange(NSRange(location: 2, length: 0)); a.view.page.insertText("！", replacementRange: NSRange(location: NSNotFound, length: 0)); a.view.page.cancelOperation(nil); ok("Esc 還鍵盤", !a.isKeyWindow && a.isVisible)
        done()   // 剛打的字還沒到 0.4 秒就結束，也要存到
    }
    // MARK: 字的樣子
    static func runs(_ s: Sheet) -> String { s.note.styles.map { "\($0.at) \($0.len) \($0.look)" }.joined(separator: ";") }
    static func looks() async {
        let a = Sheet.fresh(), p = a.view.page; await wait(0.15); func type(_ s: String) async { p.insertText(s, replacementRange: NSRange(location: NSNotFound, length: 0)); await wait(0.03) }; func pick(_ i: Int, _ n: Int) { p.setSelectedRange(NSRange(location: i, length: n)) }
        await type("買貓罐頭"); pick(1, 1); p.wear(.mark(1)); await wait(0.03); same("塗螢光筆", runs(a), "1 1 mark-yellow"); key(a, 11, "b", .command); await wait(0.03); same("⌘B 變粗", runs(a), "1 1 bold mark-yellow"); let bold = p.textStorage!.attribute(.font, at: 1, effectiveRange: nil) as? NSFont; ok("字真的變粗", bold != p.textStorage!.attribute(.font, at: 2, effectiveRange: nil) as? NSFont)
        key(a, 6, "z", .command); await wait(0.03); same("復原粗體", runs(a), "1 1 mark-yellow"); key(a, 6, "z", .command); await wait(0.03); same("再復原螢光筆，字還在", p.string + runs(a), "買貓罐頭"); key(a, 6, "Z", [.command, .shift]); key(a, 6, "Z", [.command, .shift]); await wait(0.03); same("重做回來", runs(a), "1 1 bold mark-yellow")
        pick(0, 4); key(a, 11, "b", .command); await wait(0.03); same("有粗有不粗，先全部變粗", runs(a), "0 1 bold;1 1 bold mark-yellow;2 2 bold"); key(a, 11, "b", .command); await wait(0.03); same("再按一次全部不粗", runs(a), "1 1 mark-yellow")
        pick(1, 1); p.wear(.mark(1)); await wait(0.03); same("同一枝再塗一次就擦掉", runs(a), ""); p.wear(.mark(3)); p.wear(.under(2)); await wait(0.03); same("換顏色、加底線", runs(a), "1 1 mark-green line-orange"); key(a, 32, "u", .command); await wait(0.03); same("⌘U 拿掉底線", runs(a), "1 1 mark-green")
        pick(2, 0); await type("咪"); same("接著打是同一種樣子", p.string + runs(a), "買貓咪罐頭1 2 mark-green"); pick(5, 0); await type("！"); same("別的地方不受影響", runs(a), "1 2 mark-green")
        key(a, 37, "L", [.command, .shift]); await wait(0.03); same("變待辦，樣子跟著字走", p.string + runs(a), "☐買貓咪罐頭！2 2 mark-green"); key(a, 6, "z", .command); await wait(0.03); same("復原待辦，樣子也對", p.string + runs(a), "買貓咪罐頭！1 2 mark-green")
        pick(0, 3); key(a, 51, "\u{7f}"); await wait(0.03); same("刪掉一段", p.string + runs(a), "罐頭！"); key(a, 6, "z", .command); await wait(0.03); same("復原刪除，樣子也回來", p.string + runs(a), "買貓咪罐頭！1 2 mark-green")
        pick(6, 0); key(a, 34, "i", .command); await type("斜"); same("沒選字：從下一個字開始", runs(a), "1 2 mark-green;6 1 italic"); key(a, 36, "\r"); await type("下一行"); same("換行就回到平常", runs(a), "1 2 mark-green;6 1 italic")
        p.wear(.mark(4)); p.setMarkedText("ㄇㄠ", selectedRange: NSRange(location: 2, length: 0), replacementRange: NSRange(location: NSNotFound, length: 0)); p.insertText("貓", replacementRange: NSRange(location: NSNotFound, length: 0)); await wait(0.03); same("輸入法打的字也有", runs(a), "1 2 mark-green;6 1 italic;11 1 mark-blue"); ok("存檔照樣讀得回來", { let e = JSONEncoder(), d = JSONDecoder(); return (try? d.decode(Note.self, from: e.encode(a.note)))?.styles == a.note.styles }())
        // 選字後跳出來的筆
        func press(_ q: NSPoint, _ n: Int) { func e(_ t: NSEvent.EventType) -> NSEvent { NSEvent.mouseEvent(with: t, location: q, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: a.windowNumber, context: nil, eventNumber: 0, clickCount: n, pressure: 1)! }; NSApp.postEvent(e(.leftMouseUp), atStart: false); p.mouseDown(with: e(.leftMouseDown)) }
        let at = p.convert(NSPoint(x: Page.inset.width + 20, y: Page.inset.height + p.row / 2), to: nil); press(at, 3); await wait(0.05); ok("用滑鼠選好字，筆就出來", Pens.w != nil && p.selectedRange().length > 3, "\(p.selectedRange())")
        if let w = Pens.w { let n = w.contentView!.subviews.compactMap { $0 as? Pens.Nib }; ok("筆在便簽外面也不佔鍵盤", n.count == 11 && a.isKeyWindow && !w.isKeyWindow); n[8].performClick(nil); await wait(0.05); ok("點一枝就畫上", p.worn & 224 != 0 && n[8].state == .on && n[7].state == .off, "\(p.worn)"); ok("畫完還選著，筆還在", Pens.w != nil && p.selectedRange().length > 3); press(at, 1); await wait(0.05); ok("點別的地方就收掉", Pens.w == nil) }
        let m = p.menu(for: NSEvent.mouseEvent(with: .rightMouseDown, location: at, modifierFlags: [], timestamp: 0, windowNumber: a.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!); ok("右鍵選單沒有換字體那幾項", m?.items.isEmpty == false && !m!.items.contains { $0.submenu?.items.contains { $0.action == #selector(NSFontManager.orderFrontFontPanel(_:)) } == true })
        // 大小、字體
        key(a, 24, "=", .command); await wait(0.03); ok("⌘+ 放大", a.note.size == 16 && p.row == 29 && (p.textStorage!.attribute(.font, at: 8, effectiveRange: nil) as? NSFont)?.pointSize == 16, "\(a.note.size)"); key(a, 27, "-", .command); key(a, 27, "-", .command); await wait(0.03); ok("⌘- 縮小", a.note.size == 12); key(a, 29, "0", .command); await wait(0.03); ok("⌘0 回到原本", a.note.size == 14 && p.row == 26)
        for f in Face.allCases { a.type(f) }; ok("換字體", a.note.font == "doll" && (p.textStorage!.attribute(.font, at: 8, effectiveRange: nil) as? NSFont)?.fontName.hasPrefix("DFWaWa") == true, "\(p.textStorage!.attribute(.font, at: 8, effectiveRange: nil) ?? "")"); ok("換字體不動樣子", runs(a).hasPrefix("0 1 line-"), runs(a)); a.discard(); Store.erase(a.note); Toast.hide()
    }

    // MARK: 貓頭排隊
    static func lines() async {
        let v = Sheet.room(.zero), o = CGPoint(x: (v.minX + 200).rounded(), y: (v.minY + 120).rounded()), had = Sheet.all.map { ($0, $0.spot) }
        var c: [Sheet] = []; for i in 0..<4 { let n = Note(); n.cat = Cat.allCases[i]; n.text = "隊 \(i)"; n.folded = true; n.x = o.x + CGFloat(i) * 150; n.y = o.y; n.made = Date().addingTimeInterval(Double(i)); Store.add(n); c.append(Sheet.show(n)) }; await wait(0.1)
        let grab = NSPoint(x: 22, y: 18), dx = Rules.across, dy = Rules.down
        /// 由上而下、由左而右：是哪幾隻、在哪一格
        func say(_ l: Line?) -> String { guard let l else { return "-" }; return Rules.order(l.cells).map { "\(l.cats[$0].note.text.last!)@\(l.cells[$0].c),\(l.cells[$0].r)" }.joined(separator: " ") }
        func at(_ s: Sheet, _ x: Double, _ y: Double) -> Bool { abs(s.spot.x - x) < 0.6 && abs(s.spot.y - y) < 0.6 }; func go(_ s: Sheet, to p: CGPoint, _ f: NSEvent.ModifierFlags = []) async { let a = s.spot; drag(s, grab, by: CGPoint(x: p.x - a.x, y: a.y - p.y), f); await wait(0.6) }
        await go(c[1], to: CGPoint(x: o.x + dx + 9, y: o.y - 7)); ok("拖到旁邊就吸過去", say(c[0].line) == "0@0,0 1@1,0" && at(c[1], o.x + dx, o.y), say(c[0].line) + " \(c[1].spot)")
        await go(c[2], to: CGPoint(x: o.x + dx - 8, y: o.y + dy + 8)); ok("一排的下面也能靠，變成 L", say(c[0].line) == "0@0,0 1@1,0 2@1,1" && at(c[2], o.x + dx, o.y + dy), say(c[0].line))
        await go(c[1], to: CGPoint(x: o.x + dx + 60, y: o.y + 90)); ok("拖一隻，整群一起走", say(c[0].line) == "0@0,0 1@1,0 2@1,1" && at(c[0], o.x + 60, o.y + 90) && at(c[2], o.x + 60 + dx, o.y + 90 + dy), "\(c[0].spot)"); ok("位置有存", c[2].note.x == o.x + 60 + dx && c[2].note.line?.col == 1 && c[2].note.line?.row == 1)
        await go(c[0], to: CGPoint(x: o.x + 66, y: o.y + 94), .shift); ok("按 Shift 拖一點點，還是回到位子上", say(c[0].line) == "0@0,0 1@1,0 2@1,1" && at(c[0], o.x + 60, o.y + 90), say(c[0].line))
        await go(c[0], to: CGPoint(x: o.x + 400, y: o.y + 250), .shift); ok("按 Shift 拖走一隻", c[0].line == nil && c[0].note.line == nil && say(c[1].line) == "1@0,0 2@0,1", say(c[1].line) + " \(c[1].spot)")
        // 兩隻一組靠到兩隻下面：2×2，或往旁邊一格變成 1-2-1
        c[1].asRow(); await wait(0.6); let p = c[1].spot; await go(c[3], to: CGPoint(x: o.x + 400 + dx, y: o.y + 250)); ok("兩組各兩隻", say(c[1].line) == "1@0,0 2@1,0" && say(c[0].line) == "0@0,0 3@1,0", say(c[1].line) + "｜" + say(c[0].line))
        await go(c[0], to: CGPoint(x: p.x + 7, y: p.y + dy - 6)); ok("整組靠到另一組下面，變成 2×2", say(c[1].line) == "1@0,0 2@1,0 0@0,1 3@1,1" && c[0].line === c[1].line && at(c[3], p.x + dx, p.y + dy), say(c[1].line)); ok("只剩一群", Line.all.count == 1)
        await go(c[0], to: CGPoint(x: p.x + 420, y: p.y + 60), .shift); await go(c[3], to: CGPoint(x: p.x + 420 + dx, y: p.y + 60), .shift); await go(c[3], to: CGPoint(x: p.x + dx * 2 + 5, y: p.y + dy + 4)); ok("往旁邊一格就是 1-2-1", say(c[1].line) == "1@0,0 2@1,0 0@1,1 3@2,1" && at(c[3], p.x + dx * 2, p.y + dy), say(c[1].line))
        // 擠進中間：別隻慢慢讓開，近的先動；拉走又合起來
        c[1].asRow(); await wait(0.7); let l = c[1].line!; ok("排成一排", say(l) == "1@0,0 2@1,0 0@2,0 3@3,0", say(l)); let q = c[1].spot
        do {
            let n = Note(); n.text = "隊 4"; n.folded = true; n.x = q.x; n.y = q.y + 160; Store.add(n); let e = Sheet.show(n); await wait(0.1); let k = Carry(e, alone: false); k.to(CGPoint(x: dx * 0.5, y: -157)); await wait(0.05); let early = (c[2].spot.x, c[3].spot.x); await wait(0.6)
            ok("擠到中間，後面的往右讓", at(c[1], q.x, q.y) && at(c[2], q.x + dx * 2, q.y) && at(c[3], q.x + dx * 4, q.y) && at(e, q.x + dx, q.y), "\([c[1], c[2], c[0], c[3], e].map(\.spot))"); ok("是滑過去的，近的先動", early.0 > q.x + dx + 0.5 && early.0 < q.x + dx * 2 - 5 && early.1 - (q.x + dx * 3) < early.0 - (q.x + dx), "\(early.0 - q.x - dx) \(early.1 - q.x - dx * 3)")
            k.to(CGPoint(x: dx * 0.5, y: -60)); await wait(0.7); ok("拉開就合回去", at(c[2], q.x + dx, q.y) && at(c[3], q.x + dx * 3, q.y) && at(e, q.x + dx * 0.5, q.y + 100), "\(e.spot)"); k.to(CGPoint(x: dx * 0.5, y: -157)); k.done(); await wait(0.6); ok("放開就排進去", say(l) == "1@0,0 4@1,0 2@2,0 0@3,0 3@4,0", say(l)); e.discard(); Store.erase(n); Toast.hide(); await wait(0.6); ok("刪掉一隻，後面的補上", say(l) == "1@0,0 2@1,0 0@2,0 3@3,0" && at(c[3], q.x + dx * 3, q.y), say(l))
        }
        // 靠著的時候打開、收起
        let home = c[2].spot; drag(c[2], grab); await wait(0.1); ok("打開放在旁邊，不蓋到別隻", !c[2].note.folded && [c[0], c[1], c[3]].allSatisfy { !$0.frame.intersects(c[2].frame) }, "\(c[2].frame)"); ok("位子留著", say(l) == "1@0,0 2@1,0 0@2,0 3@3,0" && at(c[0], home.x + dx, home.y))
        drag(c[2], NSPoint(x: 120, y: c[2].frame.height - 24), by: CGPoint(x: 90, y: -60)); c[2].fold(); await wait(0.6); ok("搬走再收起來，也回到自己的位子", c[2].note.folded && at(c[2], home.x, home.y) && c[2].note.x == home.x, "\(c[2].spot)")
        c[0].asColumn(); await wait(0.7); ok("改成直的", say(l) == "1@0,0 2@0,1 0@0,2 3@0,3" && at(c[3], l.x, l.y + dy * 3), say(l)); ok("選單有排成一排和離開", { let t = Options.menu(c[0]).items.map(\.title); return t.contains(T("toRow")) && !t.contains(T("toColumn")) && t.contains(T("leaveLine")) }())
        c[2].discard(); Toast.hide(); await wait(0.6); Sheet.rescue(c[2].note); c[2] = Sheet.of(c[2].note)!; ok("救回來的自己一隻", c[2].line == nil && c[2].note.line == nil && say(l) == "1@0,0 0@0,1 3@0,2", say(l)); if !c[2].note.folded { c[2].fold() }; c[2].setFrameOrigin(NSPoint(x: c[2].frame.minX + 300, y: c[2].frame.minY)); c[2].keep()
        c[0].leaveLine(); await wait(0.6); ok("從選單離開", say(l) == "1@0,0 3@0,1" && c[0].line == nil, say(l)); await go(c[3], to: CGPoint(x: o.x + 500, y: o.y + 200), .shift); ok("只剩一隻就不算一群", Line.all.isEmpty && c[1].line == nil && c[1].note.line == nil, "\(Line.all.count)")
        // 試用版存的一排、一列也讀得懂
        ok("舊的寫法讀得進來", { let d = try? JSONDecoder().decode([Note.Seat].self, from: Data(#"[{"id":"a","seat":2,"way":"row","x":1,"y":2},{"id":"a","seat":1,"way":"column","x":1,"y":2},{"id":"a","col":3,"row":-1,"x":1,"y":2}]"#.utf8)); return d?.map { "\($0.col),\($0.row)" } == ["2,0", "0,1", "3,-1"] }())
        // 關掉吸附
        Prefs.d.set(false, forKey: "lineUp"); c[0].put(o); c[0].keep(); await go(c[1], to: CGPoint(x: o.x + dx + 3, y: o.y)); ok("設定關掉就不吸", c[1].line == nil && at(c[1], o.x + dx + 3, o.y)); Prefs.d.removeObject(forKey: "lineUp"); await go(c[1], to: CGPoint(x: o.x + 200, y: o.y + 100))
        // 一鍵收好、放回去
        func shape() -> String { let l = Line.all.first; return "\(Line.all.count) " + (Rules.order(l?.cells ?? [])).map { "\(l!.cells[$0].c),\(l!.cells[$0].r)" }.joined(separator: " ") }; let many = Sheet.all.count
        Prefs.d.removeObject(forKey: "lineShape"); Prefs.d.removeObject(forKey: "lineAt"); c[0].fold(); c[2].fold(); await wait(0.2); let was = Sheet.all.map(\.frame), folds = Sheet.all.map(\.note.folded); Hotkeys.shared.fire(.line); await wait(0.7)
        ok("一鍵全部收好，第一次是一列", shape() == "1 " + (0..<many).map { "0,\($0)" }.joined(separator: " ") && Sheet.all.allSatisfy { $0.note.folded && $0.spot == $0.line!.point($0) }, shape()); ok("都在螢幕裡", Sheet.all.allSatisfy { v.contains(CGRect(origin: $0.spot, size: Shape.headSize)) }); ok("選單變成放回原位", Line.canPutBack)
        Hotkeys.shared.fire(.line); await wait(0.7); ok("再按一次放回去", Sheet.all.map(\.frame) == was && Sheet.all.map(\.note.folded) == folds && Line.all.isEmpty, "\(Sheet.all.map(\.frame)) 要 \(was)")
        Line.tidy(); await wait(0.6); c[3].fold(); await wait(0.1); ok("收好後打開一張，再按是收回去", !Line.canPutBack); Line.tidy(); await wait(0.6); ok("又都收好了", c[3].note.folded && Line.canPutBack); Line.tidy(); await wait(0.6); ok("還是放得回最早的樣子", Sheet.all.map(\.frame) == was)
        Prefs.d.set("row", forKey: "lineAs"); Line.tidy(); await wait(0.6); ok("設定選一排", shape() == "1 " + (0..<many).map { "\($0),0" }.joined(separator: " "), shape()); Line.tidy(); await wait(0.6)
        // 照上次：自己排的樣子記得住
        Prefs.d.removeObject(forKey: "lineAs"); for s in c { if !s.note.folded { s.fold() }; s.line?.drop(s) }; for (i, s) in c.enumerated() { Glide.stop(s); s.put(CGPoint(x: o.x + CGFloat(i) * 150, y: o.y + 200)); s.keep() }; let y = o.y + 200
        await go(c[1], to: CGPoint(x: o.x + dx, y: y)); await go(c[2], to: CGPoint(x: o.x + dx, y: y + dy)); await go(c[3], to: CGPoint(x: o.x + dx * 2, y: y + dy)); let mine = say(c[0].line); for s in c { s.line?.drop(s) }; for (i, s) in c.enumerated() { Glide.stop(s); s.put(CGPoint(x: o.x + CGFloat(i) * 150, y: o.y)); s.keep() }
        Prefs.d.set(c.enumerated().map { "\($1.note.id) \([0, 1, 1, 2][$0]) \([0, 0, 1, 1][$0])" }, forKey: "lineShape"); Line.tidy(); await wait(0.7); let now = say(c[0].line); ok("照上次的樣子，多的接在後面", mine == "0@0,0 1@1,0 2@1,1 3@2,1" && c.enumerated().allSatisfy { c[0].line!.cell($1) == .init(c: [0, 1, 1, 2][$0], r: [0, 0, 1, 1][$0]) } && Line.all.count == 1 && c[0].line!.cats.count == many, mine + "｜" + now); Line.tidy(); await wait(0.6)
        for i in 0..<45 { let n = Note(); n.text = "多 \(i)"; Store.add(n); c.append(Sheet.show(n, front: false)) }; Prefs.d.set("column", forKey: "lineAs"); Line.tidy(); await wait(0.8); ok("太多隻就排成好幾列，都在螢幕裡", Line.all.count == 1 && !Line.all[0].straight(.column) && Set(Sheet.all.map { "\($0.spot)" }).count == Sheet.all.count && Sheet.all.allSatisfy { v.contains(CGRect(origin: $0.spot, size: Shape.headSize)) }, shape())
        for s in c { s.discard(); Store.erase(s.note) }; Toast.hide(); for q in Line.all { for s in q.cats { q.drop(s) } }; await wait(0.5); for (s, p) in had { s.put(p); s.keep() }; ok("都拿掉就沒有了", Line.all.isEmpty); for k in ["lineAt", "lineShape", "lineAs"] { Prefs.d.removeObject(forKey: k) }
    }

    // MARK: 往螢幕邊甩
    static func flicks() async {
        let v = Sheet.room(.zero), o = CGPoint(x: (v.midX - 200).rounded(), y: (v.midY - 60).rounded()), dx = Rules.across, dy = Rules.down, w = Shape.headSize.width, h = Shape.headSize.height
        var c: [Sheet] = []; for i in 0..<4 { let n = Note(); n.cat = Cat.allCases[i]; n.text = "甩 \(i)"; n.folded = true; n.x = o.x + CGFloat(i) * 120; n.y = o.y; n.made = Date().addingTimeInterval(Double(i)); Store.add(n); c.append(Sheet.show(n)) }; await wait(0.1)
        func at(_ s: Sheet, _ x: Double, _ y: Double) -> Bool { abs(s.spot.x - x) < 0.6 && abs(s.spot.y - y) < 0.6 }
        /// 用這個速度拖一小段就放開；pause：放開前停一下。回傳滑的時候有沒有跑出螢幕
        func flick(_ s: Sheet, _ x: Double, _ y: Double, alone: Bool = false, pause: Double = 0) async -> Bool {
            let k = Carry(s, alone: alone), t = Glide.now; while Glide.now - t < 0.07 { let e = Glide.now - t; k.to(CGPoint(x: x * e, y: y * e)); await wait(0.006) }; if pause > 0 { await wait(pause) }; k.done()
            var inside = true; for _ in 0..<60 { await wait(0.02); if !c.allSatisfy({ v.insetBy(dx: -1, dy: -1).contains(CGRect(origin: $0.spot, size: Shape.headSize)) }) { inside = false } }; return inside
        }
        _ = await flick(c[0], 500, 0); ok("慢慢拖就停在放開的地方", c[0].spot.x < o.x + 60, "\(c[0].spot)"); c[0].put(o); c[0].keep(); _ = await flick(c[0], 2500, 0, pause: 0.12); ok("拖得快但停一下才放，也不會滑走", c[0].spot.x < o.x + 260, "\(c[0].spot)"); for s in c where s.line != nil { s.leaveLine() }; await wait(0.5); for (i, s) in c.enumerated() { Glide.stop(s); s.put(CGPoint(x: o.x + CGFloat(i) * 120, y: o.y)); s.keep() }
        var fine = await flick(c[3], 2600, 0); let right = v.maxX - 4 - w; ok("往右甩，滑到右邊", at(c[3], right, o.y) && c[3].note.x == c[3].spot.x, "\(c[3].spot) 要 \(right)"); ok("滑的時候沒有衝出螢幕", fine)
        let k = Carry(c[1], alone: false); k.to(CGPoint(x: -120 + dx + 4, y: 3)); k.done(); await wait(0.5); ok("先排好兩隻", c[0].line != nil && c[0].line === c[1].line)
        fine = await flick(c[0], -2400, 0); ok("一排甩到左邊，變成貼邊的一列", at(c[1], v.minX + 4, o.y - dy / 2) && at(c[0], v.minX + 4, o.y + dy / 2) && c[0].line === c[1].line && c[0].line!.straight(.column) && fine, "\(c[0].spot) \(c[1].spot)")
        fine = await flick(c[2], 2600, 60); ok("甩過去那裡有別隻，就靠在一起", c[2].line != nil && c[2].line === c[3].line && abs(c[2].spot.x - c[3].spot.x) < 0.6 && abs(abs(c[2].spot.y - c[3].spot.y) - dy) < 0.6 && fine, "\(c[2].spot) \(c[3].spot)")
        _ = await flick(c[1], 100, -2400, alone: true); ok("按 Shift 甩，只有那一隻走", c[1].line == nil && abs(c[1].spot.y - v.minY - 4) < 0.6 && c[0].line == nil && at(c[0], v.minX + 4, o.y - dy / 2), "\(c[1].spot) \(c[0].spot)"); _ = await flick(c[1], 0, 2400); ok("往下甩，停在 Dock 上面", abs(c[1].spot.y - (v.maxY - 4 - h)) < 0.6, "\(c[1].spot)")
        fine = await flick(c[2], 0, 2400); ok("一列甩到下面，變成貼邊的一排", c[2].line === c[3].line && c[2].line?.straight(.row) == true && abs(c[2].spot.y - (v.maxY - 4 - h)) < 0.6 && c[2].spot.y == c[3].spot.y && fine, "\(c[2].spot) \(c[3].spot)")
        // 擠的過程：一隻隻來，前面的被往兩邊推，不疊在一起，也不跑出去
        for s in c where s.line != nil { s.leaveLine() }; await wait(0.5); let l = c.map { ObjectIdentifier($0) }; for (i, s) in c.enumerated() { Glide.stop(s); s.put(CGPoint(x: o.x - 200 + dx * CGFloat(i), y: o.y - 60 + (i > 0 ? 200 : 0))); s.keep() }; for i in 1..<4 { let k = Carry(c[i], alone: false); k.to(CGPoint(x: 0, y: -198)); k.done() }; await wait(0.7); let q = c[0].line, y0 = o.y - 60
        ok("先排好四隻", q?.cats.count == 4 && q?.straight(.row) == true && l.count == 4); do {
            let k = Carry(c[1], alone: false), t = Glide.now; while Glide.now - t < 0.07 { k.to(CGPoint(x: 2400 * (Glide.now - t), y: 0)); await wait(0.006) }; k.done(); var near = 9.0, inside = true, turn: [Int] = [], half = false
            for _ in 0..<150 { await wait(0.008); for i in 0..<4 { if !turn.contains(i), abs(c[i].spot.x - right) < 2 { turn.append(i) }; for j in 0..<i { near = min(near, hypot((c[i].spot.x - c[j].spot.x) / dx, (c[i].spot.y - c[j].spot.y) / dy)) }; if !v.contains(CGRect(origin: c[i].spot, size: Shape.headSize)) { inside = false } }; if turn.count == 2, c[3].spot.y > y0 + 10, c[2].spot.y < y0 - 10, abs(c[0].spot.y - y0) < 2, c[0].spot.x < right - 40 { half = true } }
            ok("最前面的先到，後面一隻隻來", turn == [3, 2, 1, 0], "\(turn)"); ok("擠到一半：前面兩隻被推到上下兩邊，後面的還在排隊", half); ok("過程中不疊在一起、不跑出螢幕", near > 0.75 && inside, "\(near) \(inside)"); ok("最後是一列，正中間還是原本那一排的高度", [2, 1, 0, 3].enumerated().allSatisfy { at(c[$1], right, y0 + dy * (CGFloat($0) - 1.5)) }, "\(c.map(\.spot))")
        }
        // 一直往同一邊甩，滿了就折成兩列
        do {
            var many: [Sheet] = []; for i in 0..<Int((v.height - 8) / dy) { let n = Note(); n.text = "滿 \(i)"; n.folded = true; n.x = o.x; n.y = o.y; Store.add(n); let s = Sheet.show(n, front: false); many.append(s); let k = Carry(s, alone: false), t = Glide.now; while Glide.now - t < 0.03 { k.to(CGPoint(x: 2600 * (Glide.now - t), y: 0)); await wait(0.006) }; k.done() }; await wait(1.6); let all = c + many
            ok("滿了就折成兩列，都貼著右邊、都在螢幕裡", c[0].line?.cats.count == all.count && Set(all.map { Int($0.spot.x.rounded()) }) == [Int(right.rounded()), Int((right - dx).rounded())] && Set(all.map { "\($0.spot)" }).count == all.count && all.allSatisfy { v.contains(CGRect(origin: $0.spot, size: Shape.headSize)) }, "\(Line.all.map(\.cats.count)) \(Set(all.map(\.spot.x)))"); for s in many { s.line?.drop(s); s.discard(); Store.erase(s.note) }; Toast.hide()
            for s in c where s.line != nil { s.leaveLine() }; await wait(0.6)
        }
        Prefs.d.set(false, forKey: "lineUp"); c[0].put(o); c[0].keep(); _ = await flick(c[0], 2600, 0); ok("設定關掉就不會滑走", c[0].spot.x < o.x + 260); Prefs.d.removeObject(forKey: "lineUp")
        for s in c { s.discard(); Store.erase(s.note) }; Toast.hide(); for k in ["lineAt", "lineShape"] { Prefs.d.removeObject(forKey: k) }
    }

    // MARK: 點哪一行就寫哪一行、圖片
    static func pictures() async {
        let a = Sheet.fresh(), p = a.view.page; a.note.look = .card; a.note.lines = true; a.view.dress(); await wait(0.15); func type(_ s: String) async { p.insertText(s, replacementRange: NSRange(location: NSNotFound, length: 0)); await wait(0.03) }
        func press(line: Int, _ x: CGFloat = 60) async { let q = p.convert(NSPoint(x: x, y: Page.inset.height + (CGFloat(line) + 0.5) * p.row), to: nil); func e(_ t: NSEvent.EventType) -> NSEvent { NSEvent.mouseEvent(with: t, location: q, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: a.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)! }; NSApp.postEvent(e(.leftMouseUp), atStart: false); p.mouseDown(with: e(.leftMouseDown)); await wait(0.05) }
        await type("買菜"); await press(line: 3); ok("點第四行，游標就在第四行", p.string == "買菜\n\n\n" && p.selectedRange().location == 5, "\(p.string.debugDescription) \(p.selectedRange())"); await press(line: 5); ok("改點第六行", p.string == "買菜\n\n\n\n\n", p.string.debugDescription); await press(line: 0); ok("沒寫字就走，空行收掉", p.string == "買菜" && p.selectedRange().location <= 2, p.string.debugDescription)
        await press(line: 2); await type("煮飯"); await press(line: 0); same("寫了就留著", p.string, "買菜\n\n煮飯"); key(a, 6, "z", .command); await wait(0.03); key(a, 6, "z", .command); await wait(0.03); same("空行和字都能復原", p.string, "買菜"); key(a, 6, "z", .command); await wait(0.03); same("再復原就是原本的字", p.string, ""); for _ in 0..<3 { key(a, 6, "Z", [.command, .shift]); await wait(0.03) }; same("重做回來", p.string, "買菜\n\n煮飯")
        await press(line: 5); a.leave(); ok("離開便簽也會收掉空行", p.string == "買菜\n\n煮飯" && a.note.text == p.string, p.string.debugDescription); a.write(); await wait(0.05)
        // 刪除線
        p.setSelectedRange(NSRange(location: 0, length: 2)); key(a, 7, "X", [.command, .shift]); await wait(0.03); same("⇧⌘X 畫掉", runs(a), "0 2 strike"); ok("真的畫掉", p.textStorage!.attribute(.strikethroughStyle, at: 0, effectiveRange: nil) != nil && p.textStorage!.attribute(.strikethroughStyle, at: 5, effectiveRange: nil) == nil); p.wear(.strike); await wait(0.03); same("再按一次拿掉", runs(a), "")
        // 圖片
        func lines() -> String { p.pics.map { $0.line.map(String.init) ?? "x" }.joined(separator: " ") }; func top(_ i: Int) -> CGFloat { p.layoutManager!.ensureLayout(for: p.textContainer!); return p.layoutManager!.lineFragmentRect(forGlyphAt: p.layoutManager!.glyphIndexForCharacter(at: i), effectiveRange: nil).minY }; func files() -> [String] { ((try? FileManager.default.contentsOfDirectory(atPath: Store.folder.path)) ?? []).filter { $0.hasPrefix(a.note.id) && !$0.hasSuffix(".json") }.sorted() }
        p.setSelectedRange(NSRange(location: 2, length: 0)); let y0 = top(4), h0 = a.frame.height; p.add([Pictures.source(Pictures.photo(2400, 1500))]); await wait(0.05); let v = p.photos.first!; ok("圖釘在游標那一行下面", lines() == "0" && p.photos.count == 1 && v.superview === p && a.note.pictures == p.pics, lines())
        let moved = top(4) - y0; ok("下面的字往下讓整數行", moved > 100 && moved.truncatingRemainder(dividingBy: p.row) == 0, "\(moved)"); ok("便簽跟著變高，看得到全部", a.frame.height > h0 && a.view.bounds.height > 0 && p.frame.height <= p.enclosingScrollView!.frame.height + 1, "\(h0) → \(a.frame.height)")
        ok("存成縮小的 JPEG，不留拍照地點", { guard files() == ["\(a.note.id).1.jpg"], let s = CGImageSourceCreateWithData(Pics.data(files()[0])! as CFData, nil), let q = CGImageSourceCopyPropertiesAtIndex(s, 0, nil) as? [CFString: Any] else { return false }; return q[kCGImagePropertyPixelWidth] as? Int == 1600 && q[kCGImagePropertyGPSDictionary] == nil }(), "\(files())")
        p.setSelectedRange(NSRange(location: 0, length: 0)); await type("記得\n"); ok("上面多一行，圖跟著它那一行", lines() == "1" && a.note.pictures[0].line == 1, lines()); key(a, 6, "z", .command); await wait(0.05); ok("復原後也對", p.string.hasPrefix("買菜") && lines() == "0", p.string.debugDescription + lines()); key(a, 6, "Z", [.command, .shift]); await wait(0.05); ok("重做也對", p.string.hasPrefix("記得\n買菜") && lines() == "1", lines()); key(a, 6, "z", .command); await wait(0.05)
        p.setSelectedRange(NSRange(location: 2, length: 0)); key(a, 36, "\r"); await wait(0.05); ok("在圖的那行尾巴按 Return，字接在圖下面", lines() == "0" && top(3) == p.gaps[2]! + p.row, "\(lines()) \(top(3))"); key(a, 6, "z", .command); await wait(0.05)
        p.setSelectedRange(NSRange(location: 0, length: 4)); key(a, 51, "\u{7f}"); await wait(0.05); ok("整行刪掉，圖留在接上來的那行", p.string == "煮飯" && lines() == "0", p.string.debugDescription + lines()); key(a, 6, "z", .command); await wait(0.05); ok("復原刪掉的行", p.string == "買菜\n\n煮飯" && lines() == "0", p.string.debugDescription + lines())
        p.setSelectedRange(NSRange(location: 2, length: 0)); await wait(0.1); func deep(_ v: NSView) -> [NSView] { v.subviews + v.subviews.flatMap(deep) }; let caret = deep(p).filter { $0 is NSTextInsertionIndicator }.map(\.frame); ok("游標只有一行高", caret.allSatisfy { $0.height <= p.row + 1 }, "\(caret)"); print("  游標 \(caret)")
        // 貓爪、把手、叉叉
        func on(_ v: Photo, _ x: CGFloat, _ y: CGFloat) -> NSPoint { v.convert(NSPoint(x: x, y: y), to: nil) }; func click(_ v: Photo, _ q: NSPoint, by d: CGPoint = .zero, _ n: Int = 1) async { let o = a.convertPoint(toScreen: q); Sheet.mouse = { CGPoint(x: o.x + d.x, y: o.y + d.y) }; func e(_ t: NSEvent.EventType) -> NSEvent { NSEvent.mouseEvent(with: t, location: q, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: a.windowNumber, context: nil, eventNumber: 0, clickCount: n, pressure: 1)! }; if d != .zero { NSApp.postEvent(e(.leftMouseDragged), atStart: false) }; NSApp.postEvent(e(.leftMouseUp), atStart: false); v.mouseDown(with: e(.leftMouseDown)); Sheet.mouse = { NSEvent.mouseLocation }; await wait(0.05) }
        let r = Photo.rim, was = v.body.size, f = v.frame; await click(v, on(v, v.bounds.maxX - r, v.bounds.maxY - r), by: CGPoint(x: -60, y: 0)); ok("拉右下角縮小，比例不變", v.body.width < was.width - 20 && abs(v.body.width / v.body.height - was.width / was.height) < 0.01, "\(was) → \(v.body.size)"); key(a, 6, "z", .command); await wait(0.05); ok("一次就復原大小", abs(v.body.width - was.width) < 0.01, "\(v.body.size)"); key(a, 6, "Z", [.command, .shift]); await wait(0.05)
        let mid = v.body.size; await click(v, on(v, v.bounds.midX, v.bounds.midY), 2); ok("按兩下和便簽一樣寬", abs(v.body.width - p.wide) < 0.5, "\(v.body.width) \(p.wide)"); await click(v, on(v, v.bounds.midX, v.bounds.midY), 2); ok("再按兩下變回來", abs(v.body.width - mid.width) < 0.5); let y1 = top(4)
        let g = v.frame; await click(v, on(v, v.bounds.midX, Photo.top)); ok("拿下圖釘：圖留在原地，字補上來", lines() == "x" && v.frame == g && top(4) == y0 && y1 > y0, "\(g) \(v.frame) \(top(4))"); await click(v, on(v, v.bounds.midX, v.bounds.midY), by: CGPoint(x: 25, y: -30)); ok("可以到處拖", abs(v.frame.minX - g.minX - 25) < 1 && abs(v.frame.minY - g.minY - 30) < 1 && a.note.pictures[0].line == nil, "\(v.frame)")
        await click(v, on(v, v.bounds.midX, Photo.top)); ok("再釘住：回到最近的一行，又佔位子", lines() != "x" && top(4) >= y0 && v.frame.minX == f.minX, lines()); await click(v, on(v, v.bounds.midX, v.bounds.midY), by: CGPoint(x: 0, y: -400)); ok("釘著也能拖到別行", lines() == "2" && p.aim == nil, lines())
        p.add([Pictures.source(Pictures.photo(300, 300, clear: true), "public.png")], line: 2); await wait(0.05); ok("透明的存 PNG", files().contains("\(a.note.id).2.png")); let u = p.photos.last!; await click(u, on(u, u.bounds.maxX - r, Photo.top)); ok("叉叉拿掉圖", p.pics.count == 1 && p.photos.count == 1 && u.superview == nil); key(a, 6, "z", .command); await wait(0.05); ok("復原拿掉的圖", p.pics.count == 2 && p.photos.count == 2)
        // 拷貝、貼上
        let board = NSPasteboard.general, kept = (board.pasteboardItems ?? []).map { i in i.types.compactMap { t in i.data(forType: t).map { (t, $0) } } }; a.copyAll(); same("拷貝全部：文字", board.string(forType: .string) ?? "", "買菜\n\n煮飯"); ok("拷貝全部：圖也在", { guard let d = board.data(forType: .rtfd), let s = NSAttributedString(rtfd: d, documentAttributes: nil) else { return false }; var n = 0; s.enumerateAttribute(.attachment, in: NSRange(location: 0, length: s.length)) { x, _, _ in if x != nil { n += 1 } }; return n == 2 }())
        board.clearContents(); board.setData(NSBitmapImageRep(cgImage: Pictures.photo(400, 300)).tiffRepresentation!, forType: .tiff); key(a, 9, "v", .command); await wait(0.05); ok("⌘V 貼圖", p.pics.count == 3, "\(p.pics.count)"); board.clearContents(); let both = NSPasteboardItem(); both.setData(NSBitmapImageRep(cgImage: Pictures.photo(400, 300)).tiffRepresentation!, forType: .tiff); both.setString("一格\t兩格", forType: .string); board.writeObjects([both]); key(a, 9, "v", .command); await wait(0.05); ok("有文字又有圖（像 Excel）就貼文字", p.pics.count == 3 && p.string.contains("兩格"), "\(p.string) \(p.pics.count) \(board.types ?? []) \(board.string(forType: .string) ?? "-") \(p.selectedRange()) \(p.isEditable) \(Pics.read(board).count)")
        board.clearContents(); for l in kept { let i = NSPasteboardItem(); l.forEach { i.setData($0.1, forType: $0.0) }; board.writeObjects([i]) }
        // 存檔、只有圖、刪掉
        ok("存檔照樣讀得回來", { let e = JSONEncoder(), d = JSONDecoder(); return (try? d.decode(Note.self, from: e.encode(a.note)))?.pictures == a.note.pictures && a.note.pictures.count == 3 }()); a.fold(); ok("收起來叫第一行字", a.note.name.hasPrefix("買菜"), a.note.name); a.fold(); p.setSelectedRange(NSRange(location: 0, length: (p.string as NSString).length)); p.insertText("", replacementRange: NSRange(location: NSNotFound, length: 0)); await wait(0.05); ok("只有圖也不算空白", !a.note.empty && a.note.name == T("picture") && p.pics.count == 3)
        let lost = Store.folder.appending(path: "nobody.1.jpg"), other = Store.folder.appending(path: "\(a.note.id).9.jpg"); for u in [lost, other] { try! Data([1]).write(to: u) }; Store.stray(); ok("沒有便簽的圖清掉，剛拿掉的先留著", !FileManager.default.fileExists(atPath: lost.path) && FileManager.default.fileExists(atPath: other.path) && files().count == 4, "\(files())"); try? FileManager.default.setAttributes([.modificationDate: Date().addingTimeInterval(-90000)], ofItemAtPath: other.path); Store.stray(); ok("拿掉超過一天的也清掉", files().count == 3, "\(files())")
        a.discard(); Toast.hide(); ok("丟掉時圖還在，救得回來", files().count == 3); Sheet.rescue(a.note); let b = Sheet.of(a.note)!; ok("救回來圖也回來", b.view.page.photos.count == 3); b.discard(); Store.erase(a.note); Toast.hide(); ok("永久刪除，圖檔也刪掉", files().isEmpty, "\(files())")
    }

    // MARK: 刪掉的真的刪掉
    static func file(_ s: String) -> URL { Store.folder.appending(path: s) }
    static func there(_ s: String) -> Bool { FileManager.default.fileExists(atPath: file(s).path) }
    /// App 自己的整個資料夾（便簽、設定、暫存、快取）裡，哪些檔案還有這段字
    static func holding(_ s: String) -> [String] {
        let home = URL(fileURLWithPath: NSHomeDirectory()), a = Data(s.utf8), b = s.data(using: .utf16LittleEndian)!; var l: [String] = []
        for case let u as URL in FileManager.default.enumerator(at: home, includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey])! { if (try? u.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true, let d = try? Data(contentsOf: u), d.range(of: a) != nil || d.range(of: b) != nil { l.append(u.lastPathComponent) } }; return l
    }
    static func thrown(_ days: Double, _ t: String) -> Note { let n = Note(); n.text = t; n.gone = Date().addingTimeInterval(-days * 86400); return n }
    static func clean() async {
        let s = Sheet.fresh(), n = s.note, w = "找不到我\(Int.random(in: 100000...999999))"; s.view.page.insertText(w, replacementRange: NSRange(location: NSNotFound, length: 0)); await wait(0.7); ok("寫的字只在自己那個檔案裡", holding(w) == [n.id + ".json"], "\(holding(w))")
        s.discard(); Toast.hide(); ok("最近刪除的還留著", holding(w) == [n.id + ".json"]); Store.erase(n); Store.flush(); await wait(0.5); ok("永久刪除後哪裡都找不到那段字", holding(w).isEmpty, "\(holding(w))")
        let old = thrown(30.1, "過期的"), new = thrown(29.9, "還沒過期的"); Store.add(old); Store.add(new); let put = there(old.id + ".json"); NotificationCenter.default.post(name: .NSCalendarDayChanged, object: nil); await wait(0.2)
        ok("一直開著，換日時也會清掉滿 30 天的", put && !there(old.id + ".json") && !Store.has(old)); ok("沒滿 30 天的不動", there(new.id + ".json") && Store.has(new)); Store.erase(new)
        let late = thrown(30.1, "選單開著時過期"); Store.add(late); App.shared.menuNeedsUpdate(NSMenu()); ok("別的選單不會動到它", Store.has(late)); App.shared.openMenu(); ok("打開選單前也會清", !Store.has(late)); Store.add(late); Store.erase(late); Sheet.rescue(late); ok("剛好過期時按救回來，還是救得回來", there(late.id + ".json") && late.gone == nil); Sheet.of(late)?.discard(); Toast.hide(); Store.erase(late)
        // 留給重開後看：過期的、沒過期的，和三種寫到一半的
        let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; func leave(_ n: Note, _ id: String, _ f: String) { n.id = id; try! e.encode(n).write(to: file(f)) }
        leave(thrown(31, "重開前就過期"), "t-old", "t-old.json"); leave(thrown(2, "剛刪的"), "t-new", "t-new.json"); leave(thrown(2, "寫到一半"), "t-new", "t-new.json.tmp"); leave(thrown(2, "只剩這份"), "t-only", "t-only.json.tmp"); try! Data("{\"id\":\"t-bad".utf8).write(to: file("t-bad.json.tmp"))
    }
    /// 做很多事，看 App 自己的資料夾會不會一直變大
    static func size() -> (Int, Int) {
        var n = 0, b = 0; for case let u as URL in FileManager.default.enumerator(at: URL(fileURLWithPath: NSHomeDirectory()), includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey])! { let v = try? u.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]); if v?.isRegularFile == true { n += 1; b += v?.fileSize ?? 0 } }; return (n, b)
    }
    static func heavy() async {
        for x in Sheet.all { x.discard() }; Toast.hide(); Store.notes.forEach(Store.erase); var marks: [(Int, Int)] = []
        func round() async {
            let a = Note(); Store.add(a); let s = Sheet.show(a, front: false), p = s.view.page
            for i in 0..<1500 { p.insertText(i % 40 == 39 ? "\n" : "貓", replacementRange: NSRange(location: NSNotFound, length: 0)); Store.save(a); if i % 100 == 0 { await wait(0) } }
            for c in Cat.allCases { s.wear(c); s.paper(.fur, lines: true); s.paper(.card, lines: false); s.fade(0.5) }; s.discard(); Toast.hide(); Store.erase(a)
            for i in 0..<150 { let n = Note(); n.text = "第 \(i) 張\n☐做這個"; Store.add(n); let t = Sheet.show(n, front: false); t.view.page.toggleTick(nil); t.fold(); t.fold(); t.discard(); Toast.hide(); App.shared.openMenu(); Prefs.d.set(i % 2 == 0, forKey: "panel"); Store.erase(n); if i % 20 == 0 { await wait(0) } }
            Prefs.d.set(false, forKey: "panel"); await wait(1.5); marks.append(size())
        }
        for _ in 0..<4 { await round() }; print("每輪存檔約 1650 次、開關便簽 151 張之後：" + marks.map { "\($0.0) 個檔案 \($0.1) 位元組" }.joined(separator: "；"))
        ok("檔案數沒有變多", marks.last!.0 <= marks[0].0); ok("大小沒有一直長", marks.last!.1 <= marks[0].1 + 256)
    }
    static func cleaned() {
        ok("重開時清掉滿 30 天的", !there("t-old.json")); ok("沒滿的還在，內容是原本那份", Store.bin.contains { $0.id == "t-new" && $0.text == "剛刪的" }); ok("只剩一份的救回來", there("t-only.json") && Store.bin.contains { $0.id == "t-only" })
        let l = (try? FileManager.default.contentsOfDirectory(atPath: Store.folder.path)) ?? []; ok("沒有留下寫到一半的檔案", !l.contains { !$0.hasSuffix(".json") }, "\(l)"); for id in ["t-new", "t-only"] { Store.notes.filter { $0.id == id }.forEach(Store.erase) }
    }
    /// 用真的拼音輸入法打字：會把輸入法切過去兩三秒，打完切回來
    static func ime() async {
        let old = TISCopyCurrentKeyboardInputSource().takeRetainedValue(); leave = { TISSelectInputSource(old) }
        for id in ["com.apple.inputmethod.TCIM.Pinyin", "com.apple.inputmethod.SCIM.ITABC"] {
            guard let src = (TISCreateInputSourceList([kTISPropertyInputModeID: id] as CFDictionary, false)?.takeRetainedValue() as? [TISInputSource])?.first else { print("沒有 \(id)"); continue }
            let a = Sheet.fresh(), p = a.view.page; await wait(0.2); TISSelectInputSource(src); await wait(1.6); var saw = false
            func press(_ c: Int) async { for d in [true, false] { let g = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(c), keyDown: d)!; g.flags = []; mine = true; NSApp.sendEvent(NSEvent(cgEvent: g)!); mine = false }; await wait(0.09); if p.hasMarkedText() { saw = true } }
            let k = ["m": kVK_ANSI_M, "a": kVK_ANSI_A, "i": kVK_ANSI_I, "n": kVK_ANSI_N, "u": kVK_ANSI_U, "k": kVK_ANSI_K, "f": kVK_ANSI_F, "e": kVK_ANSI_E]
            func type(_ s: String) async { for c in s { await press(k[String(c)]!) }; await press(kVK_Space); if p.hasMarkedText() { await press(kVK_Space) }; if p.hasMarkedText() { await press(kVK_Return) } }
            p.toggleList(nil); await type("mainiunai"); let one = p.string; await press(kVK_Return); await type("kafei"); await press(kVK_Return); await press(kVK_Return)
            ok("\(id.split(separator: ".").last!)：組字、選字、接下一項、離開清單", saw && one.count > 2 && p.string.hasPrefix(one + "\n☐") && p.string.hasSuffix("\n") && !p.hasMarkedText(), "saw \(saw)"); print("  打出來的：\(p.string.debugDescription)"); a.discard(); Toast.hide()
        }
        TISSelectInputSource(old); done()
    }
    static func two() async {
        cleaned()
        ok("兩張都回來", Sheet.all.count == 2, "\(Sheet.all.count)"); guard Sheet.all.count == 2 else { return done() }; let a = Sheet.all[0], b = Sheet.all[1]
        same("內容", a.view.page.string, "這週！\n☑回信給阿姨\n☐買咖啡豆\n普通的字\n☐貼一\n☑貼二"); ok("貓、紙、虛線、透明度、層級", a.note.cat == .siamese && a.note.look == .fur && a.note.lines && a.alphaValue == 0.6 && a.level == .normal, "\(a.note.cat) \(a.alphaValue)"); ok("收起來的還是收著", b.note.folded && b.frame.size == Shape.headSize); same("收起來的內容", b.note.text, "第二張\n第二行"); ok("最近刪除還在", Store.bin.count == 1)
        ok("螢光筆、字體、大小", runs(a) == "0 3 mark-pink" && a.view.page.face == .round && a.view.page.size == 16, runs(a)); ok("隊伍還在，打開的那張位子也留著", Line.all.count == 1 && a.line === b.line && a.line != nil && b.spot == b.line!.point(b), "\(Line.all.count) \(b.spot)")
        print("位置 \(a.frame) \(b.frame)"); b.fold(); ok("打開還是原來的大小", b.frame.width == 250 && b.frame.height == 218); b.fold(); done()
    }
    static func show() {
        for x in Sheet.all { x.discard() }; Toast.hide(); for x in Store.notes { Store.erase(x) }
        let v = NSScreen.screens[0].visibleFrame, H = NSScreen.screens[0].frame.maxY, o = CGPoint(x: v.minX + 60, y: H - v.maxY + 60)
        let list = "這週\n☑訂回家的車票\n☐回信給阿姨\n☐把底片拿去沖\n☐買咖啡豆", l: [(Cat, Note.Look, Bool, String, Bool)] = [(.white, .card, false, "週四聚餐\n牆上的畫換一張\n問問看週末誰有空\n想一下要帶什麼點心", false), (.orange, .card, true, list, false), (.black, .fur, true, list, false), (.grey, .fur, false, list, false), (.calico, .card, true, "", false), (.siamese, .fur, true, "一整段比較長的字會自己換行，虛線要對得上每一行，Mixed English 和 emoji 🐱 也一樣高。\n☐待辦太長的時候也要換行，而且第二行要對齊上面的字\n☑做完的也一樣，長的時候每一行都要畫掉才對", false), (.white, .card, false, "白", true), (.black, .card, false, "想看的電影\n☐東京物語", true), (.calico, .card, false, "三", true)]
        for (n, x) in l.enumerated() { let m = Note(); m.cat = x.0; m.look = x.1; m.lines = x.2; m.text = x.3; m.folded = x.4; m.x = o.x + CGFloat(n % 3) * 280 + (x.4 ? 20 : 0); m.y = o.y + CGFloat(n / 3) * 246; Store.add(m); Sheet.show(m) }
        Sheet.all[1].view.hover(true); Sheet.all[7].view.hover(true); print("擺好了 \(Sheet.all.map { $0.windowNumber })")
        if ProcessInfo.processInfo.environment["MENU"] != nil { SettingsWindow.show(); let gone = Sheet.all[4]; gone.view.page.insertText("丟", replacementRange: NSRange(location: 0, length: 0)); gone.discard()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { let s = Sheet.all[1]; Options.menu(s).popUp(positioning: nil, at: NSPoint(x: 190, y: 180), in: s.view) } }
        if ProcessInfo.processInfo.environment["PANEL"] != nil { let gone = Sheet.all[4]; gone.view.page.insertText("丟掉的", replacementRange: NSRange(location: 0, length: 0)); gone.discard(); Prefs.d.set(true, forKey: "panel"); App.shared.face(); SettingsWindow.show(); DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { App.shared.tapped() } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 9) { NSApp.terminate(nil) }
    }
}
