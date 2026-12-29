import AppKit
import ImageIO
import UniformTypeIdentifiers

/// 便簽上的圖片檔：和便簽放在同一個資料夾，檔名是「便簽的 id.第幾張」
@MainActor enum Pics {
    static let longest = 1600
    private static func at(_ f: String) -> URL { Store.folder.appending(path: f) }
    /// 縮到 1600 點以內再存一份；拍照的地點、時間不留。看得到透明的存 PNG，其他存 JPEG
    static func keep(_ s: CGImageSource, _ id: String) -> (file: String, w: Double, h: Double)? {
        guard let i = CGImageSourceCreateThumbnailAtIndex(s, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: longest] as CFDictionary) else { return nil }
        let png = seeThrough(i), d = NSMutableData(); guard let o = CGImageDestinationCreateWithData(d, (png ? UTType.png : .jpeg).identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(o, i, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary); guard CGImageDestinationFinalize(o) else { return nil }
        var n = 1; while ["jpg", "png"].contains(where: { FileManager.default.fileExists(atPath: at("\(id).\(n).\($0)").path) }) { n += 1 }
        let f = "\(id).\(n).\(png ? "png" : "jpg")"; return Store.write(d as Data, f) ? (f, Double(i.width), Double(i.height)) : nil
    }
    private static func seeThrough(_ i: CGImage) -> Bool {
        if [.none, .noneSkipLast, .noneSkipFirst].contains(i.alphaInfo) { return false }
        let n = 96; var b = [UInt8](repeating: 0, count: n * n); return b.withUnsafeMutableBytes { p in guard let c = CGContext(data: p.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return false }; c.draw(i, in: CGRect(x: 0, y: 0, width: n, height: n)); return p.contains { $0 < 245 } }
    }
    /// 中間那一段，從上面數下來到哪裡才有東西（0～0.6）
    static func crown(_ i: CGImage) -> CGFloat {
        let n = 50; var b = [UInt8](repeating: 0, count: n * n); return b.withUnsafeMutableBytes { p in guard let c = CGContext(data: p.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue) else { return 0 }; c.draw(i, in: CGRect(x: 0, y: 0, width: n, height: n)); return CGFloat((0..<30).first { y in (23..<27).contains { p[y * n + $0] > 128 } } ?? 0) / CGFloat(n) }
    }
    /// 只解開畫面用得到的大小
    static func image(_ f: String, _ px: Int) -> CGImage? { CGImageSourceCreateWithURL(at(f) as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary).flatMap { CGImageSourceCreateThumbnailAtIndex($0, 0, [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceShouldCacheImmediately: true, kCGImageSourceThumbnailMaxPixelSize: px] as CFDictionary) } }
    static func data(_ f: String) -> Data? { try? Data(contentsOf: at(f)) }
    /// 拿掉的圖從現在起算一天才清，馬上復原還在
    static func touch(_ f: String) { try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: at(f).path) }
    static func there(_ f: String) -> Bool { !f.contains("/") && FileManager.default.fileExists(atPath: at(f).path) }

    /// 剪貼簿、拖進來的東西裡有哪些圖。同時有文字的（例如從 Excel 拷貝），照舊收文字
    static func read(_ p: NSPasteboard) -> [CGImageSource] {
        if let u = p.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true, .urlReadingContentsConformToTypes: [UTType.image.identifier]]) as? [URL], !u.isEmpty { return u.compactMap { CGImageSourceCreateWithURL($0 as CFURL, nil) } }
        if let s = p.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty, s.contains(where: \.isWhitespace) || !s.lowercased().hasPrefix("http") { return [] }
        for t in [NSPasteboard.PasteboardType("public.heic"), .init("public.jpeg"), .png, .tiff] { if let d = p.data(forType: t), let s = CGImageSourceCreateWithData(d as CFData, nil), CGImageSourceGetCount(s) > 0 { return [s] } }; return []
    }
    static let types: [NSPasteboard.PasteboardType] = [.fileURL, .png, .tiff, .init("public.jpeg"), .init("public.heic")] + NSFilePromiseReceiver.readableDraggedTypes.map { .init($0) }
}

