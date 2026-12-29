import AppKit

/// 圓潤的線條圖示，自己畫的：24 點的格子、線頭和轉角都是圓的
enum Icons {
    enum Name: CaseIterable { case note, new, list, fold, more, trash, pin, copy, check, show, hide, back }

    static func image(_ n: Name, _ side: CGFloat = 24, bold w: CGFloat = 1.7) -> NSImage {
        let i = NSImage(size: NSSize(width: side, height: side), flipped: true) { _ in
            guard let c = NSGraphicsContext.current?.cgContext else { return false }
            c.scaleBy(x: side / 24, y: side / 24); c.setLineCap(.round); c.setLineJoin(.round); c.setLineWidth(w); c.setStrokeColor(.black); c.setFillColor(.black); draw(n, c, w); return true
        }
        i.isTemplate = true; return i
    }
    private static func draw(_ n: Name, _ c: CGContext, _ w: CGFloat) {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        func line(_ q: CGPoint...) { c.addLines(between: q); c.strokePath() }
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) { c.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil)); c.strokePath() }
        func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) { c.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) }
        switch n {
        case .note:   // 有耳朵的便利貼，也是選單列的圖示
            c.addPath(Shape.loop([(4, 20, 3.6), (4, 9.4, 1.8), (4.9, 3.2, 1.4), (8.6, 7, 0.9), (11.2, 7, 0.9), (14.9, 3.2, 1.4), (15.8, 8.4, 1.1), (20.4, 8.4, 3.2), (20.4, 20, 3.6)])); c.strokePath(); line(p(8.2, 12.9), p(16.2, 12.9)); line(p(8.2, 16.2), p(12.8, 16.2))
        case .new: line(p(12, 5.4), p(12, 18.6)); line(p(5.4, 12), p(18.6, 12))
        case .list: for y in [CGFloat(7.4), 16.6] { c.strokeEllipse(in: CGRect(x: 4, y: y - 2.6, width: 5.2, height: 5.2)); line(p(13, y), p(20, y)) }
        case .fold: c.addPath(Shape.loop([(3.8, 19.6, 5.6), (3.8, 9.4, 3), (4.8, 3.2, 1.6), (9.2, 7.6, 1), (14.8, 7.6, 1), (19.2, 3.2, 1.6), (20.2, 9.4, 3), (20.2, 19.6, 5.6)])); c.strokePath(); for x in [CGFloat(8.8), 15.2] { dot(x, 13, w * 0.72) }
        case .more: for x in [CGFloat(6), 12, 18] { dot(x, 12, 1.7) }
        case .trash:
            line(p(4.6, 7), p(19.4, 7)); c.move(to: p(9, 6.8)); c.addCurve(to: p(15, 6.8), control1: p(9.2, 3.2), control2: p(14.8, 3.2)); c.strokePath()
            c.move(to: p(6.6, 7.2)); c.addLine(to: p(7.3, 17.2)); c.addArc(tangent1End: p(7.5, 20), tangent2End: p(10.4, 20), radius: 2.7); c.addLine(to: p(13.6, 20)); c.addArc(tangent1End: p(16.5, 20), tangent2End: p(16.7, 17.2), radius: 2.7); c.addLine(to: p(17.4, 7.2)); c.strokePath()
            line(p(10.3, 11), p(10.5, 16)); line(p(13.7, 11), p(13.5, 16))
        case .pin:
            c.translateBy(x: 12, y: 12); c.rotate(by: .pi / 4.5); c.translateBy(x: -12, y: -12.4)
            c.move(to: p(9.4, 4.4)); c.addLine(to: p(14.6, 4.4)); c.addLine(to: p(14.6, 9.6)); c.addCurve(to: p(16.8, 13.4), control1: p(14.6, 11.2), control2: p(16.8, 11.4)); c.addLine(to: p(7.2, 13.4)); c.addCurve(to: p(9.4, 9.6), control1: p(7.2, 11.4), control2: p(9.4, 11.2)); c.closePath(); c.strokePath(); line(p(12, 13.4), p(12, 20))
        case .copy:
            box(8.6, 8.4, 11, 11.4, 3.2); c.move(to: p(5.6, 15.4)); c.addArc(tangent1End: p(4.4, 15.4), tangent2End: p(4.4, 12), radius: 1.2); c.addLine(to: p(4.4, 7.4)); c.addArc(tangent1End: p(4.4, 4.2), tangent2End: p(8, 4.2), radius: 3.2); c.addLine(to: p(12, 4.2)); c.addArc(tangent1End: p(15.2, 4.2), tangent2End: p(15.2, 5.4), radius: 1.2); c.strokePath()
        case .check: line(p(5, 12.6), p(10, 17.4), p(19.2, 7))
        case .show, .hide:
            c.move(to: p(3.6, 12)); c.addCurve(to: p(20.4, 12), control1: p(7.2, 4.8), control2: p(16.8, 4.8)); c.addCurve(to: p(3.6, 12), control1: p(16.8, 19.2), control2: p(7.2, 19.2)); c.closePath(); c.strokePath(); dot(12, 12, 2.5)
            if n == .hide { c.setBlendMode(.clear); c.setLineWidth(5); line(p(5.6, 18.8), p(18.4, 5.2)); c.setBlendMode(.normal); c.setLineWidth(w); line(p(5.6, 18.8), p(18.4, 5.2)) }
        case .back:
            c.addArc(center: p(12.6, 12), radius: 7.2, startAngle: 205 * .pi / 180, endAngle: 505 * .pi / 180, clockwise: false); c.strokePath(); line(p(3.3, 6), p(5.7, 9.4), p(9.4, 7.7)); line(p(12.6, 8.2), p(12.6, 12.3), p(15.4, 13.9))
        }
    }
}
