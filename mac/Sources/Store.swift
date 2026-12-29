import AppKit

/// 一張便簽。一張一個 JSON 檔，格式寫在 shared/note-format.md，Windows 版讀寫同一種
final class Note: Codable {
    var id = UUID().uuidString.lowercased(), text = "", cat = Cat.white
    var styles: [Rules.Run] = [], font = "", size = Rules.normal   // 粗、斜、刪除線、螢光筆、底線；整張的字體和大小
    var pictures: [Rules.Pic] = []            // 圖檔放在同一個資料夾
    var look = Look.card, lines = false       // 白底／整張毛色；有沒有虛線
    var alpha = 1.0, top = true, folded = false
    var x = 0.0, y = 0.0, w = 250.0, h = 218.0   // 左上角起算；收起來時 w、h 仍是打開的大小
    var line: Seat?                           // 和哪幾隻靠在一起、在哪一格
    var made = Date(), changed = Date(), gone: Date?
    enum Look: String, Codable { case card, fur }
    /// 靠在一起的一群：id 是哪一群，col、row 是第幾格，x、y 是這一格的左上角
    struct Seat: Codable, Equatable {
        var id: String, col: Int, row: Int, x: Double, y: Double; var cell: Rules.Cell { .init(c: col, r: row) }
        init(id: String, col: Int, row: Int, x: Double, y: Double) { self.id = id; self.col = col; self.row = row; self.x = x; self.y = y }
        enum Keys: String, CodingKey { case id, col, row, x, y, seat, way }
        /// 1.1 還沒公開時的試用版只有一排、一列：seat 是第幾個
        init(from d: Decoder) throws {
            let c = try d.container(keyedBy: Keys.self); id = try c.decode(String.self, forKey: .id); x = try c.decode(Double.self, forKey: .x); y = try c.decode(Double.self, forKey: .y); func near(_ n: Int) -> Int { min(9999, max(-9999, n)) }
            if let n = try c.decodeIfPresent(Int.self, forKey: .seat) { let r = try c.decode(Rules.Way.self, forKey: .way) == .row; col = r ? near(n) : 0; row = r ? 0 : near(n) } else { col = near(try c.decode(Int.self, forKey: .col)); row = near(try c.decode(Int.self, forKey: .row)) }
        }
    }
    enum CodingKeys: String, CodingKey { case id, text, styles, pictures, font, size, cat, look, lines, alpha, top, folded, x, y, w, h, line, made, changed, gone }
    init() {}
    /// 少了哪一項就用預設值，舊檔案、Windows 版的檔案都讀得進來
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self); id = try c.decode(String.self, forKey: .id); text = try c.decode(String.self, forKey: .text)
        func get<T: Decodable>(_ k: CodingKeys, _ v: T) -> T { ((try? c.decodeIfPresent(T.self, forKey: k)) ?? nil) ?? v }
        cat = get(.cat, .white); look = get(.look, .card); lines = get(.lines, false); alpha = min(1, max(LongCat.least, get(.alpha, 1))); top = get(.top, true); folded = get(.folded, false)
        x = get(.x, 0); y = get(.y, 0); w = get(.w, 250); h = get(.h, 218); made = get(.made, Date()); changed = get(.changed, Date()); gone = try? c.decodeIfPresent(Date.self, forKey: .gone)
        styles = get(.styles, []); pictures = get(.pictures, []).filter { $0.file.hasPrefix(id + ".") && !$0.file.contains("/") && $0.w >= 1 && $0.h >= 1 && $0.w < 9999 && $0.h < 9999 }; font = get(.font, ""); size = min(60, max(8, get(.size, Rules.normal))); line = (try? c.decodeIfPresent(Seat.self, forKey: .line)) ?? nil
    }
    var face: Face { Face(rawValue: font) ?? .plain }
    /// 清單、提示裡叫什麼：第一行字；只有圖就叫圖片
    @MainActor var name: String { let t = Rules.sum(text).title; return !t.isEmpty ? t : pictures.isEmpty ? T("blank") : T("picture") }
    var empty: Bool { pictures.isEmpty && text.allSatisfy { $0.isWhitespace || $0 == "☐" || $0 == "☑" } }
}