/// 便簽上的一張圖。上面有個小東西釘著，釘著的圖佔住那幾行，拿下來就能到處放
@MainActor final class Photo: NSView {
    /// 圖的四周留給叉叉和把手，上面留給圖釘
    static let rim: CGFloat = 13, top: CGFloat = 34
    static func inner(_ f: CGRect) -> CGRect { CGRect(x: f.minX + rim, y: f.minY + top, width: f.width - rim * 2, height: f.height - rim - top) }
    static func outer(_ r: CGRect) -> CGRect { CGRect(x: r.minX - rim, y: r.minY - top, width: r.width + rim * 2, height: r.height + rim + top) }
    /// 照片的形狀：右下角往裡面翹 f，從離角落 n 的地方慢慢彎進去
    static func sheet(_ r: CGRect, _ k: CGFloat, _ f: CGFloat, _ n: CGFloat) -> CGPath {
        let p = CGMutablePath(), x = r.maxX, y = r.maxY, t: CGFloat = 0.8, a = f * t * t, q = y - n + n * 0.55 * 2 * t * (1 - t) + (n - f) * t * t   // 彎的那一段是二次曲線，快到角落時換成圓角
        p.move(to: CGPoint(x: r.midX, y: r.minY)); p.addArc(tangent1End: CGPoint(x: x, y: r.minY), tangent2End: CGPoint(x: x, y: y), radius: k); p.addLine(to: CGPoint(x: x, y: y - n)); p.addQuadCurve(to: CGPoint(x: x - a, y: q), control: CGPoint(x: x, y: y - n + n * 0.55 * t))
        p.addQuadCurve(to: CGPoint(x: x - (y - q), y: y - a), control: CGPoint(x: x - f, y: y - f)); p.addQuadCurve(to: CGPoint(x: x - n, y: y), control: CGPoint(x: x - n + n * 0.55 * t, y: y))
        p.addArc(tangent1End: CGPoint(x: r.minX, y: y), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: k); p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: x, y: r.minY), radius: k); p.closeSubpath(); return p
    }
    /// 角落平常翹多少、滑過去翹多少
    static let curl: (CGFloat, CGFloat) = (0.7, 1.1)
    /// 測試存圖時不等動畫
    static var still = false
    /// 影子往下。只有測試存圖時畫布是反的，才會改它
    static var down: CGFloat = -1
    /// 照片的白邊
    static let edge: CGFloat = 2.5
    unowned let page: Page; var pic: Rules.Pic { didSet { if pic != oldValue { speak(); ease() } } }
    private var image: CGImage?, px = 0, over = false, floating = false
    /// 釘好了幾成、角落翹多少、歪了幾成（滑過去就轉正，看得清楚），還有正在動的計時器
    private var held: CGFloat, crown: CGFloat = 0, corner = Photo.curl.0, skew: CGFloat = 1, tick: Timer?
    private var pin: Pin { Pin(rawValue: Rules.pin(pic.file))! }
    init(_ p: Page, _ c: Rules.Pic) { page = p; pic = c; held = c.line == nil ? 0 : 1; super.init(frame: .zero); addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self)); setAccessibilityElement(true); setAccessibilityRole(.image); speak() }
    required init?(coder: NSCoder) { nil }
    private func speak() { setAccessibilityLabel(T("picture")) }
    override var isFlipped: Bool { true }
    override var needsPanelToBecomeKey: Bool { false }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    var body: NSRect { Self.inner(bounds) }
    /// 圖釘在哪個高度。去背的圖上面常常是空的，要往下移到看得見的地方
    private var brow: CGFloat { body.minY + body.height * crown }
    /// 從那裡到便簽最上面還有多少，圖釘抬起來才不會被切掉
    private var room: CGFloat { max(0, min(Self.top, frame.minY + brow) - 2) }
    private var paw: NSRect { let f = pin.flat.offsetBy(dx: 0, dy: pin.pose(0, room: room).y); return pic.line != nil ? NSRect(x: bounds.midX - 14, y: brow - 11, width: 28, height: 24) : NSRect(x: bounds.midX + f.minX - 2, y: brow - f.maxY - 2, width: f.width + 4, height: f.height + 4) }
    private var cross: NSRect { NSRect(x: body.maxX - 10, y: body.minY - 8, width: 18, height: 18) }
    private var grip: NSRect { NSRect(x: body.maxX - 18, y: body.maxY - 18, width: 23, height: 23) }

    /// 收起來、藏起來時把圖放掉，不佔記憶體
    func sleep() { image = nil; px = 0 }
    /// 圖釘上下、角落翹起都慢慢變
    private func ease() {
        let to = (pic.line == nil ? CGFloat(0) : 1, over ? Self.curl.1 : Self.curl.0, over ? CGFloat(0) : 1); guard held != to.0 || corner != to.1 || skew != to.2 else { return }; needsDisplay = true
        if Self.still || window?.isVisible != true || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { tick?.invalidate(); tick = nil; (held, corner, skew) = to; return }; guard tick == nil else { return }; var last = CACurrentMediaTime()
        let t = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] t in MainActor.assumeIsolated {
            guard let self else { return t.invalidate() }; let now = CACurrentMediaTime(), d = min(0.05, now - last); last = now; func go(_ a: CGFloat, _ b: CGFloat, _ s: CGFloat) -> CGFloat { a < b ? min(b, a + d * s) : max(b, a - d * s) }
            self.held = go(self.held, self.pic.line == nil ? 0 : 1, 3.6); self.corner = go(self.corner, self.over ? Self.curl.1 : Self.curl.0, 3); self.skew = go(self.skew, self.over ? 0 : 1, 5.5); self.needsDisplay = true
            if self.held == (self.pic.line == nil ? 0 : 1), self.corner == (self.over ? Self.curl.1 : Self.curl.0), self.skew == (self.over ? 0 : 1) { t.invalidate(); self.tick = nil }
        } }; RunLoop.main.add(t, forMode: .common); tick = t
    }
    private func load() {
        let k = window?.backingScaleFactor ?? 2, need = Int((max(body.width, body.height) * k / 128).rounded(.up)) * 128; if image == nil || need > px || need * 2 < px { px = need; image = Pics.image(pic.file, need); if pic.file.hasSuffix(".png"), let image { crown = Pics.crown(image) } }
    }
    override func draw(_ r: NSRect) {
        guard let c = NSGraphicsContext.current?.cgContext else { return }; load(); let b = body, up: CGFloat = floating ? 1.5 : 1, line = b.insetBy(dx: Self.edge, dy: Self.edge), t = skew * skew * (3 - 2 * skew)
        c.translateBy(x: b.midX, y: b.midY); c.rotate(by: Rules.lean(pic.file, b.width, b.height) * t * .pi / 180); c.translateBy(x: -b.midX, y: -b.midY)
        func round(_ r: CGRect, _ k: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: k, cornerHeight: k, transform: nil) }
        /// 只投影子：y 往下多少、多散、多深
        func cast(_ y: CGFloat, _ blur: CGFloat, _ a: CGFloat, _ f: () -> Void) { c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: Self.down * y * up), blur: blur * up, color: CGColor(gray: 0, alpha: a)); f(); c.restoreGState() }
        func paint() { if let image { c.interpolationQuality = .high; c.translateBy(x: b.minX, y: b.maxY); c.scaleBy(x: 1, y: -1); c.draw(image, in: CGRect(origin: .zero, size: b.size)) } }
        let sticker = pic.file.hasSuffix(".png"), f = corner, tint = page.cat.collar
        if sticker { cast(1.8, 4.5, 0.3, paint) } else {   // 去背的圖照它的形狀；其他的像一張沖好的照片：細白邊，上面釘住、下面微微翹起，所以影子在下半截比較重
            let paper = Self.sheet(b, 4, f, 16), tip = CGPoint(x: b.maxX - f, y: b.maxY - f)
            c.setFillColor(.white); cast(3, 6.5, 0.3) { c.addPath(round(CGRect(x: b.minX + 4, y: b.midY, width: b.width - 14, height: b.height / 2 - 1), 3)); c.fillPath() }
            // 右下角像貼紙一樣微微翹起，底下露出一點影子
            let under = CGMutablePath(); under.move(to: CGPoint(x: b.maxX, y: b.maxY - 13)); under.addArc(tangent1End: CGPoint(x: b.maxX, y: b.maxY), tangent2End: CGPoint(x: b.minX, y: b.maxY), radius: 5); under.addLine(to: CGPoint(x: b.maxX - 13, y: b.maxY)); under.addLine(to: CGPoint(x: b.maxX - 12, y: b.maxY - 12)); under.closeSubpath()
            c.saveGState(); c.setShadow(offset: .zero, blur: 2, color: CGColor(gray: 0, alpha: 0.22)); c.addPath(under); c.setFillColor(CGColor(gray: 0.74, alpha: 1)); c.fillPath(); c.restoreGState()
            c.setFillColor(.white); cast(0.8, 2.2, 0.24) { c.addPath(paper); c.fillPath() }
            c.saveGState(); c.addPath(paper); c.clip(); c.saveGState(); c.addPath(Self.sheet(line, 2, f, 16 - Self.edge)); c.clip(); paint(); c.restoreGState()
            c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: [CGColor(gray: 0, alpha: 0), CGColor(gray: 0, alpha: 0.035), CGColor(gray: 1, alpha: 0.2)] as CFArray, locations: [0, 0.5, 1])!, start: CGPoint(x: tip.x - 8, y: tip.y - 8), end: tip, options: []); c.restoreGState()
        }
        if held > 0 || over {   // 釘著：夾住、戳進去；沒釘：滑過去才看得到，整個浮在上面
            let q = pin.pose(held, room: room), high = 1 - held; c.saveGState(); c.translateBy(x: b.midX, y: brow - q.y); c.scaleBy(x: 1, y: -1); c.rotate(by: q.a)
            pin.draw(c, page.cat, behind: q.held ? CGRect(x: -b.width / 2, y: -b.height - q.y, width: b.width, height: b.height) : nil, shadow: (Self.down * (1 + 2 * high), 2 + 3 * high, 0.35)); c.restoreGState()
        }
        guard over else { return }
        // 叉叉是白底一圈項圈色
        func shade(_ f: () -> Void) { c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: Self.down), blur: 2, color: CGColor(gray: 0, alpha: 0.35)); c.beginTransparencyLayer(auxiliaryInfo: nil); f(); c.endTransparencyLayer(); c.restoreGState() }
        let x = CGPoint(x: cross.midX, y: cross.midY), o = CGRect(x: x.x - 7.5, y: x.y - 7.5, width: 15, height: 15); c.setLineCap(.round); c.setStrokeColor(tint); shade { c.setFillColor(.white); c.fillEllipse(in: o); c.setLineWidth(1.8); c.strokeEllipse(in: o.insetBy(dx: 0.9, dy: 0.9)) }
        for s in [CGFloat(-1), 1] { c.move(to: CGPoint(x: x.x - 2.2, y: x.y - 2.2 * s)); c.addLine(to: CGPoint(x: x.x + 2.2, y: x.y + 2.2 * s)) }; c.setLineWidth(1.6); c.strokePath()
        let g = CGMutablePath(), n = 4.5 + (sticker ? 0 : f)   // 拉右下角改大小：兩條斜線，描白邊
        for d in [CGFloat(4.5), 9.5] { g.move(to: CGPoint(x: b.maxX - n - d, y: b.maxY - n)); g.addLine(to: CGPoint(x: b.maxX - n, y: b.maxY - n - d)) }
        shade { for (k, w) in [(CGColor.white, CGFloat(4)), (tint, 1.8)] { c.addPath(g); c.setStrokeColor(k); c.setLineWidth(w); c.strokePath() } }
    }

    // MARK: 滑鼠

    func hover(_ on: Bool) { guard on != over else { return }; over = on; needsDisplay = true; ease() }
    override func mouseEntered(with e: NSEvent) { mouseMoved(with: e) }
    override func mouseExited(with e: NSEvent) { hover(false); toolTip = nil }
    override func mouseMoved(with e: NSEvent) {
        let p = convert(e.locationInWindow, from: nil); hover(body.insetBy(dx: -Self.rim, dy: -Self.rim).contains(p) || paw.contains(p)); guard touches(p) else { toolTip = nil; return }
        if grip.contains(p) { NSCursor.frameResize(position: .bottomRight, directions: .all).set(); toolTip = nil } else if cross.contains(p) { NSCursor.pointingHand.set(); toolTip = T("picDelete") } else if paw.contains(p) { NSCursor.pointingHand.set(); toolTip = pic.line == nil ? T("pin") : T("unpin") } else { NSCursor.openHand.set(); toolTip = nil }
    }
    override func cursorUpdate(with e: NSEvent) {}
    private func touches(_ q: NSPoint) -> Bool { body.contains(q) || (pic.line != nil || over) && paw.contains(q) || cross.contains(q) || grip.contains(q) }
    override func hitTest(_ p: NSPoint) -> NSView? { !isHidden && touches(convert(p, from: superview)) ? self : nil }
    private func spot() -> NSPoint { page.convert(window!.convertPoint(fromScreen: Sheet.mouse()), from: nil) }
    override func mouseDown(with e: NSEvent) {
        Pens.hide(); page.tidy(); let p = convert(e.locationInWindow, from: nil), a = page.convert(e.locationInWindow, from: nil), was = body.size, at = frame, resizing = grip.contains(p), pressed = [cross, paw].first { $0.contains(p) }; var moved = false, w = was.width, d = CGPoint.zero
        while let n = window?.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            let m = spot(); d = CGPoint(x: m.x - a.x, y: m.y - a.y); if hypot(d.x, d.y) > 3 { moved = true }
            if moved, resizing {   // 右下角：等比例。拉到快滿時剛好滿
                let most = page.wide - (pic.line == nil ? min(pic.x, page.wide - Rules.picLeast) : 0); w = min(most, max(Rules.picLeast, was.width + (d.x + d.y * was.width / was.height) / 2)); if most - w < 6 { w = most }; page.resize(self, w)
            } else if moved, pressed == nil { if !floating { floating = true; superview?.addSubview(self); NSCursor.closedHand.set() }; page.carry(self, to: CGPoint(x: at.minX + d.x, y: at.minY + d.y)) }
            if n.type == .leftMouseUp { break }
        }
        let end = floating; floating = false; needsDisplay = true
        if moved, resizing { page.resized(self, w) } else if end { page.drop(self) } else if !moved, cross.contains(p) { page.remove(self) } else if !moved, paw.contains(p) { page.pin(self) } else if !moved, e.clickCount == 2 { page.widen(self) }
    }
    override func menu(for e: NSEvent) -> NSMenu? {
        let m = NSMenu(); func add(_ s: String, _ a: Selector) { m.addItem(withTitle: s, action: a, keyEquivalent: "").target = self }
        add(pic.line == nil ? T("pin") : T("unpin"), #selector(turn)); add(T("picWide"), #selector(widen)); m.addItem(.separator()); add(T("picCopy"), #selector(copyIt)); add(T("picDelete"), #selector(away)); return m
    }
    @objc private func turn() { page.pin(self) }
    @objc private func widen() { page.widen(self) }
    @objc private func away() { page.remove(self) }
    @objc private func copyIt() { if let d = Pics.data(pic.file), let i = NSImage(data: d) { NSPasteboard.general.clearContents(); NSPasteboard.general.writeObjects([i]) } }
}

