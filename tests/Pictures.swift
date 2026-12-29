import AppKit
import SwiftUI

/// 測試版才有：在背景把畫面畫成圖，不佔螢幕
@MainActor enum Pictures {
    static let out: URL = { let u = FileManager.default.temporaryDirectory.appending(path: "pics", directoryHint: .isDirectory); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }()
    static func save(_ i: CGImage, _ n: String) { try! NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])!.write(to: out.appending(path: n + ".png")) }
    static func shot(_ v: NSView, _ k: CGFloat = 2) -> CGImage {
        v.layoutSubtreeIfNeeded(); let z = v.bounds.size, r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(z.width * k), pixelsHigh: Int(z.height * k), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!; r.size = z
        Photo.down = 1; Photo.still = true; defer { Photo.down = -1 }; v.cacheDisplay(in: v.bounds, to: r); return r.cgImage!
    }
    /// 畫一張像照片的圖：牆上的開關和箭頭
    static func photo(_ w: CGFloat, _ h: CGFloat, clear: Bool = false) -> CGImage {
        let c = ctx(CGSize(width: w, height: h), 1); if !clear { let g = CGGradient(colorsSpace: nil, colors: [CGColor(srgbRed: 0.78, green: 0.72, blue: 0.62, alpha: 1), CGColor(srgbRed: 0.55, green: 0.62, blue: 0.66, alpha: 1)] as CFArray, locations: [0, 1])!; c.drawLinearGradient(g, start: .zero, end: CGPoint(x: w, y: h), options: []) }
        let k = min(w, h); c.setFillColor(CGColor(gray: 0.96, alpha: 1)); c.addPath(CGPath(roundedRect: CGRect(x: w * 0.3, y: h * 0.2, width: k * 0.42, height: k * 0.6), cornerWidth: k * 0.05, cornerHeight: k * 0.05, transform: nil)); c.fillPath(); c.setFillColor(CGColor(gray: 0.3, alpha: 1)); c.fill(CGRect(x: w * 0.3 + k * 0.16, y: h * 0.2 + k * 0.2, width: k * 0.1, height: k * 0.2))
        c.setStrokeColor(CGColor(srgbRed: 0.9, green: 0.25, blue: 0.2, alpha: 1)); c.setLineWidth(k * 0.04); c.setLineCap(.round); c.move(to: CGPoint(x: w * 0.92, y: h * 0.85)); c.addLine(to: CGPoint(x: w * 0.3 + k * 0.32, y: h * 0.2 + k * 0.32)); c.strokePath(); return c.makeImage()!
    }
    /// 說明裡的「照片」：兩顆開關，箭頭指左邊；一張貓的大頭照
    static func switches() -> CGImage {
        let c = ctx(CGSize(width: 1200, height: 720), 1), wall = CGGradient(colorsSpace: nil, colors: [CGColor(srgbRed: 0.83, green: 0.80, blue: 0.74, alpha: 1), CGColor(srgbRed: 0.70, green: 0.68, blue: 0.64, alpha: 1)] as CFArray, locations: [0, 1])!; c.drawLinearGradient(wall, start: CGPoint(x: 0, y: 720), end: CGPoint(x: 1200, y: 0), options: [])
        func box(_ r: CGRect, _ k: CGFloat, _ g: CGFloat, shadow: CGFloat = 0) { c.saveGState(); if shadow > 0 { c.setShadow(offset: CGSize(width: 6, height: -10), blur: shadow, color: CGColor(gray: 0, alpha: 0.3)) }; c.setFillColor(CGColor(gray: g, alpha: 1)); c.addPath(CGPath(roundedRect: r, cornerWidth: k, cornerHeight: k, transform: nil)); c.fillPath(); c.restoreGState() }
        box(CGRect(x: 440, y: 130, width: 520, height: 460), 36, 0.96, shadow: 26); for x in [490.0, 720] { box(CGRect(x: x, y: 200, width: 190, height: 320), 18, 0.80); box(CGRect(x: x + 5, y: 205, width: 180, height: 310), 15, 0.99); box(CGRect(x: x + 5, y: 205, width: 180, height: 150), 15, 0.93); box(CGRect(x: x + 82, y: 470, width: 26, height: 10), 5, 0.72) }
        c.setStrokeColor(CGColor(srgbRed: 0.88, green: 0.26, blue: 0.2, alpha: 1)); c.setLineWidth(26); c.setLineCap(.round); c.setLineJoin(.round); c.move(to: CGPoint(x: 110, y: 560)); c.addCurve(to: CGPoint(x: 460, y: 390), control1: CGPoint(x: 190, y: 420), control2: CGPoint(x: 320, y: 380)); c.strokePath(); c.move(to: CGPoint(x: 385, y: 455)); c.addLine(to: CGPoint(x: 468, y: 390)); c.addLine(to: CGPoint(x: 385, y: 322)); c.strokePath(); return c.makeImage()!
    }
    static func portrait(_ cat: Cat) -> CGImage {
        let c = ctx(CGSize(width: 900, height: 660), 1), back = CGGradient(colorsSpace: nil, colors: [CGColor(srgbRed: 0.97, green: 0.86, blue: 0.70, alpha: 1), CGColor(srgbRed: 0.93, green: 0.73, blue: 0.62, alpha: 1)] as CFArray, locations: [0, 1])!; c.drawLinearGradient(back, start: CGPoint(x: 0, y: 660), end: CGPoint(x: 900, y: 0), options: [])
        c.setFillColor(CGColor(gray: 1, alpha: 0.28)); for x in stride(from: 60.0, to: 900, by: 130) { for y in [40.0, 128] { c.addPath(CGPath(roundedRect: CGRect(x: x - (y > 100 ? 40 : 0), y: y, width: 112, height: 72), cornerWidth: 16, cornerHeight: 16, transform: nil)) } }; c.fillPath()
        let i = Shape.icon(cat, 560); var r = CGRect(origin: .zero, size: i.size); if let g = i.cgImage(forProposedRect: &r, context: nil, hints: nil) { let h = 560 * CGFloat(g.height) / CGFloat(g.width); c.draw(g, in: CGRect(x: 170, y: 150, width: 560, height: h)) }; return c.makeImage()!
    }
    static func source(_ i: CGImage, _ t: String = "public.jpeg") -> CGImageSource { let d = NSMutableData(), o = CGImageDestinationCreateWithData(d, t as CFString, 1, nil)!; CGImageDestinationAddImage(o, i, [kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 25.03]] as CFDictionary); CGImageDestinationFinalize(o); return CGImageSourceCreateWithData(d, nil)! }
    /// 有圖的便簽
    static func photos() {
        func note(_ c: Cat, _ t: String, _ w: Double, _ h: Double, fur: Bool = false, lines: Bool = true) -> Sheet { let n = Note(); n.cat = c; n.text = t; n.w = w; n.h = h; n.look = fur ? .fur : .card; n.lines = lines; Store.add(n); return Sheet.show(n, front: false) }
        let a = note(.orange, "水龍頭漏水\n先關這個開關\n再叫師傅 02-1234\n☐買新的墊片", 250, 218); a.view.page.add([source(photo(1600, 1000))], line: 1); save(shot(a.view), "pic-1")
        a.view.page.photos[0].hover(true); save(shot(a.view), "pic-2"); a.view.page.pin(a.view.page.photos[0]); save(shot(a.view), "pic-3"); a.view.page.photos[0].hover(false); save(shot(a.view), "pic-4")
        let b = note(.grey, "兩張並排\n☑拍照\n☐寄給房東", 280, 240, fur: true); b.view.page.add([source(photo(800, 1000)), source(photo(700, 900))], line: 1); save(shot(b.view), "pic-5"); b.view.page.add([source(photo(600, 600, clear: true), "public.png")], line: 2); save(shot(b.view), "pic-6")
        for (i, cat) in [Cat.orange, .calico].enumerated() { let z = note(cat, "七種圖釘\n", 590, 150, lines: false), p = z.view.page; p.add((0..<7).map { _ in source(photo(140, 104)) }, line: 0); if i == 1 { for x in p.photos { p.pin(x) }; p.photos.enumerated().forEach { p.carry($1, to: CGPoint(x: 4 + CGFloat($0) * 78, y: 34)); p.drop($1); $1.hover(true) } }; save(shot(z.view, 3), "pins-\(i)") }
        let d = note(.black, "", 220, 200, fur: true, lines: false); d.view.page.add([source(photo(500, 400))]); d.view.page.photos[0].hover(true); d.view.hover(true); d.view.subviews.forEach { if $0 is Tool { $0.alphaValue = 1 } else if $0 is NSTextField { $0.alphaValue = 0 } }; save(shot(d.view), "pic-7"); d.setFrame(CGRect(x: d.frame.minX, y: d.frame.minY, width: Sheet.least.width, height: 200), display: false); save(shot(d.view), "pic-8"); let u = note(.siamese, "選到的字\n第二行也選\n第三行", 230, 260); u.view.page.add([source(photo(500, 300))], line: 1); u.view.page.setSelectedRange(NSRange(location: 0, length: 13)); save(shot(u.view), "pic-9"); u.discard(); Store.erase(u.note); print(a.note.pictures, b.note.pictures, d.note.pictures, [a, b, d].map { $0.frame.size })
        for s in [a, b, d] { s.discard(); Store.erase(s.note) }; Toast.hide()
    }
    /// 每種語言的設定、面板、便簽選單
    static func look() {
        photos()
        for l in Lang.allCases {
            Prefs.d.set(l.rawValue, forKey: "lang"); App.shared.speak(); let n = Note(); n.cat = .orange; n.text = T("hello"); n.w = 262; n.h = 222; n.lines = true; let s = Sheet.show(n, front: false)
            let all: [(String, AnyView)] = [("settings", AnyView(SettingsView())), ("panel", AnyView(StatusView(cat: .orange) {})), ("looks", AnyView(Options.Looks(sheet: s, cat: .orange).frame(width: 252)))]
            for (name, v) in all {
                let h = NSHostingView(rootView: AnyView(v.background(Color.white).colorScheme(.light))), w = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false); w.isReleasedWhenClosed = false; w.appearance = NSAppearance(named: .aqua); w.contentView = h; w.setContentSize(h.fittingSize); save(shot(h), l.rawValue + "-" + name)
            }
            save(shot(s.contentView!), l.rawValue + "-note"); s.discard(); Toast.hide(); Store.erase(n)
        }
        // 每種字體、大小、筆
        for l in [Lang.tw, .ja] { Prefs.d.set(l.rawValue, forKey: "lang"); App.shared.speak(); for (i, f) in Face.allCases.enumerated() {
            let n = Note(); n.cat = Cat.allCases[i % 6]; n.text = "這週要做的事\n☑幫貓買罐頭\n☐约兽医看牙 12:30\n粗的字、斜的字 Cat food\nねこのごはん ㄅㄆ\n這一段比較長，螢光筆跨過好幾行也要塗得剛剛好才行"; n.w = 250; n.h = 260; n.lines = i % 2 == 0; n.look = i == 4 ? .fur : .card; n.font = f.rawValue; if i == 4 { n.cat = .black }
            n.styles = [("這週", "mark-yellow"), ("看牙", "line-red"), ("粗的字", "bold"), ("斜的字", "italic"), ("Cat food", "bold italic mark-blue line-orange"), ("罐頭", "mark-pink"), ("一段比較", "strike"), ("ごはん", "line-blue"), ("比較長，螢光筆跨過好幾行也要塗", "mark-green")].map { let r = (n.text as NSString).range(of: $0.0); return .init(at: r.location, len: r.length, look: $0.1) }
            let s = Sheet.show(n, front: false); save(shot(s.contentView!), l.rawValue + "-face-\(i)"); if i < 2 { s.type(size: i == 0 ? 21 : 12); save(shot(s.contentView!), "size-\(i)") }
            if i == 0 { let p = s.view.page; p.setSelectedRange(NSRange(location: 0, length: 2)); Pens.show(p); save(shot(Pens.w!.contentView!), "pens"); Pens.hide() }; s.discard(); Toast.hide(); Store.erase(n)
        } }
        Prefs.d.removeObject(forKey: "lang"); App.shared.speak(); print("圖在 \(out.path)")
    }

    // MARK: README 的圖。便簽、貓、腳印、提示都是 App 自己的畫面，在畫面外操作；後面的桌面和游標是畫的

    static let z = CGSize(width: 700, height: 394), far: CGFloat = -30000
    /// 台上的一張便簽：左上角放在哪裡
    @MainActor final class Actor_ { let s: Sheet; var at: CGPoint
        init(_ c: Cat, _ t: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, fur: Bool = false, lines: Bool = false, folded: Bool = false, alpha: Double = 1) {
            let n = Note(); n.cat = c; n.text = t; n.w = w; n.h = h; n.look = fur ? .fur : .card; n.lines = lines; n.folded = folded; n.alpha = alpha
            s = Sheet.show(n, front: false); s.setFrameOrigin(NSPoint(x: far + x, y: 300)); at = CGPoint(x: x, y: y); s.view.layoutSubtreeIfNeeded()
        }
    }
    static func ctx(_ z: CGSize, _ k: CGFloat) -> CGContext { let c = CGContext(data: nil, width: Int(z.width * k), height: Int(z.height * k), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!; c.scaleBy(x: k, y: k); c.interpolationQuality = .high; return c }
    static func put(_ c: CGContext, _ i: CGImage, _ r: CGRect, _ a: Double = 1, h: CGFloat = 394) {   // r 從左上角算
        c.saveGState(); c.setAlpha(a); c.beginTransparencyLayer(auxiliaryInfo: nil); c.setAlpha(1); c.setShadow(offset: CGSize(width: 0, height: -7), blur: 20, color: CGColor(gray: 0, alpha: 0.26)); c.draw(i, in: CGRect(x: r.minX, y: h - r.minY - r.height, width: r.width, height: r.height)); c.endTransparencyLayer(); c.restoreGState()
    }
    /// 畫的桌面：一個打開的文件
    static func desk(_ c: CGContext, _ z: CGSize, page: CGRect?) {
        c.setFillColor(CGColor(srgbRed: 0.80, green: 0.88, blue: 0.89, alpha: 1)); c.fill(CGRect(origin: .zero, size: z)); guard let p = page else { return }
        let r = CGRect(x: p.minX, y: z.height - p.maxY, width: p.width, height: p.height); c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -4), blur: 18, color: CGColor(gray: 0, alpha: 0.12)); c.addPath(CGPath(roundedRect: r, cornerWidth: 14, cornerHeight: 14, transform: nil)); c.setFillColor(CGColor(gray: 0.985, alpha: 1)); c.fillPath(); c.restoreGState()
        for (i, g) in [0xF6B5AB, 0xF7D9A3, 0xB9DDC0].enumerated() { c.setFillColor(CGColor(srgbRed: CGFloat(g >> 16 & 255) / 255, green: CGFloat(g >> 8 & 255) / 255, blue: CGFloat(g & 255) / 255, alpha: 1)); c.fillEllipse(in: CGRect(x: r.minX + 16 + CGFloat(i) * 17, y: r.maxY - 25, width: 10, height: 10)) }
        var y = r.maxY - 62, i = 0; let w: [CGFloat] = [0.42, 0, 0.94, 0.98, 0.9, 0.62, 0, 0.96, 0.92, 0.97, 0.35, 0, 0.95, 0.88, 0.96, 0.5]
        while y > r.minY + 24 { let f = w[i % w.count]; if f > 0 { c.setFillColor(CGColor(gray: i == 0 ? 0.78 : 0.895, alpha: 1)); c.addPath(CGPath(roundedRect: CGRect(x: r.minX + 40, y: y, width: (r.width - 80) * f, height: i == 0 ? 12 : 8), cornerWidth: 4, cornerHeight: 4, transform: nil)); c.fillPath() }; y -= i == 0 ? 22 : 20; i += 1 }
    }

    static let say: [Lang: [String: String]] = [
        .en: ["day": "Saturday", "a": "Buy cat litter", "b": "Wash the sheets", "c": "Bathe the cat (wish me luck)", "shop": "Groceries\n☐Milk\n☐Eggs\n☑Snacks (first things first)", "why": "Today’s excuse\nThe cat slept on my keyboard for four hours.", "mail": "Emails to answer\n☑Landlord\n☑Mom\n☐That one from March", "next": "Do it next week\n(written last week)", "bed": "Tonight\n☐Bed at eleven\n☐Actually bed at eleven", "gift": "For the cat\nTreats, a toy, better treats", "tap": "Hallway light\nIt’s the left one\nNot the right one. Trust me", "who": "Who broke my keyboard\n\n\n\n\n\nClaims to know nothing", "meet": "Meeting notes\nReport due Thursday\nCharge the laptop\n\n\nHide the cat photos", "mine": "Dibs on the pudding\n☑It’s gone"],
        .tw: ["day": "週六", "a": "買貓砂", "b": "洗被子", "c": "幫貓洗澡（祝我好運）", "shop": "超市\n☐牛奶\n☐雞蛋\n☑零食（最重要的先買）", "why": "今天的藉口\n貓在鍵盤上睡了四小時，報告沒寫成。", "mail": "要回的信\n☑房東\n☑媽媽\n☐三月寄來的那封", "next": "下週再說\n（上週寫的）", "bed": "今晚\n☐十一點睡\n☐真的十一點睡", "gift": "買給貓的\n罐頭、逗貓棒、更好的罐頭", "tap": "走廊的燈\n按左邊這顆\n右邊那顆別碰（別問）", "who": "弄壞鍵盤的嫌犯\n\n\n\n\n\n牠說什麼都不知道", "meet": "開會筆記\n週四前交報告\n幫電腦充電\n\n\n把貓的照片藏好", "mine": "冰箱裡的布丁是我的\n☑已經不見了"],
        .cn: ["day": "周六", "a": "买猫砂", "b": "洗被子", "c": "给猫洗澡（祝我好运）", "shop": "超市\n☐牛奶\n☐鸡蛋\n☑零食（最重要的先买）", "why": "今天的借口\n猫在键盘上睡了四个小时，报告没写成。", "mail": "要回的邮件\n☑房东\n☑妈妈\n☐三月发来的那封", "next": "下周再说\n（上周写的）", "bed": "今晚\n☐十一点睡\n☐真的十一点睡", "gift": "买给猫的\n罐头、逗猫棒、更好的罐头", "tap": "走廊的灯\n按左边这个\n右边那个别碰（别问）", "who": "弄坏键盘的嫌疑猫\n\n\n\n\n\n它说什么都不知道", "meet": "开会笔记\n周四前交报告\n给电脑充电\n\n\n把猫的照片藏好", "mine": "冰箱里的布丁是我的\n☑已经不见了"],
        .ja: ["day": "土曜日", "a": "猫砂を買う", "b": "シーツを洗う", "c": "猫をお風呂に（がんばれ私）", "shop": "スーパー\n☐牛乳\n☐たまご\n☑おやつ（最優先）", "why": "今日の言い訳\n猫がキーボードの上で4時間寝ていた。", "mail": "返信するメール\n☑大家さん\n☑お母さん\n☐3月のあれ", "next": "来週やる\n（先週書いた）", "bed": "今夜\n☐11時に寝る\n☐本当に11時に寝る", "gift": "猫に買うもの\nおやつ、おもちゃ、もっといいおやつ", "tap": "廊下の電気\n左のスイッチ\n右は押さないで（経験談）", "who": "キーボードを壊した容疑者\n\n\n\n\n\n何も知らないと言っている", "meet": "会議メモ\n木曜までに報告書\nパソコンを充電\n\n\n猫の写真は隠す", "mine": "プリンは私のです\n☑もうない"]]

    static func film() async {
        let l = Words.now, w = say[l]!, name = l.rawValue; func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func still(_ n: String, _ z: CGSize, _ all: [Actor_], page: CGRect?, _ more: (CGContext) -> Void = { _ in }) { let c = ctx(z, 2); desk(c, z, page: page); for a in all { put(c, shot(a.s.view), CGRect(origin: a.at, size: a.s.view.bounds.size), a.s.note.alpha, h: z.height) }; more(c); save(c.makeImage()!, name + "-" + n) }
        // 六隻貓
        still("cats", CGSize(width: 820, height: 440), [Actor_(.orange, w["why"]!, 34, 36, 232, 168, fur: true), Actor_(.white, w["shop"]!, 296, 24, 226, 176), Actor_(.calico, w["mail"]!, 552, 44, 234, 176, lines: true),
            Actor_(.grey, w["next"]!, 48, 234, 220, 160, fur: true, lines: true), Actor_(.black, w["bed"]!, 298, 226, 232, 164, fur: true), Actor_(.siamese, w["gift"]!, 560, 246, 224, 160)], page: nil)
        // 腳印：同一張便簽，三種清楚程度
        let trio = [(1.0, CGFloat(40)), (0.65, 301), (0.35, 562)].map { Actor_(.grey, w["shop"]!, $0.1, 40, 218, 176, alpha: $0.0) }
        still("paws", CGSize(width: 820, height: 300), trio, page: CGRect(x: 14, y: 14, width: 792, height: 330)) { c in
            for a in trio { let p = LongCat(a.s.note.alpha, a.s.note.cat) { _ in }; let z = shot(p, 4), r = CGRect(x: a.at.x + 9, y: 232, width: 200, height: 48), q = CGRect(x: r.minX, y: 300 - r.maxY, width: r.width, height: r.height)
                c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -3), blur: 10, color: CGColor(gray: 0, alpha: 0.2)); c.addPath(CGPath(roundedRect: q, cornerWidth: 16, cornerHeight: 16, transform: nil)); c.setFillColor(.white); c.fillPath(); c.restoreGState(); c.draw(z, in: CGRect(x: q.midX - 88, y: q.midY - 15.5, width: 176, height: 31)) }
        }
        for s in Sheet.all { s.discard(); Toast.hide() }
        // 畫筆：選了字跳出來的一排筆；旁邊一張換了字體和大小
        do {
            let a = Actor_(.grey, w["meet"]!, 60, 36, 330, 222), b = Actor_(.siamese, w["mine"]!, 452, 36, 308, 222), pg = a.s.view.page, t = pg.string as NSString
            func pick(_ words: [Lang: String]) -> NSRange { let q = t.range(of: words[l]!); precondition(q.length > 0); return q }
            pg.setSelectedRange(pick([.en: "Thursday", .tw: "週四前", .cn: "周四前", .ja: "木曜まで"])); pg.wear(.mark(1)); pg.setSelectedRange(pick([.en: "Charge", .tw: "充電", .cn: "充电", .ja: "充電"])); pg.wear(.under(1))
            let q = pick([.en: "cat photos", .tw: "貓的照片", .cn: "猫的照片", .ja: "猫の写真"]); pg.setSelectedRange(q); pg.wear(.mark(3)); b.s.type(Face.allCases.contains(.pencil) ? .pencil : .plain); b.s.type(size: 21); for x in [a, b] { x.s.view.layoutSubtreeIfNeeded() }
            Pens.show(pg); let bar = Pens.w!.contentView!, i = shot(bar, 4), f = a.s.frame, g = pg.firstRect(forCharacterRange: q, actualRange: nil), at = CGPoint(x: a.at.x + max(8, g.midX - f.minX - bar.bounds.width / 2), y: a.at.y + f.maxY - g.maxY - 5 - bar.bounds.height)
            still("pens", CGSize(width: 820, height: 294), [a, b], page: nil) { c in put(c, i, CGRect(origin: at, size: bar.bounds.size), h: 294) }; Pens.hide(); for s in Sheet.all { s.discard(); Toast.hide() }
        }
        // 貓頭：滑鼠移上去的提示，還有一排、一列、L 形
        do {
            let one = Actor_(.white, w["shop"]!, 60, 62, 220, 170, folded: true), kinds = Cat.allCases; var l: [Actor_] = [one]
            for (n, p) in [(305, 0), (354, 0), (403, 0), (533, 0), (533, 1), (533, 2), (663, 0), (663, 1), (663, 2), (712, 2)].enumerated() { l.append(Actor_(kinds[(n + 1) % 6], "", CGFloat(p.0), 30 + CGFloat(p.1) * 40 + (n < 3 ? 40 : 0), 220, 170, folded: true)) }
            one.at.y = 70; one.s.view.hover(true)
            still("heads", CGSize(width: 820, height: 188), l, page: nil) { c in if let b = Bubble.w?.contentView { put(c, shot(b, 4), CGRect(x: one.at.x + Shape.headSize.width + 6, y: one.at.y + (Shape.headSize.height - b.bounds.height) / 2 + 3, width: b.bounds.width, height: b.bounds.height), h: 188) } }
            one.s.view.hover(false); for s in Sheet.all { s.discard(); Toast.hide() }
        }
        // 圖片：釘著的、拿下釘子的
        let tap = Actor_(.calico, w["tap"]!, 134, 34, 250, 288, lines: true), who = Actor_(.white, w["who"]!.replacingOccurrences(of: "\n", with: "\n\n", range: w["who"]!.range(of: "\n")), 436, 34, 250, 288); tap.s.view.page.owner = "pb"; who.s.view.page.owner = "pa"; tap.s.view.page.add([source(switches())], line: 1); who.s.view.page.add([source(portrait(.black))], line: 0)
        let p = who.s.view.page, q = p.photos[0]; p.resize(q, 168); p.resized(q, 168); p.pin(q); p.carry(q, to: CGPoint(x: 22, y: 34)); p.drop(q); q.hover(true)
        for a in [tap, who] { a.s.view.layoutSubtreeIfNeeded() }; still("photo", CGSize(width: 820, height: 366), [tap, who], page: nil); for s in Sheet.all { s.discard(); Toast.hide() }

        if ProcessInfo.processInfo.environment["STILLS"] != nil { return }
        // 動圖：真的打字、打勾、收起、打開，一邊照時間拍
        let me = Actor_(.orange, "", 178, 78, 280, 214, lines: false), others = [Actor_(.white, w["shop"]!, 582, 52, 220, 170, folded: true), Actor_(.black, w["bed"]!, 632, 52, 220, 170, folded: true), Actor_(.grey, w["next"]!, 582, 104, 220, 170, folded: true)]
        var mouse = CGPoint(x: 600, y: 330), hand = false, caret = true, on = true, last: Data?, list: [(String, Int)] = []; let page = me.s.view.page, k: CGFloat = 1230.0 / 700, start = Date()
        func frame() -> CGImage {
            let c = ctx(z, k); desk(c, z, page: CGRect(x: 34, y: 34, width: 516, height: 440)); for a in others + [me] { put(c, shot(a.s.view), CGRect(origin: a.at, size: a.s.view.bounds.size)) }
            if caret, !me.s.note.folded, let t = page.layoutManager, let b = page.textContainer { t.ensureLayout(for: b); let n = page.selectedRange().location, whole = (page.string as NSString).length
                var r = n >= whole && t.extraLineFragmentRect.height > 0 ? t.extraLineFragmentRect : t.boundingRect(forGlyphRange: t.glyphRange(forCharacterRange: NSRange(location: max(0, n - 1), length: whole > 0 ? 1 : 0), actualCharacterRange: nil), in: b); r.origin.x = n >= whole && t.extraLineFragmentRect.height > 0 ? t.extraLineFragmentUsedRect.minX + 5 : r.maxX
                let q = page.convert(NSPoint(x: r.minX + page.textContainerOrigin.x, y: r.midY + page.textContainerOrigin.y), to: me.s.view), v = me.s.view.bounds.height
                if Int(Date().timeIntervalSince(start) / 0.5) % 2 == 0 || on { c.setFillColor(me.s.note.cat.collar); c.fill(CGRect(x: me.at.x + q.x + 0.5, y: z.height - me.at.y - (v - q.y) - 8.5, width: 1.6, height: 17)) } }
            if let b = Bubble.w?.contentView { put(c, shot(b), CGRect(x: me.at.x + Shape.headSize.width + 6, y: me.at.y + (Shape.headSize.height - b.bounds.height) / 2 + 3, width: b.bounds.width, height: b.bounds.height)) }
            let g = hand ? NSCursor.pointingHand : .arrow, i = g.image, h = g.hotSpot; var r = CGRect(origin: .zero, size: i.size); if let q = i.cgImage(forProposedRect: &r, context: nil, hints: [.ctm: NSAffineTransform(transform: AffineTransform(scale: 2))]) { c.draw(q, in: CGRect(x: mouse.x - h.x, y: z.height - mouse.y + h.y - i.size.height, width: i.size.width, height: i.size.height)) }
            return c.makeImage()!
        }
        let step = 0.08; var going = true
        let camera = Task { @MainActor in var n = 0; while going {
            let i = frame(), d = i.dataProvider!.data! as Data; if d != last { last = d; let f = String(format: "\(name)-f%04d", n); save(i, f); list.append((f, Int(Date().timeIntervalSince(start) * 1000))) }
            n += 1; let left = start.addingTimeInterval(Double(n) * step).timeIntervalSinceNow; if left > 0 { try? await Task.sleep(for: .seconds(left)) } else { await Task.yield(); n = Int(Date().timeIntervalSince(start) / step) + 1 } } }
        func go(_ x: CGFloat, _ y: CGFloat, _ t: Double = 0.55) async { let a = mouse, n = Int(t / 0.04); for i in 1...n { let u = Double(i) / Double(n), e = CGFloat(u * u * (3 - 2 * u)); mouse = CGPoint(x: a.x + (x - a.x) * e, y: a.y + (y - a.y) * e); await wait(0.04) } }
        func type(_ s: String) async { on = true; for (n, ch) in s.enumerated() { page.insertText(String(ch), replacementRange: NSRange(location: NSNotFound, length: 0)); await wait(l == .en ? 0.045 : 0.1 + (n % 3 == 0 ? 0.03 : 0)) }; on = false }
        func ring(_ i: Int) -> CGPoint { let t = page.layoutManager!, r = t.boundingRect(forGlyphRange: t.glyphRange(forCharacterRange: NSRange(location: i, length: 1), actualCharacterRange: nil), in: page.textContainer!), q = page.convert(NSPoint(x: page.textContainerOrigin.x + 9, y: r.midY + page.textContainerOrigin.y), to: me.s.view); return CGPoint(x: me.at.x + q.x, y: me.at.y + me.s.view.bounds.height - q.y) }
        func tick(_ s: String) async { let i = (page.string as NSString).range(of: s).location - 1, p = ring(i); await go(p.x + 4, p.y + 5); hand = true; await wait(0.22); page.setSelectedRange(NSRange(location: i + 1, length: 0)); page.toggleTick(nil); page.setSelectedRange(NSRange(location: (page.string as NSString).length, length: 0)); await wait(0.75); hand = false }

        await wait(0.5); await type(w["day"]!); await wait(0.2); page.insertNewline(nil); page.toggleList(nil); await wait(0.25); await type(w["a"]!); page.insertNewline(nil); await wait(0.15); await type(w["b"]!); page.insertNewline(nil); await wait(0.15); await type(w["c"]!); await wait(0.5)
        me.s.view.hover(true); caret = false; await tick(w["a"]!); await tick(w["b"]!)
        // 點貓頭收起來，滑鼠移開再回來看還有幾件，再點一下打開
        let head = CGPoint(x: me.at.x + 24, y: me.at.y + 22); await go(head.x, head.y); hand = true; await wait(0.3); me.s.setFrameOrigin(NSPoint(x: far, y: 300)); me.s.fold(); await wait(0.35); hand = false; await go(head.x + 40, head.y + 92, 0.4); await wait(0.5)
        await go(head.x + 2, head.y + 2, 0.4); hand = true; me.s.view.hover(true); await wait(1.3); me.s.view.hover(false); me.s.fold(); await wait(0.6); hand = false; await go(head.x + 330, head.y + 150, 0.5)
        // 換貓
        for c in [Cat.calico, .grey, .black, .siamese, .white] { me.s.wear(c); await wait(0.62) }; me.s.wear(.orange); await wait(1.1)
        going = false; _ = await camera.value; let end = Int(Date().timeIntervalSince(start) * 1000)
        try! JSONSerialization.data(withJSONObject: list.enumerated().map { [$1.0, ($0 + 1 < list.count ? list[$0 + 1].1 : end) - $1.1] as [Any] }).write(to: out.appending(path: name + "-film.json"))
        for s in Sheet.all { s.discard(); Toast.hide() }; print("圖在 \(out.path)，\(list.count) 格，\(end) 毫秒")
    }
}