@MainActor enum Store {
    static let folder: URL = {
        let u = URL.applicationSupportDirectory.appending(path: "Stickitty/Notes", directoryHint: .isDirectory); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u
    }()
    private(set) static var notes: [Note] = []
    static var shown: [Note] { notes.filter { $0.gone == nil }.sorted { $0.made < $1.made } }
    static var bin: [Note] { notes.filter { $0.gone != nil }.sorted { $0.gone! > $1.gone! } }
    private static var waiting: Set<String> = [], timer: Timer?
    private static let out: JSONEncoder = { let e = JSONEncoder(); e.dateEncodingStrategy = .iso8601; e.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]; return e }()
    private static let `in`: JSONDecoder = { let d = JSONDecoder(); d.dateDecodingStrategy = .iso8601; return d }()
    private static func file(_ n: Note) -> URL { folder.appending(path: n.id + ".json") }

    /// 讀不懂的檔案留在原地不動，不會被蓋掉或刪掉
    static func load() {
        let f = FileManager.default; for t in (try? f.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [] where t.pathExtension == "tmp" { tidy(t) }
        let l = (try? f.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        notes = l.filter { $0.pathExtension == "json" }.compactMap { u in (try? Data(contentsOf: u)).flatMap { try? `in`.decode(Note.self, from: $0) }.flatMap { $0.id + ".json" == u.lastPathComponent ? $0 : nil } }
        sweep(); stray()
    }
    /// 沒有便簽在用的圖：便簽已經不在的，或拿掉超過一天的（剛拿掉的還能復原）。讀不懂的便簽，它的圖也不動
    static func stray() {
        let f = FileManager.default, l = (try? f.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [], used = Set(notes.flatMap { $0.pictures.map(\.file) }), known = Set(notes.map(\.id))
        for u in l where ["jpg", "png"].contains(u.pathExtension) && !used.contains(u.lastPathComponent) {
            let id = u.deletingPathExtension().deletingPathExtension().lastPathComponent; if known.contains(id) ? ((try? u.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? Date()).timeIntervalSinceNow < -86400 : !f.fileExists(atPath: folder.appending(path: id + ".json").path) { try? f.removeItem(at: u) }
        }
    }
    /// 存一張圖
    static func write(_ d: Data, _ name: String) -> Bool { do { try put(d, folder.appending(path: name)); return true } catch { trouble(error); return false } }
    /// 刪掉滿 30 天的，連檔案一起真的刪掉。打開 App、每天換日（睡著就等醒來）、打開選單時都會做，所以一直開著也會清
    static func sweep() { let old = Date().addingTimeInterval(-Double(Rules.daysInBin) * 86400); for n in bin where n.gone! < old { erase(n) } }
    static func has(_ n: Note) -> Bool { notes.contains { $0 === n } }
    static func add(_ n: Note) { notes.append(n); save(n) }
    /// 真的刪掉
    static func erase(_ n: Note) { notes.removeAll { $0 === n }; waiting.remove(n.id); for u in [temp(file(n)), file(n)] + pictures(n) { try? FileManager.default.removeItem(at: u) } }
    private static func pictures(_ n: Note) -> [URL] { ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).filter { $0.lastPathComponent.hasPrefix(n.id + ".") && ["jpg", "png"].contains($0.pathExtension) } }

    private static func temp(_ u: URL) -> URL { u.appendingPathExtension("tmp") }
    /// 先寫到旁邊再換過去，寫到一半斷電也不會壞掉原本的
    private static func put(_ d: Data, _ u: URL) throws {
        let t = temp(u); do { try d.write(to: t); if rename(t.path, u.path) != 0 { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) } } catch { try? FileManager.default.removeItem(at: t); throw error }
    }
    /// 上次寫到一半留下來的：便簽還在就丟掉它；只剩它一份而且讀得懂，就拿它當便簽
    private static func tidy(_ t: URL) {
        let u = t.deletingPathExtension(), f = FileManager.default; if !f.fileExists(atPath: u.path), let d = try? Data(contentsOf: t), (try? `in`.decode(Note.self, from: d)) != nil, rename(t.path, u.path) == 0 { return }; try? f.removeItem(at: t)
    }

    /// 停手 0.4 秒才寫檔；結束前一定寫完
    static func later(_ n: Note) {
        waiting.insert(n.id); timer?.invalidate(); let t = Timer(timeInterval: 0.4, repeats: false) { _ in MainActor.assumeIsolated { flush() } }; t.tolerance = 0.1; RunLoop.main.add(t, forMode: .common); timer = t
    }
    static func save(_ n: Note) { waiting.insert(n.id); flush() }
    static func flush() {
        timer?.invalidate(); timer = nil
        for n in notes where waiting.contains(n.id) {
            do { try put(out.encode(n), file(n)); waiting.remove(n.id) } catch { trouble(error) }
        }
    }
    private static var told = false
    /// 存不進去（例如磁碟滿了）要講，而且只講一次
    private static func trouble(_ e: Error) {
        guard !told else { return }; told = true
        DispatchQueue.main.async { let a = NSAlert(); a.messageText = T("saveBad"); a.informativeText = T("saveSay", e.localizedDescription); NSApp.activate(); a.runModal(); told = false }
    }
}

enum Prefs {
    static let d = UserDefaults.standard
    static func setup() {
        d.register(defaults: ["cat": "", "look": "card", "lines": false, "size": Rules.normal, "lineUp": true, "mark": 1, "under": 1])   // cat 空的＝輪流換；look、lines 跟著上次選的
        if !d.bool(forKey: "keysSet") { set(.new, .new); set(.hide, .hide); d.set(true, forKey: "keysSet") }
        if !d.bool(forKey: "lineKeySet") { set(.line, .line); d.set(true, forKey: "lineKeySet") }   // 1.1 才有的快速鍵
    }
    static func key(_ a: Act) -> Key? { d.data(forKey: "key.\(a.rawValue)").flatMap { try? JSONDecoder().decode(Key.self, from: $0) } }
    static func set(_ a: Act, _ k: Key?) { d.set(k.flatMap { try? JSONEncoder().encode($0) }, forKey: "key.\(a.rawValue)") }
    /// 面板、設定用哪隻貓的顏色：指定的那隻，或最近一張新便簽的
    static var face: Cat { Cat(rawValue: d.string(forKey: "cat") ?? "") ?? Cat(rawValue: d.string(forKey: "lastCat") ?? "") ?? .orange }
    static var panel: Bool { d.bool(forKey: "panel") }
    /// 新便簽用哪隻貓
    static func nextCat() -> Cat {
        if let c = Cat(rawValue: d.string(forKey: "cat") ?? "") { return c }
        let c = Cat.next(after: Cat(rawValue: d.string(forKey: "lastCat") ?? "")); d.set(c.rawValue, forKey: "lastCat"); return c
    }
}