/// 圖片放在哪一行、佔幾行。位置從文字的左上角算
extension Page {
    /// 文字有多寬
    var wide: CGFloat { max(Rules.picLeast, bounds.width - Page.inset.width * 2) }
    /// 便簽比圖窄的時候，圖跟著縮
    private func size(_ p: Rules.Pic) -> CGSize { let k = min(1, wide / max(1, p.w)); return CGSize(width: p.w * k, height: p.h * k) }
    private func pinned(_ n: Int, _ last: Int) -> [Int] { pics.indices.filter { pics[$0].line.map { min($0, last) == n } == true } }
    private static func lines(_ s: String) -> Int { s.utf16.reduce(0) { $0 + ($1 == 10 ? 1 : 0) } }

    /// 每一行下面要留多高
    func measure() {
        gaps = [:]; guard !pics.isEmpty else { return }; let last = Self.lines(string), t = string as NSString; var i = 0
        for n in 0...last { let e = Rules.lineEnd(t, i), l = pinned(n, last); if !l.isEmpty { gaps[e] = CGFloat(Rules.flow(l.map { let z = size(pics[$0]); return (z.width, z.height) }, wide, row).rows) * row }; i = e + 1 }
    }
    /// 第 n 行文字的下緣（不含圖），e 是那一行的尾巴
    private func bottom(_ e: Int) -> CGFloat {
        guard let l = layoutManager else { return 0 }; let t = string as NSString
        if e == t.length, e == 0 || t.character(at: e - 1) == 10 { return l.extraLineFragmentRect.minY + row }
        return l.lineFragmentRect(forGlyphAt: l.glyphIndexForCharacter(at: e == t.length ? e - 1 : e), effectiveRange: nil).minY + row
    }
    /// 每一行的下緣
    private var bottoms: [CGFloat] { let t = string as NSString; var i = 0, out: [CGFloat] = []; repeat { let e = Rules.lineEnd(t, i); out.append(bottom(e)); i = e + 1 } while i <= t.length; return out }
    /// 最後一行（含下面的圖）的下緣
    var end: CGFloat { guard let l = layoutManager, let c = textContainer else { return 0 }; l.ensureLayout(for: c); let n = (string as NSString).length; return bottom(n) + (gaps[n] ?? 0) }

