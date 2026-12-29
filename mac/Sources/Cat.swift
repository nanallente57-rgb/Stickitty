import AppKit
import SwiftUI

/// 六種貓：紙就是牠的毛色。畫法取自 Nyanshot 的便利貼貓
enum Cat: String, CaseIterable, Codable {
    case white, orange, calico, grey, black, siamese   // 會存進檔案，別改名
    private static func c(_ h: Int) -> CGColor { CGColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
    private var n: Int { Self.allCases.firstIndex(of: self)! }
    @MainActor var name: String { T("cat." + rawValue) }
    var paper: CGColor { Self.c([0xFFFEFB, 0xFFD9A8, 0xFFFBF3, 0xD3D9E2, 0x3E4049, 0xF7EBDB][n]) }
    var inner: CGColor { Self.c([0xFFB8A8, 0xFFB39A, 0xFFB8A8, 0xF3B9BC, 0x8C6A72, 0xC79A8C][n]) }   // 耳朵裡面
    var mark: CGColor { Self.c([0, 0xF2A355, 0xF2A65E, 0x9FA9B8, 0, 0x7A5A4C][n]) }                   // 花紋
    var ink: CGColor { self == .black ? Self.c(0xF6E7B4) : Shape.ink }
    var collar: CGColor { Self.c([0xFF7A59, 0x4FA3A0, 0x5B8DD9, 0xE8798F, 0xFF7A59, 0x5B8DD9][n]) }
    /// 選中框、圖示、文字用的強調色：這隻貓的項圈。當字看時淺色底要深一點、深色底要亮一點
    var accent: Color { Color(cgColor: collar) }
    var tint: Color { let c = NSColor(cgColor: collar)!; return Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? c.blended(withFraction: 0.18, of: .white)! : c.blended(withFraction: 0.18, of: .black)! }) }
    var words: CGColor { self == .black ? CGColor(gray: 1, alpha: 0.72) : CGColor(gray: self == .white ? 0.48 : 0.36, alpha: 1) }
    /// 輪流換
    static func next(after c: Cat?) -> Cat { guard let c else { return .orange }; return allCases[(c.n + 1) % allCases.count] }
}

enum Shape {
    /// 一個腳印，腳趾朝上，中心在原點
    static let paw: CGPath = {
        let p = CGMutablePath(); p.move(to: CGPoint(x: 0, y: 0.7))
        p.addCurve(to: CGPoint(x: 3.5, y: -3.1), control1: CGPoint(x: 1.7, y: 0.7), control2: CGPoint(x: 3.2, y: -1.4)); p.addCurve(to: CGPoint(x: 0, y: -4.3), control1: CGPoint(x: 3.9, y: -5.4), control2: CGPoint(x: 1.6, y: -4.7))
        p.addCurve(to: CGPoint(x: -3.5, y: -3.1), control1: CGPoint(x: -1.6, y: -4.7), control2: CGPoint(x: -3.9, y: -5.4)); p.addCurve(to: CGPoint(x: 0, y: 0.7), control1: CGPoint(x: -3.2, y: -1.4), control2: CGPoint(x: -1.7, y: 0.7)); p.closeSubpath()
        for (x, y, a) in [(-4.4, 0.5, 0.45), (-1.65, 3.2, 0.12), (1.65, 3.2, -0.12), (4.4, 0.5, -0.45)] as [(CGFloat, CGFloat, CGFloat)] { p.addEllipse(in: CGRect(x: -1.15, y: -1.6, width: 2.3, height: 3.2), transform: CGAffineTransform(translationX: x, y: y).rotated(by: a)) }
        return p
    }()
    /// 貓頭多大（1＝原始大小）；展開和收起來一樣大，收起來時貓就像留在原地
    static let k: CGFloat = 0.52
    static let ear = (28 * k).rounded(.up), strip = (34 * k).rounded(), edge: CGFloat = 5, round: CGFloat = 16
    static let ink = CGColor(srgbRed: 0.24, green: 0.25, blue: 0.33, alpha: 1)
    /// 收起來時視窗的大小：耳尖到鈴鐺
    static let headSize = CGSize(width: (90 * k).rounded(.up), height: ear + (44.5 * k).rounded(.up)), headTop = (44.5 * k).rounded(.up)

