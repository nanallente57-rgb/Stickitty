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

    /// 翹著尾巴、臉轉過來的貓剪影。從背中間剪成兩半：rear 是屁股和尾巴，拉長時整個往右；front 是頭和前腳，留著不動。每三個點是一段曲線
    static let long = (rear: "56.3,45.1 60.2,45.1 65.4,44.4 68.6,47.2 71.4,49.6 70.8,54.2 71.1,57.6 71.6,63.8 72.6,71.3 77.8,75.6 79.8,77.2 82.4,78.1 85.1,77.8 87.5,77.6 90.8,76.3 90.6,73.4 90.6,72.5 90.1,71.7 89.5,71.1 88.4,70.2 87.2,70.4 85.9,70.3 83.0,69.9 81.4,67.3 80.7,64.7 79.7,60.8 79.1,48.0 80.4,44.5 80.9,43.3 81.6,42.3 82.3,41.2 83.3,39.4 84.0,37.5 84.2,35.5 84.6,31.9 83.0,28.6 82.9,25.0 82.7,20.0 83.1,14.9 83.2,9.9 83.2,8.1 83.3,6.2 83.2,4.4 83.1,3.6 82.9,2.8 82.5,2.2 80.4,-1.0 72.9,-0.7 72.0,3.1 71.7,4.4 72.4,5.5 72.9,6.7 73.6,8.6 73.9,11.2 73.2,13.2 73.0,13.6 72.7,14.1 72.1,14.2 72.0,14.2 71.9,14.1 71.7,14.1 71.3,13.9 71.1,13.4 70.9,13.1 68.2,8.0 70.3,-0.5 61.9,0.1 60.2,0.2 58.3,0.8 57.4,2.3 56.0,4.8 58.9,6.5 59.8,8.7 60.7,10.9 61.1,13.4 61.6,15.7 62.8,21.3 63.5,24.9 56.3,24.9",
                       front: "56.3,24.9 53.5,24.9 48.8,25.4 46.3,23.8 45.4,23.3 44.8,22.4 44.6,21.4 44.0,19.5 44.3,17.3 44.4,15.4 44.5,12.9 44.6,10.4 44.7,7.9 44.8,3.8 44.8,0.1 39.6,0.1 37.9,0.0 36.3,0.2 35.0,1.2 31.3,4.0 36.6,8.1 34.5,11.2 34.2,11.6 33.8,11.7 33.3,11.6 32.8,11.4 32.4,10.7 32.2,10.3 31.7,9.2 31.4,8.0 31.1,6.8 29.6,2.2 28.0,-0.8 22.5,0.2 20.7,0.5 18.6,1.7 18.6,3.7 18.6,5.2 19.8,6.0 20.6,7.1 21.1,7.7 21.4,8.4 21.7,9.1 23.3,12.5 24.0,16.4 25.0,20.0 25.7,22.8 27.1,26.2 27.1,29.1 27.1,30.2 26.8,31.4 26.0,32.3 24.0,34.1 19.4,32.8 16.8,32.9 11.7,33.1 6.6,35.2 3.3,39.1 0.1,42.7 -0.9,47.8 0.9,52.3 1.6,54.0 2.6,55.6 3.2,57.3 4.1,59.8 4.3,62.4 4.6,65.0 4.8,66.4 5.4,72.2 6.0,73.1 6.5,73.7 7.2,73.6 7.7,73.2 9.0,72.2 10.8,69.2 11.8,67.8 17.7,60.0 19.7,66.7 22.1,72.3 22.5,73.1 23.0,74.9 24.1,74.9 25.2,75.0 25.7,73.3 26.0,72.4 28.0,67.3 29.9,62.1 32.1,57.2 32.7,55.8 33.5,54.6 34.2,53.3 34.9,51.8 35.3,50.0 36.5,48.7 37.5,47.4 39.0,46.5 40.6,46.0 45.6,44.2 51.1,45.1 56.3,45.1",
                       eyes: [CGRect(x: 6.3, y: 43.6, width: 4.9, height: 9.4), CGRect(x: 17.7, y: 43.6, width: 4.9, height: 9.4)])
    /// 從 0 往右拉到 l，腳踩在 0；眼睛是空的，用 even-odd 填。貓有多長，便簽就有多清楚
    static func long(_ l: CGFloat) -> CGPath {
        let k: CGFloat = 0.388, more = max(0, l / k - 90.6), p = CGMutablePath(); var out = CGAffineTransform(scaleX: k, y: k)
        for (i, z) in [long.rear, long.front].enumerated() {
            let q = z.split(separator: " ").map { v in let n = v.split(separator: ",").map { CGFloat(Double($0)!) }; return CGPoint(x: n[0] + (i == 0 ? more : 0), y: n[1]) }
            if i == 0 { p.move(to: q[0]) } else { p.addLine(to: q[0]) }; for j in stride(from: 1, to: q.count, by: 3) { p.addCurve(to: q[j + 2], control1: q[j], control2: q[j + 1]) }
        }
        p.closeSubpath(); for e in long.eyes { p.addPath(CGPath(roundedRect: e, cornerWidth: e.width / 2, cornerHeight: e.width / 2, transform: nil)) }; return p.copy(using: &out)!
    }
    /// 選單和提示裡的小貓頭
    static func icon(_ cat: Cat, _ side: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: side, height: side), flipped: false) { r in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            let k = (side - 1) / 90, o = CGPoint(x: 0.5, y: side / 2 + 8 * k), l = CALayer(), (f, _) = face(cat, k, alone: true)
            c.addPath(head(at: o, k)); c.setFillColor(cat.paper); c.fillPath()
            if cat != .black { c.addPath(head(at: o, k)); c.setStrokeColor(CGColor(gray: 0, alpha: 0.16)); c.setLineWidth(0.6); c.strokePath() }
            f.position = o; l.addSublayer(f); l.render(in: c); return true
        }
    }
}
