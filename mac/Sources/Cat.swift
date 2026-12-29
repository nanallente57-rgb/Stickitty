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
    var tail: CGColor { Self.c([0xFFC9BC, 0xF2A355, 0x55525C, 0x9FA9B8, 0x5F626F, 0x7A5A4C][n]) }              // 長長貓的尾巴
    var iris: CGColor { Self.c([0x9CCBF0, 0x9AD4A0, 0xF5CC62, 0xF1D25E, 0xF6E7B4, 0x8FC4F2][n]) }              // 眼珠
    var mood: Mood { [.stare, .wink, .plain, .sleepy, .cross, .pout][n] }                                             // 每隻固定的表情
    var ink: CGColor { self == .black ? Self.c(0xF6E7B4) : Shape.ink }
    var collar: CGColor { Self.c([0xFF7A59, 0x4FA3A0, 0x5B8DD9, 0xE8798F, 0xFF7A59, 0x5B8DD9][n]) }
    /// 選中框、圖示、文字用的強調色：這隻貓的項圈。當字看時淺色底要深一點、深色底要亮一點
    var accent: Color { Color(cgColor: collar) }
    var tint: Color { let c = NSColor(cgColor: collar)!; return Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? c.blended(withFraction: 0.18, of: .white)! : c.blended(withFraction: 0.18, of: .black)! }) }
    var words: CGColor { self == .black ? CGColor(gray: 1, alpha: 0.72) : CGColor(gray: self == .white ? 0.48 : 0.36, alpha: 1) }
    /// 輪流換
    static func next(after c: Cat?) -> Cat { guard let c else { return .orange }; return allCases[(c.n + 1) % allCases.count] }
}

