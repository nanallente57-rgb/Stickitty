// swift draw.swift <輸出資料夾>：icon.png（Mac，1024）、Stickitty.ico（Windows，沒有底板，白貓加黑色勾線）
import AppKit
func rgb(_ h: Int, _ a: CGFloat = 1) -> CGColor { CGColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a) }
typealias P = CGPoint
/// 左半邊的曲線，右半邊照鏡子。每一點進出的方向都對齊，所以整圈沒有轉角
func smooth(_ start: P, _ seg: [(P, P, P)]) -> CGPath {
    let p = CGMutablePath(), at = [start] + seg.map { $0.2 }; func f(_ q: P) -> P { P(x: 100 - q.x, y: q.y) }
    p.move(to: start); for s in seg { p.addCurve(to: s.2, control1: s.0, control2: s.1) }; for (i, s) in seg.enumerated().reversed() { p.addCurve(to: f(at[i]), control1: f(s.1), control2: f(s.0)) }; p.closeSubpath(); return p
}
/// 貓臉，畫在 100×100 的格子裡，左下角起算：上面兩個角直接長成耳朵（和 Caterpret 同一種輪廓）。下巴 → 圓角 → 臉側 → 耳朵 → 頭頂
let cat = smooth(P(x: 50, y: 8), [(P(x: 43, y: 8), P(x: 37, y: 8), P(x: 30, y: 8)), (P(x: 12, y: 8), P(x: 3, y: 17), P(x: 3, y: 34)), (P(x: 3, y: 50), P(x: 3, y: 65), P(x: 3, y: 81)), (P(x: 3, y: 92.4), P(x: 10.8, y: 95.4), P(x: 19, y: 90)), (P(x: 31, y: 82), P(x: 35.5, y: 78.5), P(x: 50, y: 78.5))])
let ink = rgb(0x3D4054)
/// 白貓：一隻眼睛是沒做完的圓圈，一隻是打勾，同一種線條
/// line：輪廓的勾線，0 是不要；bold：小尺寸時五官加粗
func face(_ c: CGContext, _ r: CGRect, shadow: Bool, line: CGFloat = 0, bold: CGFloat = 1) {
    c.saveGState(); c.translateBy(x: r.minX, y: r.minY); c.scaleBy(x: r.width / 100, y: r.height / 100)
    c.saveGState(); if shadow { c.setShadow(offset: CGSize(width: 0, height: -r.width * 0.02), blur: r.width * 0.05, color: rgb(0x8A3E10, 0.38)) }; c.addPath(cat); c.setFillColor(rgb(0xFFFDF8)); c.fillPath(); c.restoreGState()
    c.setLineCap(.round); c.setLineJoin(.round); c.setStrokeColor(ink); if line > 0 { c.setLineWidth(line); c.addPath(cat); c.strokePath() }; c.setLineWidth(5.6 * bold); let y: CGFloat = 48, R: CGFloat = 8.8
    c.strokeEllipse(in: CGRect(x: 28.5 - R, y: y - R, width: R * 2, height: R * 2)); c.strokePath()
    c.move(to: P(x: 62.3, y: y - 0.6)); c.addCurve(to: P(x: 69.9, y: y - 7), control1: P(x: 64.1, y: y - 2.8), control2: P(x: 67.1, y: y - 8.6)); c.addCurve(to: P(x: 81.5, y: y + 7.6), control1: P(x: 72.7, y: y - 5.4), control2: P(x: 77.1, y: y + 3.4)); c.strokePath()
    // 嘴：淺淺的貓嘴，右邊長一點、往打勾那隻眼睛翹
    let m = CGMutablePath(), x: CGFloat = 49.2, b: CGFloat = 31.5; m.move(to: P(x: x - 8.6, y: b + 1.4)); m.addCurve(to: P(x: x, y: b), control1: P(x: x - 7.4, y: b - 4.4), control2: P(x: x - 1, y: b - 4.4))
    m.addCurve(to: P(x: x + 9.8, y: b + 3.2), control1: P(x: x + 1.2, y: b - 5), control2: P(x: x + 8.4, y: b - 5)); c.setLineWidth(3.6 * bold); c.addPath(m); c.strokePath()
    c.restoreGState()
}
/// Mac：橘色圓角底板，1024 裡的 824
func plate(_ c: CGContext, _ r: CGRect) {
    let k = r.width / 1024, b = r.insetBy(dx: 100 * k, dy: 100 * k), p = CGPath(roundedRect: b, cornerWidth: 186 * k, cornerHeight: 186 * k, transform: nil), top = rgb(0xFFC983), low = rgb(0xFF9E4A)
    c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -8 * k), blur: 24 * k, color: CGColor(gray: 0, alpha: 0.26)); c.addPath(p); c.setFillColor(low); c.fillPath(); c.restoreGState()
    c.saveGState(); c.addPath(p); c.clip(); c.drawLinearGradient(CGGradient(colorsSpace: nil, colors: [top, low] as CFArray, locations: [0, 1])!, start: P(x: b.midX, y: b.maxY), end: P(x: b.midX, y: b.minY), options: []); c.restoreGState()
    face(c, b.insetBy(dx: 98 * k, dy: 98 * k), shadow: true)
}
/// Windows：每個尺寸各畫一次，越小線越粗，才看得清楚
func bare(_ n: Int) -> CGContext {
    let c = canvas(n), w = CGFloat(n), px = 100 / w, line = max(4.6, min(px * 1.05, 6.6)), m = line / 2 - 2.6; face(c, CGRect(x: m / 100 * w, y: m / 100 * w, width: w * (1 - m / 50), height: w * (1 - m / 50)), shadow: false, line: line, bold: n < 28 ? 1.18 : 1); return c
}
func canvas(_ n: Int) -> CGContext { let c = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!; c.interpolationQuality = .high; return c }
func png(_ i: CGImage) -> Data { NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])! }
let out = URL(fileURLWithPath: CommandLine.arguments[1]); let mac = canvas(1024); plate(mac, CGRect(x: 0, y: 0, width: 1024, height: 1024)); try! png(mac.makeImage()!).write(to: out.appendingPathComponent("icon.png"))