    /// 重新留位子、把圖擺好
    func arrange() {
        guard let l = layoutManager, let c = textContainer else { return }
        photos = photos.filter { v in if pics.contains(where: { $0.file == v.pic.file }) { return true }; v.removeFromSuperview(); return false }
        guard !pics.isEmpty || laid != [:] else { deep = 0; return }
        measure(); if laid != gaps { laid = gaps; l.invalidateLayout(forCharacterRange: NSRange(location: 0, length: (string as NSString).length), actualCharacterRange: nil) }
        l.ensureLayout(for: c); let o = textContainerOrigin, b = bottoms, last = b.count - 1; var low: CGFloat = 0
        for n in 0...last {
            let g = pinned(n, last); guard !g.isEmpty else { continue }; let z = g.map { size(pics[$0]) }, f = Rules.flow(z.map { ($0.width, $0.height) }, wide, row)
            for (k, i) in g.enumerated() { put(pics[i], CGRect(x: f.at[k].x, y: b[n] + f.at[k].y, width: z[k].width, height: z[k].height), o) }; low = max(low, b[n] + CGFloat(f.rows) * row)
        }
        for p in pics where p.line == nil { let z = size(p), r = CGRect(x: min(max(0, p.x), wide - z.width), y: max(0, p.y), width: z.width, height: z.height); put(p, r, o); low = max(low, r.maxY + 4) }
        deep = pics.isEmpty ? 0 : low + Page.inset.height * 2; needsDisplay = true
    }
    private func put(_ p: Rules.Pic, _ r: CGRect, _ o: NSPoint) {
        let v = photos.first { $0.pic.file == p.file } ?? { let v = Photo(self, p); photos.append(v); addSubview(v); return v }(); v.pic = p
        let f = Photo.outer(r.offsetBy(dx: o.x, dy: o.y)); if v.frame != f { v.frame = f }; v.needsDisplay = true
    }

