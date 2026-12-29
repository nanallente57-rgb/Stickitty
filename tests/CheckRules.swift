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
        switch what {
        case "enter": got = put(Rules.enter(s, sel)); case "plain": got = put(Rules.enter(s, sel, plain: true))
        case "type": got = edit(sel, c["arg"]!)
        case "back": got = edit(sel.length > 0 ? sel : NSRange(location: a - 1, length: 1), ""); case "del": got = edit(sel.length > 0 ? sel : NSRange(location: a, length: 1), "")
        case "list": got = put(Rules.list(s, sel)); case "tick": got = Rules.tick(s, a).map(put) ?? raw
        case "sum": let x = Rules.sum(raw); got = "\(x.title)/\(x.left)/\(x.done)"
        case "looks": got = Rules.runs(Rules.looks(raw.split(separator: ";").map { let w = $0.split(separator: " ", maxSplits: 2).map(String.init); return Rules.Run(at: Int(w[0])!, len: Int(w[1])!, look: w[2]) }, Int(c["arg"]!)!)).map { "\($0.at) \($0.len) \($0.look)" }.joined(separator: ";")
        case "size": let v = raw.split(separator: " ").map { Double($0)! }, z = Rules.size(v[0], Int(v[1])); got = [z, Rules.row(z), Rules.base(z), Rules.title(z)].map { "\(Int($0))" }.joined(separator: " ")
        case "snap":
            func group(_ x: String) -> Rules.Group { let w = x.split(separator: " ").map(String.init); return .init(x: Double(w[0])!, y: Double(w[1])!, count: Int(w[2])!, way: w.count > 3 ? Rules.Way(rawValue: w[3]) : nil) }
            got = Rules.snap(group(raw), c["arg"]!.split(separator: ";").map { group(String($0)) }).map { "\($0.group) \($0.at) \($0.way.rawValue) \(Int($0.x)) \(Int($0.y))" } ?? "-"
        case "title": got = "\(Rules.titleLength(raw as NSString))"; case "copy": got = Rules.forCopy(raw); default: got = "?" }
        if got != c["want"]! { bad += 1; print("✗ \(c["name"]!)\n  要 \(c["want"]!.debugDescription)\n  得 \(got.debugDescription)") }
    }
    print("\(l.count - bad)/\(l.count) 通過"); exit(bad == 0 ? 0 : 1)
} }