// .ico：小的用最傳統的點陣格式，256 才用 PNG
func le(_ v: Int, _ n: Int) -> Data { Data((0..<n).map { UInt8(v >> ($0 * 8) & 255) }) }
let sizes = [16, 20, 24, 32, 40, 48, 64, 256]; var head = le(0, 2) + le(1, 2) + le(sizes.count, 2), body = Data()
for n in sizes {
    let c = bare(n); var d = Data()
    if n == 256 { d = png(c.makeImage()!) } else {
        let p = c.data!.assumingMemoryBound(to: UInt8.self), row = (n + 31) / 32 * 4; d = le(40, 4) + le(n, 4) + le(n * 2, 4) + le(1, 2) + le(32, 2) + le(0, 4) + le(n * n * 4 + row * n, 4) + le(0, 16)
        for y in (0..<n).reversed() { for x in 0..<n { let q = p + (y * n + x) * 4, a = Int(q[3]); for i in [2, 1, 0] { d.append(a == 0 ? 0 : UInt8(min(255, (Int(q[i]) * 255 + a / 2) / a))) }; d.append(UInt8(a)) } }
        for y in (0..<n).reversed() { var m = [UInt8](repeating: 0, count: row); for x in 0..<n where p[(y * n + x) * 4 + 3] == 0 { m[x / 8] |= 0x80 >> UInt8(x % 8) }; d.append(contentsOf: m) }
    }
    head += le(n % 256, 1) + le(n % 256, 1) + le(0, 2) + le(1, 2) + le(32, 2) + le(d.count, 4) + le(6 + 16 * sizes.count + body.count, 4); body += d
}
try! (head + body).write(to: out.appendingPathComponent("Stickitty.ico"))