    /// 頂點加圓角半徑，圍成一圈
    static func loop(_ q: [(x: CGFloat, y: CGFloat, r: CGFloat)]) -> CGPath {
        let p = CGMutablePath(), n = q.count; p.move(to: CGPoint(x: (q[n - 1].x + q[0].x) / 2, y: (q[n - 1].y + q[0].y) / 2))
        for i in 0..<n { let a = q[i], b = q[(i + 1) % n]; p.addArc(tangent1End: CGPoint(x: a.x, y: a.y), tangent2End: CGPoint(x: b.x, y: b.y), radius: a.r) }
        p.closeSubpath(); return p
    }
    /// 整張便簽的外框；t 是紙的上緣，耳朵再往上
    static func outline(_ w: CGFloat, _ t: CGFloat) -> CGPath {
        loop([(0, t - 8 * k, 30 * k), (10 * k, t + 29 * k, 6.5 * k), (36 * k, t + 7 * k, 7 * k), (54 * k, t + 7 * k, 7 * k), (80 * k, t + 29 * k, 6.5 * k), (90 * k, t, 9 * k), (w, t, round), (w, 0, round), (0, 0, round)])
    }
    /// 只剩貓頭的外框（原始大小，兩耳之間往下 7 是 0）
    static let head = loop([(0, -8, 30), (10, 29, 6.5), (36, 7, 7), (54, 7, 7), (80, 29, 6.5), (90, -8, 30), (90, -35, 24), (0, -35, 24)])
    static func head(at p: CGPoint, _ k: CGFloat) -> CGPath { var t = CGAffineTransform(translationX: p.x, y: p.y).scaledBy(x: k, y: k); return head.copy(using: &t)! }