    /// 圖有變動：可以復原
    private func set(_ new: [Rules.Pic]) {
        guard new != pics else { return arrange() }; let old = pics; breakUndoCoalescing(); undoManager?.registerUndo(withTarget: self) { p in p.set(old.filter { Pics.there($0.file) }) }; for p in old where !new.contains(where: { $0.file == p.file }) { Pics.touch(p.file) }; pics = new; arrange(); fit(); changed()
    }
    private func edit(_ v: Photo, _ f: (inout Rules.Pic) -> Void) { var l = pics; if let i = l.firstIndex(where: { $0.file == v.pic.file }) { f(&l[i]); set(l) } }

    /// 放幾張圖進來：釘在 line 那一行下面，沒說就是游標這一行
    @discardableResult func add(_ s: [CGImageSource], line: Int? = nil) -> Bool {
        let t = string as NSString, n = line ?? Self.lines(t.substring(to: NSMaxRange(selectedRange()))); var l = pics
        for x in s { guard let k = Pics.keep(x, owner) else { continue }; let w = max(Rules.picLeast, min(s.count > 1 ? (wide - Rules.picGap) / 2 : wide, k.w / 2, 180 * k.w / k.h)); l.append(.init(file: k.file, w: w, h: w * k.h / k.w, line: n)) }
        guard l.count > pics.count else { NSSound.beep(); return false }; let new = l.last!.file; set(l); grew(); if let v = photos.first(where: { $0.pic.file == new }) { scrollToVisible(v.frame) }; return true
    }
    func remove(_ v: Photo) { set(pics.filter { $0.file != v.pic.file }) }
    /// 拿下釘子：留在原地，下面的字補上來。再點一下釘回最近的一行
    func pin(_ v: Photo) {
        let r = Photo.inner(v.frame), o = textContainerOrigin
        edit(v) { if $0.line == nil { $0.line = near(r.minY - o.y); $0.x = 0; $0.y = 0 } else { $0.line = nil; $0.w = r.width; $0.h = r.height; $0.x = r.minX - o.x; $0.y = r.minY - o.y } }
    }
    private func near(_ y: CGFloat) -> Int { bottoms.enumerated().min { abs($0.1 - y) < abs($1.1 - y) }?.0 ?? 0 }
    func resize(_ v: Photo, _ w: CGFloat) { guard let i = pics.firstIndex(where: { $0.file == v.pic.file }) else { return }; if before == nil { before = CGSize(width: pics[i].w, height: pics[i].h) }; pics[i].h = pics[i].h * w / pics[i].w; pics[i].w = w; arrange(); fit() }
    /// 拉完了：從原本的大小算一步，才能一次復原
    func resized(_ v: Photo, _ w: CGFloat) { let new = pics; if let i = pics.firstIndex(where: { $0.file == v.pic.file }), let was = before { pics[i].w = was.width; pics[i].h = was.height }; before = nil; set(new) }
    /// 按兩下：佔滿寬度；已經滿了就回到剛剛的大小
    func widen(_ v: Photo) { let full = v.pic.w >= wide - 1, w = full ? small[v.pic.file] ?? wide / 2 : wide; if !full { small[v.pic.file] = v.pic.w }; edit(v) { $0.h = $0.h * w / $0.w; $0.w = w; if $0.line == nil { $0.x = min($0.x, wide - w) } } }
    /// 拖著走。釘著的圖會換到別行，畫一條線告訴你放開會在哪一行下面
    func carry(_ v: Photo, to p: CGPoint) {
        let o = textContainerOrigin, z = v.body.size, r = CGRect(x: min(max(o.x, p.x + Photo.rim), o.x + wide - z.width), y: min(max(o.y, p.y + Photo.top), max(bounds.height, visibleRect.maxY) - z.height * 0.4), width: z.width, height: z.height)
        v.setFrameOrigin(NSPoint(x: r.minX - Photo.rim, y: r.minY - Photo.top)); aim = v.pic.line == nil ? nil : near(r.minY - o.y); needsDisplay = true; if v.pic.line != nil { v.alphaValue = 0.8 }
    }
    func drop(_ v: Photo) {
        let r = Photo.inner(v.frame), o = textContainerOrigin; v.alphaValue = 1; guard let n = aim else { return edit(v) { $0.w = r.width; $0.h = r.height; $0.x = r.minX - o.x; $0.y = r.minY - o.y } }
        aim = nil; var l = pics; guard let i = l.firstIndex(where: { $0.file == v.pic.file }) else { return }; var p = l.remove(at: i); p.line = n
        let at = l.firstIndex { q in q.line == n && photos.first { $0.pic.file == q.file }.map { $0.frame.midX > r.midX } == true } ?? l.count; l.insert(p, at: at); set(l)   // 同一行有好幾張，照左右排
    }
    /// 拖著的圖會落在哪裡
    func drawAim(_ c: CGContext) {
        guard let aim, aim < bottoms.count else { return }; let y = textContainerOrigin.y + bottoms[aim] + 1, x = Page.inset.width; c.setStrokeColor(cat.collar); c.setLineWidth(2.5); c.setLineCap(.round); c.move(to: CGPoint(x: x, y: y)); c.addLine(to: CGPoint(x: x + wide, y: y)); c.strokePath()
    }

