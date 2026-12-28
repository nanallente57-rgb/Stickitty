import Foundation

/// 介面的四種語言。文字都在 shared/words.json，Windows 版讀同一份
enum Lang: String, CaseIterable {
    case tw = "zh-Hant", cn = "zh-Hans", en, ja   // 順序和文字表一樣；rawValue 會存進設定
    var name: String { ["Traditional Chinese", "Simplified Chinese", "English", "Japanese"][Self.allCases.firstIndex(of: self)!] }   // 語言的選擇一律用英文，看不懂現在這種語言的人也找得到
    /// 照系統的語言猜；四種以外的用英文
    static func of(_ s: String) -> Lang {
        let s = s.lowercased(); if s.hasPrefix("zh") { return s.contains("hant") || ["-tw", "-hk", "-mo"].contains { s.contains($0) } && !s.contains("hans") ? .tw : .cn }; return s.hasPrefix("ja") ? .ja : .en
    }
}
@MainActor enum Words {
    private static let all: [String: [String]] = Bundle.main.url(forResource: "words", withExtension: "json").flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode([String: [String]].self, from: $0) } ?? [:]
    private(set) static var now = pick()
    private static func pick() -> Lang { Lang(rawValue: UserDefaults.standard.string(forKey: "lang") ?? "") ?? Lang.of(Locale.preferredLanguages.first ?? "en") }
    /// 設定裡換了語言
    static func refresh() { now = pick() }
    /// 還有幾件沒做
    static func left(_ n: Int, _ done: Int) -> String { n > 0 ? T("left", n) : done > 0 ? T("allDone") : "" }
    static func get(_ id: String) -> String { let i = Lang.allCases.firstIndex(of: now)!; guard let w = all[id], w.count > i else { assertionFailure(id); return id }; return w[i] }
}
/// 查文字表；{0} 換成後面給的
@MainActor func T(_ id: String, _ a: Any? = nil) -> String { let s = Words.get(id); return a.map { s.replacingOccurrences(of: "{0}", with: "\($0)") } ?? s }
