// 把 mac/Sources/Cat.swift 畫的貓匯出成 cats.json 給 Windows 版用。改了貓就重跑 zsh shared/export.sh
import AppKit
func f(_ x: CGFloat) -> String { let r = (x * 1000).rounded() / 1000; return r == r.rounded() ? "\(Int(r))" : "\(r)" }
func svg(_ p: CGPath) -> String {
    var s = ""; p.applyWithBlock { let e = $0.pointee, q = e.points; func z(_ i: Int) -> String { f(q[i].x) + "," + f(q[i].y) }
        switch e.type { case .moveToPoint: s += "M" + z(0); case .addLineToPoint: s += "L" + z(0); case .addQuadCurveToPoint: s += "Q" + z(0) + " " + z(1); case .addCurveToPoint: s += "C" + z(0) + " " + z(1) + " " + z(2); default: s += "Z" } }; return s
}
func hex(_ c: CGColor) -> String { let k = NSColor(cgColor: c)!.usingColorSpace(.sRGB)!; return String(format: "#%02X%02X%02X%02X", Int((k.alphaComponent * 255).rounded()), Int((k.redComponent * 255).rounded()), Int((k.greenComponent * 255).rounded()), Int((k.blueComponent * 255).rounded())) }
func piece(_ l: CAShapeLayer, eye: Bool = false) -> [String: Any] {
    var d: [String: Any] = ["d": svg(l.path!)]; if let c = l.fillColor, c.alpha > 0 { d["fill"] = hex(c) }; if let c = l.strokeColor, l.lineWidth > 0 { d["line"] = hex(c); d["w"] = Double(l.lineWidth) }; if eye { d["eye"] = true }; return d
}
@main struct M { static func main() {
    var cats: [[String: Any]] = [], clip = "", wink = ""
    for c in Cat.allCases {
        let (a, e) = Shape.face(c, 1), coat = a.sublayers![0]; clip = svg((coat.mask as! CAShapeLayer).path!)
        var d: [String: Any] = ["id": c.rawValue, "name": c.name, "paper": hex(c.paper), "words": hex(c.words), "ink": hex(c.ink), "collar": hex(c.collar)]
        d["coat"] = (coat.sublayers ?? []).map { piece($0 as! CAShapeLayer) }; d["face"] = a.sublayers!.dropFirst().map { piece($0 as! CAShapeLayer, eye: $0 === e) }; cats.append(d); Shape.wink(e, true); wink = svg(e.path!)
    }
    let all: [String: Any] = ["cats": cats, "clip": clip, "head": svg(Shape.head), "wink": wink, "paw": svg(Shape.paw)]
    try! JSONSerialization.data(withJSONObject: all, options: [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]).write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
} }
