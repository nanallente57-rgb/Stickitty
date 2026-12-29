import AppKit

/// 便簽的字體。rawValue 會存進檔案，Windows 版用同一組名字，各自找最像的字體
enum Face: String, CaseIterable {
    case plain = "", round, note, pencil, doll
    @MainActor var name: String { T("font." + (rawValue.isEmpty ? "plain" : rawValue)) }
    /// 選單裡拿來看樣子的字
    @MainActor static var sample: String { T("font.sample") }

    private static var kept: [String: NSFont] = [:]
    /// 依語言排好順序的字體：前面的沒有這個字，就用後面的
    private func family(_ l: Lang, _ heavy: Bool) -> [String] {
        let tc = l != .cn, ab = { (t: String, s: String) in tc ? [t, s] : [s, t] }
        switch self {
        case .plain: return []
        case .round: return (l == .ja ? ["HiraMaruProN-W4"] : []) + ab("STYuanti-TC-" + (heavy ? "Bold" : "Regular"), "STYuanti-SC-" + (heavy ? "Bold" : "Regular")) + ["HiraMaruProN-W4"]
        case .note: return ab("HannotateTC-W" + (heavy ? "7" : "5"), "HannotateSC-W" + (heavy ? "7" : "5"))
        case .pencil: return (l == .ja ? [heavy ? "Klee-Demibold" : "Klee-Medium"] : []) + ab("HanziPenTC-W" + (heavy ? "5" : "3"), "HanziPenSC-W" + (heavy ? "5" : "3"))
        case .doll: return ab("DFWaWaTC-W5", "DFWaWaSC-W5") + ["HiraMaruProN-W4"]
        }
    }
    /// weight：0 一般、1 標題、2 粗、3 標題又加粗
    @MainActor func font(_ size: CGFloat, _ weight: Int = 0) -> NSFont {
        let l = Words.now, key = "\(rawValue) \(size) \(weight) \(l.rawValue)"; if let f = Self.kept[key] { return f }
        let w = [NSFont.Weight.regular, .semibold, .bold, .heavy][weight], plain = NSFont.systemFont(ofSize: size, weight: w), have = family(l, weight > 0).filter { NSFont(name: $0, size: size) != nil }; var f = plain
        if let first = have.first {
            var d = NSFontDescriptor(name: first, size: size), rest = have.dropFirst(); if self == .round, l != .ja, let r = plain.fontDescriptor.withDesign(.rounded) { d = r; rest = have[...] }   // 英文、數字用系統的圓體，中文接圓體
            f = NSFont(descriptor: d.addingAttributes([.cascadeList: rest.map { NSFontDescriptor(name: $0, size: size) }]), size: size) ?? plain
        }
        Self.kept[key] = f; return f
    }
    /// 一段字要怎麼寫：字體本身沒有粗的就描粗一點，斜的一律用歪的
    @MainActor func style(_ size: CGFloat, title: Bool, _ look: Int) -> [NSAttributedString.Key: Any] {
        let bold = look & Rules.bold != 0, w = (title ? 1 : 0) + (bold ? 2 : 0), thin = self == .doll || self == .round && Words.now == .ja
        return [.font: font(size, w), .obliqueness: look & Rules.slant != 0 ? 0.2 : 0, .strokeWidth: self == .plain ? 0 : thin ? [0, -2.5, -3.5, -5][w] : [0, 0, -1.5, -3][w]]
    }
    /// 有些字體 macOS 要用到才下載。選了還沒有的，就請系統去拿，拿到再重畫
    @MainActor func fetch(_ done: @escaping @MainActor () -> Void) {
        let l = family(Words.now, false); guard let first = l.first, NSFont(name: first, size: 14) == nil else { return }
        CTFontDescriptorMatchFontDescriptorsWithProgressHandler([CTFontDescriptorCreateWithNameAndSize(first as CFString, 14)] as CFArray, nil) { state, _ in
            if state == .didFinish { DispatchQueue.main.async { MainActor.assumeIsolated { Self.kept = [:]; done() } } }; return true
        }
    }
}
extension NSAttributedString.Key { static let look = NSAttributedString.Key("look") }

/// 螢光筆和底線的顏色，順序和 Rules.marks、Rules.unders 一樣
enum Pen {
    private static func c(_ h: Int) -> NSColor { NSColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1) }
    static let marks = [0xFFE04A, 0xFFAFCB, 0xA9E58F, 0x9BD9FF].map(c), unders = [0xF2604C, 0xF7A325, 0x4DB56A, 0x4A90E2].map(c)
}
