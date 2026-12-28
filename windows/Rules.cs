using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;

/// 待辦的打字規則，和 mac/Sources/Rules.swift 是同一套，兩邊都要通過 shared/cases.json。
/// 便簽的內容就是一段純文字，行首有 ☐ 或 ☑ 的那一行就是待辦。
struct Change { public int At, Length; public string With; public int Caret, Select;
    public Change(int at, int length, string with, int caret, int select = 0) { At = at; Length = length; With = with; Caret = caret; Select = select; } }

static class Rules {
    public const char Open = '\u2610', Done = '\u2611';
    public const int LongestTitle = 24, DaysInBin = 30;
    public static bool IsMark(char c) { return c == Open || c == Done; }
    public static int LineStart(string s, int i) { while (i > 0 && s[i - 1] != '\n') i--; return i; }
    public static int LineEnd(string s, int i) { while (i < s.Length && s[i] != '\n') i++; return i; }
    /// 這一行的圓圈；不是待辦就回 '\0'。i 是行首
    public static char Mark(string s, int i) { return i < s.Length && IsMark(s[i]) && (i == 0 || s[i - 1] == '\n') ? s[i] : '\0'; }
    static bool Blank(string s) { return s.All(c => c == ' ' || c == '\t' || c == '\u3000'); }

    /// 待辦裡按 Enter 接下一項；空的一項再按一次就離開清單；plain（Shift+Enter）只換行
    public static Change Enter(string s, int at, int len, bool plain = false) {
        int l = LineStart(s, at);
        if (plain || at <= l || Mark(s, l) == '\0') return new Change(at, len, "\n", at + 1);
        if (len == 0) {
            int e = LineEnd(s, at);
            if (Blank(s.Substring(l + 1, e - l - 1))) return new Change(l, e - l, "", l);
            if (at == l + 1) return new Change(l, 0, Open + "\n", at + 2);
        }
        return new Change(at, Swallow(s, at, len, "\n" + Open), "\n" + Open, at + 2);
    }
    static int Swallow(string s, int at, int len, string with) {
        int e = at + len;
        return len > 0 && Mark(s, e) != '\0' && !with.EndsWith("\n") && !(with == "" && at == LineStart(s, at)) ? len + 1 : len;
    }
    /// 其他每一次改動：打字、刪除、貼上
    public static Change Edit(string s, int at, int len, string insert) {
        string t = insert.Replace("\r\n", "\n").Replace('\r', '\n').Replace('\u2028', '\n').Replace('\u2029', '\n');
        int l = LineStart(s, at); bool todo = at > l && Mark(s, l) != '\0';
        if (len == 0 && at == l && Mark(s, l) != '\0' && t != "" && !t.EndsWith("\n")) { at++; todo = true; }
        if (t.Length > 1) {
            var o = new List<string>(); int n = 0;
            foreach (string x in t.Split('\n')) {
                string m, body; Peel(x, out m, out body);
                o.Add((n++ == 0 ? (at == l && !todo ? m : "") : m == "" && todo && !Blank(body) ? Open.ToString() : m) + body);
            }
            t = string.Join("\n", o);
        }
        return new Change(at, Swallow(s, at, len, t), t, at + t.Length);
    }
    static readonly string[,] Peels = { { @"^\s*(?:[-*+]\s+)?\[ \]\s+", "☐" }, { @"^\s*(?:[-*+]\s+)?\[[xX]\]\s+", "☑" }, { @"^\s*[☐□]\s?", "☐" }, { @"^\s*[☑☒✅]\s?", "☑" } };
    public static void Peel(string x, out string mark, out string body) {
        for (int i = 0; i < 4; i++) { var r = Regex.Match(x, Peels[i, 0]); if (r.Success) { mark = Peels[i, 1]; body = x.Substring(r.Length); return; } }
        mark = ""; body = x;
    }
    /// 清單按鈕：選到的幾行全部變待辦；已經都是的話就變回普通文字
    public static Change List(string s, int at, int len) {
        int last = at + len; if (len > 0 && s[last - 1] == '\n') last--;
        int a = LineStart(s, at), e = LineEnd(s, last); var old = s.Substring(a, e - a).Split('\n');
        Func<string, bool> has = x => x != "" && IsMark(x[0]); bool some = old.Any(x => !Blank(x)), off = old.Where(x => !some || !Blank(x)).All(has);
        string t = string.Join("\n", old.Select(x => off ? (has(x) ? x.Substring(1) : x) : has(x) || (some && Blank(x)) ? x : Open + x));
        return len > 0 ? new Change(a, e - a, t, a, t.Length) : new Change(a, e - a, t, Math.Max(a, at + t.Length - (e - a)));
    }
    /// 打勾／取消；不是待辦就回 null
    public static Change? Tick(string s, int i) {
        int l = LineStart(s, i); char m = Mark(s, l); if (m == '\0') return null;
        return new Change(l, 1, (m == Open ? Done : Open).ToString(), i);
    }
    public static int TitleLength(string s) { int e = LineEnd(s, 0); return e <= LongestTitle && Mark(s, 0) == '\0' ? e : 0; }
    public static void Sum(string text, out string title, out int left, out int done) {
        title = ""; left = done = 0;
        foreach (string x in text.Split('\n')) {
            char m = x == "" ? '\0' : x[0]; if (m == Open) left++; else if (m == Done) done++;
            if (title == "") title = (IsMark(m) ? x.Substring(1) : x).Trim();
        }
        if (title.Length > LongestTitle) { int n = LongestTitle - 1; if (char.IsHighSurrogate(title[n - 1])) n--; title = title.Substring(0, n) + "…"; }
    }
    /// 拷貝到別的地方時，圓圈後面空一格比較好讀
    public static string ForCopy(string s) { return string.Join("\n", s.Split('\n').Select(x => x != "" && IsMark(x[0]) ? x[0] + " " + x.Substring(1) : x)); }
}
