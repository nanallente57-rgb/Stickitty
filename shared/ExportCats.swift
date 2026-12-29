// 把 mac/Sources/Cat.swift 畫的貓、Pins.swift 畫的圖釘匯出成 cats.json 給 Windows 版用。改了貓就重跑 zsh shared/export.sh
import AppKit
/// 貓的名字從文字表拿（正體）
let names = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: "words.json"))) as! [String: [String]]
func T(_ k: String) -> String { names[k]![0] }
func f(_ x: CGFloat) -> String { let r = (x * 1000).rounded() / 1000; return r == r.rounded() ? "\(Int(r))" : "\(r)" }
func svg(_ p: CGPath) -> String {
    var s = ""; p.applyWithBlock { let e = $0.pointee, q = e.points; func z(_ i: Int) -> String { f(q[i].x) + "," + f(q[i].y) }
        switch e.type { case .moveToPoint: s += "M" + z(0); case .addLineToPoint: s += "L" + z(0); case .addQuadCurveToPoint: s += "Q" + z(0) + " " + z(1); case .addCurveToPoint: s += "C" + z(0) + " " + z(1) + " " + z(2); default: s += "Z" } }; return s
}
func hex(_ c: CGColor) -> String { let k = NSColor(cgColor: c)!.usingColorSpace(.sRGB)!; return String(format: "#%02X%02X%02X%02X", Int((k.alphaComponent * 255).rounded()), Int((k.redComponent * 255).rounded()), Int((k.greenComponent * 255).rounded()), Int((k.blueComponent * 255).rounded())) }
func piece(_ l: CAShapeLayer) -> [String: Any] {
    var d: [String: Any] = ["d": svg(l.path!)]; if let c = l.fillColor, c.alpha > 0 { d["fill"] = hex(c) }; if let c = l.strokeColor, l.lineWidth > 0 { d["line"] = hex(c); d["w"] = Double(l.lineWidth) }; return d
}
@main struct M { static func main() {
    var cats: [[String: Any]] = [], clip = ""
    for c in Cat.allCases {
        let a = Shape.face(c, 1).0, coat = a.sublayers![0]; clip = svg((coat.mask as! CAShapeLayer).path!)
        var d: [String: Any] = ["id": c.rawValue, "name": c.name, "paper": hex(c.paper), "words": hex(c.words), "ink": hex(c.ink), "collar": hex(c.collar), "mark": hex(c.mark), "tail": hex(c.tail), "iris": hex(c.iris), "mood": c.mood.rawValue]
        d["coat"] = (coat.sublayers ?? []).map { piece($0 as! CAShapeLayer) }; let bare = Shape.face(c, 1, bell: false).0.sublayers!.count; d["face"] = a.sublayers!.enumerated().dropFirst().compactMap { i, l -> [String: Any]? in guard let l = l as? CAShapeLayer else { return nil }; var p = piece(l); if i >= bare { p["bell"] = true }; return p }; cats.append(d)
    }
    let pins: [[String: Any]] = Pin.allCases.map { n in ["tilt": Double(n.tilt), "low": Double(n.box.minY), "high": Double(n.box.maxY), "rest": Double(n.rest), "flat": [n.flat.minX, n.flat.minY, n.flat.width, n.flat.height].map { Double($0) }, "parts": n.parts.map { q -> [String: Any] in var d: [String: Any] = ["d": svg(q.d), "w": Double(q.w), "ink": q.ink.rawValue]; if q.back { d["back"] = true }; if q.edge { d["edge"] = true }; if q.wire { d["wire"] = true }; return d }] }
    let moods = Mood.allCases.map { m in m.parts.map { q -> [String: Any] in var d: [String: Any] = ["d": svg(q.d)]; if let k = q.fill { d["fill"] = k.rawValue }; if let k = q.line { d["line"] = k.rawValue; d["w"] = Double(q.w) }; return d } }
    let all: [String: Any] = ["cats": cats, "pins": pins, "clip": clip, "head": svg(Shape.head), "moods": moods, "paw": svg(Shape.paw)]
    try! JSONSerialization.data(withJSONObject: all, options: [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]).write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
} }