    /// 一張臉。原點在紙的上緣最左邊，裡面照原始大小畫，最後一起縮；右眼另外拿著，好讓牠眨眼
    static func face(_ cat: Cat, _ k: CGFloat, alone: Bool = false) -> (CALayer, eye: CAShapeLayer) {
        let all = CALayer(), m: CGFloat = 45, y: CGFloat = -12
        all.anchorPoint = .zero; all.setAffineTransform(CGAffineTransform(scaleX: k, y: k))
        func add(_ p: CGPath, fill: CGColor? = nil, line: CGColor? = nil, _ w: CGFloat = 1.4) -> CAShapeLayer {
            let l = CAShapeLayer(); l.path = p; l.fillColor = fill; l.strokeColor = line; l.lineWidth = w; l.lineCap = .round; l.lineJoin = .round; all.addSublayer(l); return l
        }
        let ink = cat.ink
        // 花紋只長在貓頭的範圍裡
        let coat = CALayer(), clip = CAShapeLayer(); clip.path = alone ? head : loop([(0, -8, 30), (10, 29, 6.5), (36, 7, 7), (54, 7, 7), (80, 29, 6.5), (90, 0, 9), (90, -34, 0.1), (0, -34, 0.1)]); coat.mask = clip; all.addSublayer(coat)
        func spot(_ p: CGPath, _ c: CGColor) { let l = CAShapeLayer(); l.path = p; l.fillColor = c; coat.addSublayer(l) }
        func stripe(_ a: CGPoint, _ b: CGPoint) { let l = CAShapeLayer(), p = CGMutablePath(); p.move(to: a); p.addLine(to: b); l.path = p; l.fillColor = nil; l.strokeColor = cat.mark; l.lineWidth = 3.4; l.lineCap = .round; coat.addSublayer(l) }
        func oval(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: x, y: y, width: w, height: h), transform: nil) }
        switch cat {
        case .orange, .grey: stripe(CGPoint(x: m, y: 6), CGPoint(x: m, y: -1)); for s in [CGFloat(-1), 1] { stripe(CGPoint(x: m + s * 7.5, y: 6), CGPoint(x: m + s * 7, y: 0.5)) }
        case .calico: spot(oval(-6, -9, 40, 44), cat.mark); spot(oval(58, -1, 40, 40), CGColor(srgbRed: 0.33, green: 0.32, blue: 0.36, alpha: 1))
        case .siamese: for s in [CGFloat(-1), 1] { spot(oval(m + s * 35 - 15, 3, 30, 40), cat.mark) }; spot(oval(m - 12, y - 14, 24, 19), cat.mark.copy(alpha: 0.32)!)
        default: break
        }
        for s in [CGFloat(-1), 1] { _ = add(loop([(m + s * 29.5, 18, 2.5), (m + s * 32.5, 4, 2.5), (m + s * 18, 8.5, 2.5)]), fill: cat.inner) }
        _ = add(dot(m - 15, y, 3), fill: ink); let eye = add(dot(m + 15, y, 3), fill: ink, line: ink, 0)
        _ = add(oval(m - 1.8, y - 4.2, 3.6, 2.6), fill: ink)
        let lines = CGMutablePath()
        for s in [CGFloat(-1), 1] {
            lines.move(to: CGPoint(x: m, y: y - 4)); lines.addCurve(to: CGPoint(x: m + s * 6, y: y - 6), control1: CGPoint(x: m, y: y - 10), control2: CGPoint(x: m + s * 6, y: y - 10))
            for (d, tilt) in [(CGFloat(4), CGFloat(1.2)), (8, -1.2)] { lines.move(to: CGPoint(x: m + s * 25, y: y - d)); lines.addLine(to: CGPoint(x: m + s * 33.5, y: y - d + tilt)) }
        }
        _ = add(lines, line: ink)
        let neck: CGFloat = -33, collar = CGMutablePath(); collar.move(to: CGPoint(x: m - 19, y: neck)); collar.addLine(to: CGPoint(x: m + 19, y: neck)); _ = add(collar, line: cat.collar, 3)
        let b = CGRect(x: m - 5.5, y: neck - 10.5, width: 11, height: 11), seam = CGMutablePath(); seam.move(to: CGPoint(x: b.minX + 1, y: b.midY + 0.8)); seam.addLine(to: CGPoint(x: b.maxX - 1, y: b.midY + 0.8))
        _ = add(CGPath(ellipseIn: b, transform: nil), fill: CGColor(srgbRed: 1, green: 0.8, blue: 0.32, alpha: 1), line: Shape.ink, 1.1); _ = add(seam, line: Shape.ink, 1.1); _ = add(dot(m, b.minY + 3.2, 1.2), fill: Shape.ink)
        return (all, eye)
    }
    private static func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil) }
    static func wink(_ e: CAShapeLayer, _ on: Bool) {
        CATransaction.begin(); CATransaction.setDisableActions(true); let y: CGFloat = -12
        if on { let p = CGMutablePath(); p.move(to: CGPoint(x: 56, y: y - 1)); p.addCurve(to: CGPoint(x: 64, y: y - 1), control1: CGPoint(x: 57.5, y: y + 3), control2: CGPoint(x: 62.5, y: y + 3)); e.path = p; e.fillColor = nil; e.lineWidth = 1.8 }
        else { e.path = dot(60, y, 3); e.fillColor = e.strokeColor; e.lineWidth = 0 }
        CATransaction.commit()
    }

    /// 長長的貓，從 0 拉到 l，腳踩在 1.5。身體有多長就是多清楚
    static func long(_ c: CGContext, _ cat: Cat, _ l: CGFloat, wink: Bool = false) {
        let line = cat == .black ? CGColor(gray: 1, alpha: 0.16) : CGColor(gray: 0, alpha: 0.28), dark = cat == .siamese ? cat.mark : cat.paper
        func bar(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath { CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil) }
        func put(_ p: CGPath, _ f: CGColor) { c.addPath(p); c.setStrokeColor(line); c.setLineWidth(1.2); c.strokePath(); c.addPath(p); c.setFillColor(f); c.fillPath() }
        let t = CGMutablePath(); t.move(to: CGPoint(x: 7, y: 11)); t.addCurve(to: CGPoint(x: 3.2, y: 21.5), control1: CGPoint(x: 1.5, y: 12), control2: CGPoint(x: 1, y: 17)); put(t.copy(strokingWithWidth: 3.4, lineCap: .round, lineJoin: .round, miterLimit: 1), dark)
        for x in [6.2, 11, l - 17, l - 12.2] { put(bar(x, 1.5, 3.8, 8, 1.9), dark) }; let body = bar(4.5, 5, l - 14.5, 11.5, 5.7); put(body, cat.paper)
        c.saveGState(); c.addPath(body); c.clip(); c.setLineCap(.round)
        if cat == .orange || cat == .grey { c.setStrokeColor(cat.mark); c.setLineWidth(1.9); for x in stride(from: CGFloat(10), to: l - 12, by: 5) { c.move(to: CGPoint(x: x, y: 17)); c.addLine(to: CGPoint(x: x, y: 12.6)) }; c.strokePath() }
        if cat == .calico { for (i, x) in stride(from: CGFloat(8), to: l, by: 17).enumerated() { c.setFillColor(i % 2 == 0 ? cat.mark : CGColor(srgbRed: 0.33, green: 0.32, blue: 0.36, alpha: 1)); c.fillEllipse(in: CGRect(x: x, y: i % 2 == 0 ? 10 : 11.5, width: 11, height: 9)) } }
        c.restoreGState(); icon(cat, 25, wink: wink).draw(in: CGRect(x: l - 25, y: 3.2, width: 25, height: 25))
    }
    /// 選單和提示裡的小貓頭
    static func icon(_ cat: Cat, _ side: CGFloat, wink shut: Bool = false) -> NSImage {
        NSImage(size: NSSize(width: side, height: side), flipped: false) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            let k = (side - 1) / 90, o = CGPoint(x: 0.5, y: side / 2 + 8 * k), l = CALayer(), (f, eye) = face(cat, k, alone: true); if shut { wink(eye, true) }
            c.addPath(head(at: o, k)); c.setFillColor(cat.paper); c.fillPath()
            if cat != .black { c.addPath(head(at: o, k)); c.setStrokeColor(CGColor(gray: 0, alpha: 0.16)); c.setLineWidth(0.6); c.strokePath() }
            f.position = o; l.addSublayer(f); l.render(in: c); return true
        }
    }
}
