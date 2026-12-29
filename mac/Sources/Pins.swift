import AppKit

/// 釘住照片的小東西。每一種都分兩層：紙後面的和紙前面的，所以看起來是真的夾住、釘住。
/// 原點在照片上緣的正中央，往上是正，單位就是畫面上的點
enum Pin: Int, CaseIterable {
    case paw, bone, bell, clip, pawClip, tape, hand
    /// tint 項圈色、deep 深一點的項圈色、fur 毛色、steel 針
    enum Ink: String { case tint, deep, white, gold, ink, fur, steel }
    /// w > 0 是線。edge 是白邊（像貼紙），wire 是鐵絲
    struct Part { var d: CGPath, w: CGFloat = 0, ink = Ink.tint, back = false, edge = true, wire = false }

    private static func p(_ f: (CGMutablePath) -> Void) -> CGPath { let p = CGMutablePath(); f(p); return p }
    private static func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2), transform: nil) }
    private static func bar(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> CGPath { CGPath(roundedRect: CGRect(x: x - w / 2, y: y, width: w, height: h), cornerWidth: r, cornerHeight: r, transform: nil) }
    private static func put(_ l: [Part], _ a: CGFloat, _ x: CGFloat, _ y: CGFloat, _ k: CGFloat = 1) -> [Part] { l.map { var q = $0, t = CGAffineTransform(translationX: x, y: y).rotated(by: a).scaledBy(x: k, y: k); q.d = q.d.copy(using: &t)!; if q.w > 0 { q.w *= k }; return q } }
    private static func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    /// 腳印
    static let pawParts = put([Part(d: Shape.paw)], 0, 0, -0.6, 1.36)
    /// 魚骨：尾巴在上面，身體從紙的後面穿過去，頭從前面鑽出來
    static let boneParts: [Part] = put([
        Part(d: p { $0.move(to: at(-3.6, 0)); $0.addLine(to: at(7.6, 0)) }, w: 1.7, back: true), Part(d: p { $0.move(to: at(3.8, 0)); $0.addLine(to: at(8.6, 0)) }, w: 1.7),
        Part(d: p { for (x, h) in [(-1.6, 2.7), (2.1, 3.4)] as [(CGFloat, CGFloat)] { $0.move(to: at(x + 1, h)); $0.addQuadCurve(to: at(x + 1, -h), control: at(x - 1.2, 0)) } }, w: 1.7, back: true),
        Part(d: p { $0.move(to: at(6.8, 3.9)); $0.addQuadCurve(to: at(6.8, -3.9), control: at(4.4, 0)) }, w: 1.7),
        Part(d: p { $0.move(to: at(8.4, 0)); $0.addCurve(to: at(9.8, 3.9), control1: at(8.8, 1.6), control2: at(8.4, 3.2)); $0.addCurve(to: at(15, 0), control1: at(12.4, 3.9), control2: at(14.4, 2.2)); $0.addCurve(to: at(9.8, -3.9), control1: at(14.4, -2.2), control2: at(12.4, -3.9)); $0.addCurve(to: at(8.4, 0), control1: at(8.4, -3.2), control2: at(8.8, -1.6)); $0.closeSubpath() }),
        Part(d: p { $0.move(to: at(-3.2, 0)); $0.addCurve(to: at(-8.4, 4.2), control1: at(-5, 0.6), control2: at(-6.8, 4)); $0.addCurve(to: at(-8.4, -4.2), control1: at(-7, 1.6), control2: at(-7, -1.6)); $0.addCurve(to: at(-3.2, 0), control1: at(-6.8, -4), control2: at(-5, -0.6)); $0.closeSubpath() }, back: true),
        Part(d: dot(11.6, 1, 0.95), ink: .white, edge: false)], -2.55, 1.6, 2.2)
    /// 圖釘斜斜戳進紙裡，帽子下面掛一顆小鈴鐺
    static let bellParts: [Part] = put([
        Part(d: p { $0.move(to: at(0, -3)); $0.addLine(to: at(0, 1)) }, w: 1.2, ink: .steel, back: true), Part(d: p { $0.move(to: at(0, 0.6)); $0.addLine(to: at(0, 6)) }, w: 1.2, ink: .steel),
        Part(d: p { $0.move(to: at(-3.6, 13.4)); $0.addLine(to: at(3.6, 13.4)); $0.addLine(to: at(2.5, 6.6)); $0.addLine(to: at(-2.5, 6.6)); $0.closeSubpath() }, ink: .deep), Part(d: bar(0, 12, 10.4, 3, 1.5)), Part(d: bar(0, 4.6, 12, 3, 1.5))], -0.52, -5.2, -8) + put([
        Part(d: p { $0.move(to: at(0, 3)); $0.addLine(to: at(-0.2, 7)) }, w: 0.9, ink: .ink), Part(d: dot(0, 0, 3.5), ink: .gold), Part(d: p { $0.move(to: at(-3.1, 0.5)); $0.addQuadCurve(to: at(3.1, 0.5), control: at(0, -0.3)) }, w: 0.8, ink: .ink, edge: false), Part(d: dot(0, -1.6, 0.8), ink: .ink, edge: false)], 0, 3.2, -10.6)
    /// 貓頭迴紋針：左邊那一段在紙後面
    static let clipParts: [Part] = [
        Part(d: p { $0.move(to: at(-0.4, -10.3)); $0.addCurve(to: at(-8.4, -3.6), control1: at(-6, -10.3), control2: at(-8.4, -8)); $0.addLine(to: at(-8.4, 1)); $0.addCurve(to: at(-7, 8.4), control1: at(-8.4, 3.8), control2: at(-8.5, 7.4)); $0.addCurve(to: at(-2.6, 5.6), control1: at(-5.7, 9.2), control2: at(-4.4, 5.6)); $0.addLine(to: at(0, 5.6)) }, w: 2, back: true, wire: true),
        Part(d: p { $0.move(to: at(0, 5.6)); $0.addLine(to: at(2.6, 5.6)); $0.addCurve(to: at(7, 8.4), control1: at(4.4, 5.6), control2: at(5.7, 9.2)); $0.addCurve(to: at(8.4, 0), control1: at(8.5, 7.4), control2: at(8.4, 3.4)); $0.addLine(to: at(8.4, -4.6)); $0.addCurve(to: at(0.4, -4.6), control1: at(8.4, -10.2), control2: at(0.4, -10.2)); $0.addLine(to: at(0.4, -1.2)) }, w: 2, wire: true)]
    /// 迴紋針斜斜夾著，頭上一個小腳印
    static let pawClipParts: [Part] = put([
        Part(d: p { $0.move(to: at(2, 3)); $0.addLine(to: at(2, -10)); $0.addCurve(to: at(-3.8, -10), control1: at(2, -13.8), control2: at(-3.8, -13.8)); $0.addLine(to: at(-3.8, 4.6)); $0.addCurve(to: at(0, 8.4), control1: at(-3.8, 7.2), control2: at(-2.2, 8.4)) }, w: 1.7, back: true, wire: true),
        Part(d: p { $0.move(to: at(0, 8.4)); $0.addCurve(to: at(3.8, 4.6), control1: at(2.2, 8.4), control2: at(3.8, 7.2)); $0.addLine(to: at(3.8, -12.4)); $0.addCurve(to: at(-1.8, -12.4), control1: at(3.8, -16.2), control2: at(-1.8, -16.2)); $0.addLine(to: at(-1.8, 1.4)) }, w: 1.7, wire: true)], -0.42, -1, -2.4) + put([Part(d: Shape.paw)], -0.42, 2.7, 5.9, 0.74)
    /// 紙膠帶
    static let tapeParts: [Part] = put([Part(d: p { p in p.move(to: at(-13, 4.4)); p.addLine(to: at(13, 4.4)); for i in 0..<4 { let y = 4.4 - CGFloat(i) * 2.2; p.addLine(to: at(12, y - 1.1)); p.addLine(to: at(13, y - 2.2)) }; p.addLine(to: at(-13, -4.4)); for i in 0..<4 { let y = -4.4 + CGFloat(i) * 2.2; p.addLine(to: at(-12, y + 1.1)); p.addLine(to: at(-13, y + 2.2)) }; p.closeSubpath() }, edge: false)] + [-7.4, 0, 7.4].flatMap { put([Part(d: Shape.paw, ink: .white, edge: false)], 0, $0, 0.1, 0.62) }, -0.09, 0, 0)
    /// 貓手從上面伸下來踩著
    static let handParts: [Part] = put([
        Part(d: p { $0.move(to: at(-5, 7)); $0.addCurve(to: at(-6.8, -3.4), control1: at(-5, 2), control2: at(-6.8, 0.2)); $0.addCurve(to: at(6.8, -3.4), control1: at(-6.8, -10), control2: at(6.8, -10)); $0.addCurve(to: at(5, 7), control1: at(6.8, 0.2), control2: at(5, 2)); $0.closeSubpath() }, ink: .fur),
        Part(d: p { $0.move(to: at(-2.3, -7.2)); $0.addLine(to: at(-2.2, -4.6)); $0.move(to: at(2.3, -7.2)); $0.addLine(to: at(2.2, -4.6)) }, w: 1.1, ink: .ink, edge: false), Part(d: p { $0.move(to: at(-4.8, 6.8)); $0.addLine(to: at(4.8, 6.8)) }, w: 3.2)], 0, 0, 0.4)

    var parts: [Part] { [Self.pawParts, Self.boneParts, Self.bellParts, Self.clipParts, Self.pawClipParts, Self.tapeParts, Self.handParts][rawValue] }
    /// 拿下來時轉多少：長的幾乎躺平，才不會擋到上面的字
    var tilt: CGFloat { [0.32, -0.38, -0.75, 0.24, -0.92, 0.2, 0.34][rawValue] }
    /// 拿下來時有多少還搭在照片上
    private var lap: CGFloat { [5, 5, 9, 9, 5, 4, 7][rawValue] }
    private static func bounds(_ l: [Part]) -> CGRect { l.reduce(CGRect.null) { $0.union($1.d.boundingBoxOfPath.insetBy(dx: -$1.w / 2 - 1, dy: -$1.w / 2 - 1)) } }
    private static let boxes = allCases.map { bounds($0.parts) }
    private static let flats = allCases.map { n in bounds(put(n.parts, n.tilt, 0, 0)) }
    /// 釘著時、拿下來轉過之後，各佔多大
    var box: CGRect { Self.boxes[rawValue] }
    var flat: CGRect { Self.flats[rawValue] }
    /// 拿下來時放多高
    var rest: CGFloat { -lap - flat.minY }

    /// 從拿下來（0）到釘好（1）的路上：先抬高到離開紙，再往下夾住。room 是照片上面還有多少空位
    func pose(_ u: CGFloat, room: CGFloat) -> (y: CGFloat, a: CGFloat, held: Bool) {
        func ease(_ x: CGFloat) -> CGFloat { let t = min(1, max(0, x)); return t * t * (3 - 2 * t) }
        let low = min(rest, max(0, room - flat.maxY)), clear = max(0, min(room - box.maxY, 1 - box.minY)); return u < 0.4 ? (low + (clear - low) * ease(u / 0.4), tilt * (1 - ease(u / 0.4)), false) : (clear * (1 - ease((u - 0.4) / 0.6)), 0, true)
    }

    static func color(_ i: Ink, _ c: Cat) -> CGColor {
        switch i {
        case .tint: c.collar
        case .deep: NSColor(cgColor: c.collar)!.blended(withFraction: 0.22, of: .black)!.cgColor
        case .white: CGColor(gray: 1, alpha: 1)
        case .gold: CGColor(srgbRed: 1, green: 0.8, blue: 0.32, alpha: 1)
        case .ink: Shape.ink
        case .fur: c.paper
        case .steel: CGColor(gray: 0.62, alpha: 1)
        }
    }
    /// 原點已經移到照片上緣的正中央、y 往上。paper＝照片在這個座標裡的框：夾著的時候，後面那層進到框裡就看不見
    func draw(_ c: CGContext, _ cat: Cat, behind paper: CGRect?, shadow: (y: CGFloat, blur: CGFloat, a: CGFloat)) {
        func run(_ l: [Part], _ k: (Part) -> CGColor, _ w: (Part) -> CGFloat) { for q in l { c.addPath(q.d); if w(q) > 0 { c.setStrokeColor(k(q)); c.setLineWidth(w(q)); c.strokePath() } else { c.setFillColor(k(q)); c.fillPath() } } }
        func paint(_ l: [Part]) {   // 鐵絲：深色的邊、中間亮一條；其他的像貼紙，外面一圈白
            let wires = l.filter(\.wire), rest = l.filter { !$0.wire }, white = CGColor(gray: 1, alpha: 1)
            run(wires, { _ in Self.color(.deep, cat) }, { $0.w }); run(wires, { _ in Self.color(.tint, cat) }, { $0.w - 0.7 }); run(wires, { _ in white.copy(alpha: 0.55)! }, { _ in 0.5 }); run(rest.filter(\.edge), { _ in white }, { $0.w + 2.2 }); run(rest, { Self.color($0.ink, cat) }, { $0.w })
        }
        c.saveGState(); c.setLineCap(.round); c.setLineJoin(.round); c.setShadow(offset: CGSize(width: 0, height: shadow.y), blur: shadow.blur, color: CGColor(gray: 0, alpha: shadow.a)); c.beginTransparencyLayer(auxiliaryInfo: nil)
        if let paper, parts.contains(where: \.back) {
            c.saveGState(); c.addRect(paper.insetBy(dx: -99, dy: -99)); c.addRect(paper); c.clip(using: .evenOdd); paint(parts); c.restoreGState()
            c.saveGState(); c.clip(to: CGRect(x: paper.minX, y: paper.minY, width: paper.width, height: paper.height + 0.5)); paint(parts.filter { !$0.back }); c.restoreGState()
        } else { paint(parts) }
        c.endTransparencyLayer(); c.restoreGState()
    }
}
