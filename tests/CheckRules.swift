// 用法見 README：swiftc mac/Sources/Rules.swift tests/CheckRules.swift，再給它 shared/cases.json
import Foundation
@main struct T { static func main() {
    let l = try! JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))) as! [[String: String]]; var bad = 0
    for c in l {
        let what = c["do"]!, raw = c["text"]!, p = raw.components(separatedBy: "|"), s = p.joined() as NSString, a = (p[0] as NSString).length
        let sel = NSRange(location: a, length: p.count > 2 ? (p[1] as NSString).length : 0); var got = ""
        func put(_ c: Rules.Change) -> String {
            let t = s.replacingCharacters(in: c.range, with: c.with) as NSString, e = c.caret.location + c.caret.length
            return t.substring(to: c.caret.location) + "|" + (c.caret.length > 0 ? t.substring(with: c.caret) + "|" : "") + t.substring(from: e)
        }
        func edit(_ r: NSRange, _ x: String) -> String { put(Rules.edit(s, r, x) ?? .init(range: r, with: x, caret: NSRange(location: r.location + (x as NSString).length, length: 0))) }
        func cell(_ x: String) -> Rules.Cell { let n = x.split(separator: ",").map { Int($0)! }; return .init(c: n[0], r: n[1]) }; func say(_ l: [Rules.Cell]) -> String { l.map { "\($0.c),\($0.r)" }.joined(separator: " ") }
        switch what {
        case "enter": got = put(Rules.enter(s, sel)); case "plain": got = put(Rules.enter(s, sel, plain: true))
        case "type": got = edit(sel, c["arg"]!)
        case "back": got = edit(sel.length > 0 ? sel : NSRange(location: a - 1, length: 1), ""); case "del": got = edit(sel.length > 0 ? sel : NSRange(location: a, length: 1), "")
        case "list": got = put(Rules.list(s, sel)); case "tick": got = Rules.tick(s, a).map(put) ?? raw
        case "sum": let x = Rules.sum(raw); got = "\(x.title)/\(x.left)/\(x.done)"
        case "looks": got = Rules.runs(Rules.looks(raw.split(separator: ";").map { let w = $0.split(separator: " ", maxSplits: 2).map(String.init); return Rules.Run(at: Int(w[0])!, len: Int(w[1])!, look: w[2]) }, Int(c["arg"]!)!)).map { "\($0.at) \($0.len) \($0.look)" }.joined(separator: ";")
        case "size": let v = raw.split(separator: " ").map { Double($0)! }, z = Rules.size(v[0], Int(v[1])); got = [z, Rules.row(z), Rules.base(z), Rules.title(z)].map { "\(Int($0))" }.joined(separator: " ")
        case "snap":
            func group(_ x: String) -> Rules.Group { let w = x.split(separator: " ").map(String.init); return .init(x: Double(w[0])!, y: Double(w[1])!, cells: w.dropFirst(2).map(cell)) }
            let near = c["arg"]!.split(separator: ";").map { group(String($0)) }; got = Rules.snap(group(raw), near).map { "\($0.group) \($0.at.c),\($0.at.r)" + ($0.push ? " > " + say($0.cells) : "") } ?? "-"
        case "toss": func nums(_ x: String) -> [Double] { x.split(separator: " ").map { Double($0)! } }; let b = nums(raw), r = nums(c["arg"]!); got = Rules.toss((b[0], b[1], b[2], b[3]), Int(b[4]), (47, 40), (b[5], b[6]), (r[0], r[1], r[2], r[3])).map { "\($0.way.rawValue) \(Int($0.g.x)),\(Int($0.g.y)) " + $0.g.cells.map { "\($0.c),\($0.r)" }.joined(separator: " ") } ?? "-"
        case "press": let l = raw.split(separator: " ").map { cell(String($0)) }, w = c["arg"]!.split(separator: " ").map(String.init), way = Rules.Way(rawValue: w[0])!, z = w.dropFirst().map { Double($0)! }, o = Rules.Press.order(l, way, (way == .column ? z[4] : z[5]) > 0), p = Rules.Press(o.map { (z[2] + Double(l[$0].c) * Rules.across, z[3] + Double(l[$0].r) * Rules.down) }, (z[0], z[1]), way, (z[4], z[5]))
            got = o.map(String.init).joined() + " " + z.dropFirst(6).map { t in o.indices.map { let q = p.at(t, $0); return "\(Int(floor(q.x + 0.5))),\(Int(floor(q.y + 0.5)))" }.joined(separator: " ") }.joined(separator: " / ") + String(format: " 共 %.2f", p.last)
        case "land":
            func group(_ x: String) -> Rules.Group { let w = x.split(separator: " ").map(String.init); return .init(x: Double(w[0])!, y: Double(w[1])!, cells: w.dropFirst(2).map(cell)) }
            let l = c["arg"]!.split(separator: ";").map(String.init), w = l[0].split(separator: " ").map(String.init), (g, z) = Rules.land(group(raw), l.dropFirst().map(group), Rules.Way(rawValue: w[0])!, Double(w[1])!, Double(w[2])!); got = "\(Int(g.x)),\(Int(g.y)) " + (z.map { "\($0.group) \($0.at.c),\($0.at.r)" } ?? "-")
        case "drop": let l = raw.split(separator: " ").map { cell(String($0)) }, r = Rules.without(l, Int(c["arg"]!)!); got = Rules.parts(r).map { say($0.map { r[$0] }) }.joined(separator: " / ")
        case "again": got = say(Rules.again(c["arg"]!.split(separator: " ").map(String.init), raw.split(separator: " ").map { let w = $0.split(separator: "@").map(String.init); return (w[0], cell(w[1])) }))
        case "rows": let w = raw.split(separator: " ").map(String.init); got = say(Rules.rows(Int(w[0])!, Rules.Way(rawValue: w[1])!, Int(w[2])!, back: w.count > 3))
        case "lean": let z = (c["arg"] ?? "").split(separator: " ").map { Double($0)! }; got = raw.split(separator: " ").map { String(format: "%.2f", Rules.lean(String($0), z[0], z[1])) }.joined(separator: " ")
        case "pin": got = raw.split(separator: " ").map { "\(Rules.pin(String($0)))" }.joined(separator: " ")
        case "flow": let w = raw.split(separator: " ").map { Double($0)! }, f = Rules.flow(stride(from: 2, to: w.count, by: 2).map { (w[$0], w[$0 + 1]) }, w[0], w[1]); got = "\(f.rows)" + f.at.map { " \(Int($0.x)),\(Int($0.y))" }.joined()
        case "follow": let w = c["arg"]!.components(separatedBy: "@"); got = w[1].split(separator: " ").map { "\(Rules.follow(Int($0)!, s, sel, w[0]))" }.joined(separator: " ")
        case "title": got = "\(Rules.titleLength(raw as NSString))"; case "copy": got = Rules.forCopy(raw); default: got = "?" }
        if got != c["want"]! { bad += 1; print("✗ \(c["name"]!)\n  要 \(c["want"]!.debugDescription)\n  得 \(got.debugDescription)") }
    }
    print("\(l.count - bad)/\(l.count) 通過"); exit(bad == 0 ? 0 : 1)
} }