/// 表情：眼睛、鼻子和嘴。座標和 Shape.face 一樣，眼睛在 (45±15, -12)
enum Mood: Int, CaseIterable {
    case plain, wink, glad, sleepy, stare, cross, pout
    enum Ink: String { case ink, iris, dark, white }
    typealias Part = (d: CGPath, fill: Ink?, line: Ink?, w: CGFloat)
    var parts: [Part] {
        let m: CGFloat = 45, y: CGFloat = -12; var l: [Part] = []
        func arc(_ x: CGFloat, _ from: CGFloat, _ to: CGFloat) { let p = CGMutablePath(); p.move(to: CGPoint(x: x - 4, y: from)); p.addCurve(to: CGPoint(x: x + 4, y: from), control1: CGPoint(x: x - 2.5, y: to), control2: CGPoint(x: x + 2.5, y: to)); l.append((p, nil, .ink, 1.8)) }
        func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ k: Ink) { l.append((CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil), k, nil, 0)) }
        for s in [CGFloat(-1), 1] { let x = m + s * 15
            switch self {
            case .plain, .pout: dot(x, y, 3, .ink)
            case .wink: if s < 0 { dot(x, y, 3, .ink) } else { arc(x, y - 1, y + 3) }
            case .glad: arc(x, y - 1, y + 3)
            case .sleepy: arc(x, y + 0.6, y - 3.4)
            case .stare: dot(x, y + 0.5, 6.8, .iris); dot(x + 1.2, y + 0.4, 5.2, .dark); dot(x + 2.9, y + 2.5, 1.6, .white)
                let b = CGMutablePath(); b.move(to: CGPoint(x: x - 2.4, y: y + 9.4)); b.addLine(to: CGPoint(x: x + 2.4, y: y + 9.4 - s * 0.9)); l.append((b, nil, .ink, 1.3))
            case .cross:   // 眼皮蓋一半，往中間斜
                func lid(_ t: CGFloat) -> CGFloat { y + 1.6 + s * t * 0.2 }; let e = CGMutablePath(), p = CGMutablePath(), b = CGMutablePath()
                e.move(to: CGPoint(x: x - 6.4, y: lid(-6.4))); e.addLine(to: CGPoint(x: x + 6.4, y: lid(6.4))); e.addCurve(to: CGPoint(x: x - 6.4, y: lid(-6.4)), control1: CGPoint(x: x + 6, y: y - 7.6), control2: CGPoint(x: x - 6, y: y - 7.6)); e.closeSubpath(); l.append((e, .iris, .ink, 1.2))
                p.move(to: CGPoint(x: x - 3.2, y: lid(-3.2))); p.addLine(to: CGPoint(x: x + 3.2, y: lid(3.2))); p.addCurve(to: CGPoint(x: x - 3.2, y: lid(-3.2)), control1: CGPoint(x: x + 3.4, y: y - 4.4), control2: CGPoint(x: x - 3.4, y: y - 4.4)); p.closeSubpath(); l.append((p, .dark, nil, 0))
                b.move(to: CGPoint(x: x - 7, y: lid(-7))); b.addLine(to: CGPoint(x: x + 7, y: lid(7))); l.append((b, nil, .ink, 2))
            }
        }
        let q = CGMutablePath()
        if self == .pout { for s in [CGFloat(-1), 1] { q.move(to: CGPoint(x: m - s * 2.7, y: y - 3.4)); q.addLine(to: CGPoint(x: m + s * 2.7, y: y - 8.2)) }; l.append((q, nil, .ink, 1.5)); return l }
        l.append((CGPath(ellipseIn: CGRect(x: m - 1.8, y: y - 4.2, width: 3.6, height: 2.6), transform: nil), .ink, nil, 0))
        if self == .cross { q.move(to: CGPoint(x: m - 4.4, y: y - 9)); q.addCurve(to: CGPoint(x: m + 4.4, y: y - 9), control1: CGPoint(x: m - 2.2, y: y - 5.6), control2: CGPoint(x: m + 2.2, y: y - 5.6)) }
        else { for s in [CGFloat(-1), 1] { q.move(to: CGPoint(x: m, y: y - 4)); q.addCurve(to: CGPoint(x: m + s * 6, y: y - 6), control1: CGPoint(x: m, y: y - 10), control2: CGPoint(x: m + s * 6, y: y - 10)) } }
        l.append((q, nil, .ink, 1.4)); return l
    }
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

    /// 一張臉。原點在紙的上緣最左邊，裡面照原始大小畫，最後一起縮；眼睛和嘴另外拿著，好換表情
    static func face(_ cat: Cat, _ k: CGFloat, alone: Bool = false, bell: Bool = true) -> (CALayer, look: CALayer) {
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
        let look = CALayer(); all.addSublayer(look); wear(look, cat, .plain); let lines = CGMutablePath()
        for s in [CGFloat(-1), 1] {
            for (d, tilt) in [(CGFloat(4), CGFloat(1.2)), (8, -1.2)] { lines.move(to: CGPoint(x: m + s * 25, y: y - d)); lines.addLine(to: CGPoint(x: m + s * 33.5, y: y - d + tilt)) }
        }
        _ = add(lines, line: ink)
        guard bell else { return (all, look) }
        let neck: CGFloat = -33, collar = CGMutablePath(); collar.move(to: CGPoint(x: m - 19, y: neck)); collar.addLine(to: CGPoint(x: m + 19, y: neck)); _ = add(collar, line: cat.collar, 3)
        let b = CGRect(x: m - 5.5, y: neck - 10.5, width: 11, height: 11), seam = CGMutablePath(); seam.move(to: CGPoint(x: b.minX + 1, y: b.midY + 0.8)); seam.addLine(to: CGPoint(x: b.maxX - 1, y: b.midY + 0.8))
        _ = add(CGPath(ellipseIn: b, transform: nil), fill: CGColor(srgbRed: 1, green: 0.8, blue: 0.32, alpha: 1), line: Shape.ink, 1.1); _ = add(seam, line: Shape.ink, 1.1); _ = add(dot(m, b.minY + 3.2, 1.2), fill: Shape.ink)
        return (all, look)
    }
    private static func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil) }
    /// 把一張臉直接畫出來。不能用 layer.render：畫在視窗上時它不照 mask 剪，花斑會跑到耳朵外面
    static func paint(_ l: CALayer, _ c: CGContext) {
        for s in l.sublayers ?? [] {
            c.saveGState(); if let p = (s.mask as? CAShapeLayer)?.path { c.addPath(p); c.clip() }
            if let q = s as? CAShapeLayer, let p = q.path {
                if let k = q.fillColor { c.addPath(p); c.setFillColor(k); c.fillPath() }
                if let k = q.strokeColor, q.lineWidth > 0 { c.addPath(p); c.setStrokeColor(k); c.setLineWidth(q.lineWidth); c.setLineCap(.round); c.setLineJoin(.round); c.strokePath() }
            }
            paint(s, c); c.restoreGState()
        }
    }
    /// 換表情
    static func wear(_ l: CALayer, _ cat: Cat, _ m: Mood) {
        func c(_ i: Mood.Ink?) -> CGColor? { switch i { case .ink: cat.ink; case .iris: cat.iris; case .dark: ink; case .white: CGColor(gray: 1, alpha: 1); case nil: nil } }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        l.sublayers = m.parts.map { let p = CAShapeLayer(); p.path = $0.d; p.fillColor = c($0.fill); p.strokeColor = c($0.line); p.lineWidth = $0.w; p.lineCap = .round; p.lineJoin = .round; p.contentsScale = 2; return p }
        CATransaction.commit()
    }

    /// 趴著的長長貓，像一把貓尺：頭在左邊不動，身體往右長到 l，尾巴貼著底邊。畫的時候照貓頭的原始大小，最後縮成 longK；底邊在 0
    static let longK: CGFloat = 0.42, longLow: CGFloat = -41
    static func long(_ c: CGContext, _ cat: Cat, _ l: CGFloat) {
        let w = l / longK, low = longLow, body = loop([(90, 0, 9), (w, 0, 20.5), (w, low, 20.5), (0, low, 22), (0, -8, 30), (10, 29, 6.5), (36, 7, 7), (54, 7, 7), (80, 29, 6.5)]), a: CGFloat = 96, b = w - 58, room = max(0, b - a), black = CGColor(srgbRed: 0.33, green: 0.32, blue: 0.36, alpha: 1)
        c.saveGState(); c.scaleBy(x: longK, y: longK); c.translateBy(x: 0, y: -low); c.setLineCap(.round); c.addPath(body); c.setFillColor(cat.paper); c.fillPath()
        c.saveGState(); c.addPath(body); c.clip(); c.setFillColor(cat.mark)
        switch cat {
        case .orange, .grey: c.setStrokeColor(cat.mark); c.setLineWidth(4.4); var x = a + 14, i = 0; while x < b { c.move(to: CGPoint(x: x, y: 5)); c.addLine(to: CGPoint(x: x, y: 4 - (i % 3 == 1 ? 19 : 13) * min(1, (b - x) / 22))); c.strokePath(); x += 25; i += 1 }
        case .calico where room > 0:   // 兩塊花斑跟著身體拉長；短的時候也變矮，才不會擠成一條
            func u(_ t: CGFloat) -> CGFloat { a + room * t }; let h = min(1, room / 110), p = CGMutablePath(); p.move(to: CGPoint(x: u(0.16), y: 1)); p.addCurve(to: CGPoint(x: u(0.42), y: -14 * h), control1: CGPoint(x: u(0.2), y: -18 * h), control2: CGPoint(x: u(0.32), y: -20 * h)); p.addCurve(to: CGPoint(x: u(0.7), y: 1), control1: CGPoint(x: u(0.52), y: -8 * h), control2: CGPoint(x: u(0.64), y: -22 * h)); p.closeSubpath(); c.addPath(p); c.fillPath()
            let q = CGMutablePath(); q.move(to: CGPoint(x: u(0.6), y: low)); q.addCurve(to: CGPoint(x: u(0.94), y: low), control1: CGPoint(x: u(0.66), y: low + 17 * h), control2: CGPoint(x: u(0.88), y: low + 17 * h)); q.closeSubpath(); c.addPath(q); c.setFillColor(black); c.fillPath()
        default: break
        }
        func z(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: w + x, y: low + y) }; let t = CGMutablePath(); t.move(to: z(-8, 0)); t.addCurve(to: z(-30, 9), control1: z(-14, 3), control2: z(-24, 5)); t.addCurve(to: z(-37.5, 17), control1: z(-35, 12), control2: z(-37, 13.5)); t.addCurve(to: z(-51.5, 17.5), control1: z(-38.5, 26.5), control2: z(-51, 27)); t.addCurve(to: z(-32, 0), control1: z(-52, 7.5), control2: z(-43, 1.5)); t.closeSubpath()
        c.addPath(t); c.setFillColor(cat.tail); c.fillPath(); c.restoreGState()
        c.addPath(body); c.setStrokeColor(cat == .black ? CGColor(gray: 1, alpha: 0.2) : ink.copy(alpha: 0.42)!); c.setLineWidth(1.6); c.strokePath()
        let (f, look) = face(cat, 1, bell: false); wear(look, cat, cat.mood); paint(f, c)
        let arms = CGMutablePath(); arms.move(to: CGPoint(x: 17, y: low + 9)); arms.addCurve(to: CGPoint(x: 44, y: low + 5.5), control1: CGPoint(x: 26, y: low + 12), control2: CGPoint(x: 37, y: low + 11)); arms.move(to: CGPoint(x: 73, y: low + 9)); arms.addCurve(to: CGPoint(x: 42, y: low + 1.5), control1: CGPoint(x: 62, y: low + 12.5), control2: CGPoint(x: 43, y: low + 12)); c.addPath(arms); c.setStrokeColor(cat.ink); c.setLineWidth(1.4); c.strokePath()
        c.restoreGState()
    }
    /// 選單和提示裡的小貓頭
    static func icon(_ cat: Cat, _ side: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: side, height: side), flipped: false) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            let k = (side - 1) / 90, o = CGPoint(x: 0.5, y: side / 2 + 8 * k), (f, _) = face(cat, 1, alone: true)
            c.addPath(head(at: o, k)); c.setFillColor(cat.paper); c.fillPath()
            if cat != .black { c.addPath(head(at: o, k)); c.setStrokeColor(CGColor(gray: 0, alpha: 0.16)); c.setLineWidth(0.6); c.strokePath() }
            c.translateBy(x: o.x, y: o.y); c.scaleBy(x: k, y: k); paint(f, c); return true
        }
    }
}