    // MARK: 拖進來、貼上

    override var acceptableDragTypes: [NSPasteboard.PasteboardType] { super.acceptableDragTypes + Pics.types }
    private func has(_ i: NSDraggingInfo) -> Bool { i.draggingSource as? NSView !== self && (i.draggingPasteboard.canReadObject(forClasses: [NSFilePromiseReceiver.self], options: nil) || !Pics.read(i.draggingPasteboard).isEmpty) }
    private func over(_ i: NSDraggingInfo) -> NSDragOperation { aim = near(convert(i.draggingLocation, from: nil).y - textContainerOrigin.y); needsDisplay = true; return .copy }
    override func draggingEntered(_ i: NSDraggingInfo) -> NSDragOperation { bringing = has(i); return bringing ? over(i) : super.draggingEntered(i) }
    override func draggingUpdated(_ i: NSDraggingInfo) -> NSDragOperation { bringing ? over(i) : super.draggingUpdated(i) }
    override func draggingExited(_ i: NSDraggingInfo?) { aim = nil; needsDisplay = true; super.draggingExited(i) }
    override func prepareForDragOperation(_ i: NSDraggingInfo) -> Bool { bringing || super.prepareForDragOperation(i) }
    override func performDragOperation(_ i: NSDraggingInfo) -> Bool {
        guard bringing else { return super.performDragOperation(i) }; let n = aim; aim = nil; bringing = false; needsDisplay = true; let l = Pics.read(i.draggingPasteboard); if !l.isEmpty { return add(l, line: n) }
        // 「照片」App 拖出來的是「等一下才給檔案」：先放在自己的暫存資料夾，收進便簽就刪掉
        guard let r = i.draggingPasteboard.readObjects(forClasses: [NSFilePromiseReceiver.self]) as? [NSFilePromiseReceiver], !r.isEmpty else { return false }
        let d = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory); try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true); var left = r.reduce(0) { $0 + max(1, $1.fileTypes.count) }
        for x in r { x.receivePromisedFiles(atDestination: d, options: [:], operationQueue: .main) { u, e in MainActor.assumeIsolated {
            if e == nil, let s = CGImageSourceCreateWithURL(u as CFURL, nil) { self.add([s], line: n) }; try? FileManager.default.removeItem(at: u); left -= 1; if left <= 0 { try? FileManager.default.removeItem(at: d) } } } }
        return true
    }
    override func concludeDragOperation(_ i: NSDraggingInfo?) { if photos.isEmpty { super.concludeDragOperation(i) } }

    /// 文字和圖一起：貼到「備忘錄」、「郵件」這類地方，圖也在
    var rich: NSAttributedString {
        let out = NSMutableAttributedString(), l = Rules.forCopy(string).components(separatedBy: "\n"), a: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 13)]
        func pic(_ i: Int) { guard let d = Pics.data(pics[i].file) else { return }; let w = FileWrapper(regularFileWithContents: d); w.preferredFilename = "\(i + 1).\((pics[i].file as NSString).pathExtension)"; out.append(NSAttributedString(string: "\n", attributes: a)); out.append(NSAttributedString(attachment: NSTextAttachment(fileWrapper: w))) }
        for (n, x) in l.enumerated() { out.append(NSAttributedString(string: (n > 0 ? "\n" : "") + x, attributes: a)); pinned(n, l.count - 1).forEach(pic) }; pics.indices.filter { pics[$0].line == nil }.forEach(pic); return out
    }
    func copyAll() {
        let p = NSPasteboard.general; if string.allSatisfy(\.isWhitespace), pics.count == 1, let i = Pics.data(pics[0].file).flatMap(NSImage.init(data:)) { p.clearContents(); p.writeObjects([i]); return }
        p.clearContents(); if !pics.isEmpty { let r = rich; if let d = r.rtfd(from: NSRange(location: 0, length: r.length), documentAttributes: [:]) { p.setData(d, forType: .rtfd) } }; p.setString(Rules.forCopy(string), forType: .string)
    }
}
