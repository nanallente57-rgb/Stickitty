import AppKit
import Carbon.HIToolbox

/// 有全域快速鍵的動作。rawValue 會存進設定，別改
enum Act: String, CaseIterable, Identifiable {
    case new, hide, line
    var id: String { rawValue }
    @MainActor var name: String { [.new: T("new"), .hide: T("hideShow"), .line: T("lineUpBack")][self]! }
}
struct Key: Codable, Equatable {
    var code: UInt32, mods: UInt32   // Carbon 的鍵碼和修飾鍵
    static let new = Key(code: UInt32(kVK_ANSI_N), mods: UInt32(controlKey | optionKey)), hide = Key(code: UInt32(kVK_ANSI_H), mods: UInt32(controlKey | optionKey)), line = Key(code: UInt32(kVK_ANSI_L), mods: UInt32(controlKey | optionKey))
}

@MainActor final class Hotkeys {
    static let shared = Hotkeys()
    var fire: (Act) -> Void = { _ in }
    private var refs: [EventHotKeyRef] = [], ready = false

    /// 重新登記；回傳登記不到的（被別的 App 佔走）
    @discardableResult func reload() -> [Act] {
        if !ready {
            ready = true; var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
            InstallEventHandler(GetApplicationEventTarget(), { _, e, _ in
                var id = EventHotKeyID(); GetEventParameter(e, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &id); let n = Int(id.id)
                MainActor.assumeIsolated { if Act.allCases.indices.contains(n) { Hotkeys.shared.fire(Act.allCases[n]) } }; return noErr
            }, 1, &spec, nil, nil)
        }
        pause(); var bad: [Act] = []
        for (i, a) in Act.allCases.enumerated() {
            guard let k = Prefs.key(a) else { continue }; var ref: EventHotKeyRef?
            RegisterEventHotKey(k.code, k.mods, EventHotKeyID(signature: 0x5354434B, id: UInt32(i)), GetApplicationEventTarget(), 0, &ref); if let ref { refs.append(ref) } else { bad.append(a) }
        }
        return bad
    }
    /// 正在錄新的快速鍵時先停掉
    func pause() { refs.forEach { UnregisterEventHotKey($0) }; refs = [] }
}

extension Key {
    private static let f = [kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10, kVK_F11, kVK_F12]
    init?(_ e: NSEvent) {
        var m = 0; let f = e.modifierFlags
        if f.contains(.command) { m |= cmdKey }; if f.contains(.option) { m |= optionKey }; if f.contains(.control) { m |= controlKey }; if f.contains(.shift) { m |= shiftKey }
        guard Self.f.contains(Int(e.keyCode)) || m & (cmdKey | optionKey | controlKey) != 0 else { return nil }
        self.init(code: UInt32(e.keyCode), mods: UInt32(m))
    }
    var flags: NSEvent.ModifierFlags {
        var f: NSEvent.ModifierFlags = []; let m = Int(mods)
        if m & cmdKey != 0 { f.insert(.command) }; if m & optionKey != 0 { f.insert(.option) }; if m & controlKey != 0 { f.insert(.control) }; if m & shiftKey != 0 { f.insert(.shift) }; return f
    }
    /// 選單右邊顯示用的字（小寫字母才不會多出 ⇧）
    var letter: String {
        let special: [Int: String] = [kVK_Space: " ", kVK_Return: "\r", kVK_Tab: "\t", kVK_Delete: "\u{8}", kVK_Escape: "\u{1b}", kVK_LeftArrow: "\u{F702}", kVK_RightArrow: "\u{F703}", kVK_UpArrow: "\u{F700}", kVK_DownArrow: "\u{F701}"]
        if let s = special[Int(code)] { return s }; if let i = Self.f.firstIndex(of: Int(code)) { return String(UnicodeScalar(0xF704 + i)!) }
        guard let src = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(), let p = TISGetInputSourceProperty(src, kTISPropertyUnicodeKeyLayoutData) else { return "?" }
        let data = Unmanaged<CFData>.fromOpaque(p).takeUnretainedValue() as Data; var dead: UInt32 = 0, n = 0, out = [UniChar](repeating: 0, count: 4)
        data.withUnsafeBytes { _ = UCKeyTranslate($0.bindMemory(to: UCKeyboardLayout.self).baseAddress!, UInt16(code), UInt16(kUCKeyActionDisplay), 0, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysBit), &dead, 4, &n, &out) }
        return String(utf16CodeUnits: out, count: n).lowercased()
    }
    @MainActor var label: String {
        let m = Int(mods); var s = ""; if m & controlKey != 0 { s += "⌃" }; if m & optionKey != 0 { s += "⌥" }; if m & shiftKey != 0 { s += "⇧" }; if m & cmdKey != 0 { s += "⌘" }
        let names: [Int: String] = [kVK_Space: T("space"), kVK_Return: "↩", kVK_Tab: "⇥", kVK_Delete: "⌫", kVK_Escape: "esc", kVK_LeftArrow: "←", kVK_RightArrow: "→", kVK_UpArrow: "↑", kVK_DownArrow: "↓"]
        return s + (names[Int(code)] ?? Self.f.firstIndex(of: Int(code)).map { "F\($0 + 1)" } ?? letter.uppercased())
    }
}
