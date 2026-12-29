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

    // ── 字的樣子 ──

    /// 每個字的樣子收成一個數字：1 粗、2 斜、再來三個位元是螢光筆、再三個是底線（0 沒有，1 起是第幾種顏色）
    public const int Bold = 1, Slant = 2; public static readonly string[] Marks = { "yellow", "pink", "green", "blue" }, Unders = { "red", "orange", "green", "blue" };
    public static int MarkOf(int k) { return k >> 2 & 7; } public static int UnderOf(int k) { return k >> 5 & 7; } public static int Marked(int k, int n) { return k & ~28 | n << 2; } public static int Undered(int k, int n) { return k & ~224 | n << 5; }
    /// 存檔時寫成字：「bold mark-yellow」。看不懂的字跳過
    public static string Say(int k) { var l = new List<string>(); if ((k & Bold) != 0) l.Add("bold"); if ((k & Slant) != 0) l.Add("italic"); if (MarkOf(k) > 0) l.Add("mark-" + Marks[MarkOf(k) - 1]); if (UnderOf(k) > 0) l.Add("line-" + Unders[UnderOf(k) - 1]); return string.Join(" ", l); }
    public static int Hear(string s) {
        int k = 0, n; foreach (string w in s.Split(' ')) if (w == "bold") k |= Bold; else if (w == "italic") k |= Slant; else if (w.StartsWith("mark-") && (n = Array.IndexOf(Marks, w.Substring(5))) >= 0) k = Marked(k, n + 1); else if (w.StartsWith("line-") && (n = Array.IndexOf(Unders, w.Substring(5))) >= 0) k = Undered(k, n + 1);
        return k;
    }
    public static List<Run_> Runs(IList<int> l) { var o = new List<Run_>(); for (int i = 0; i < l.Count;) { int e = i + 1; while (e < l.Count && l[e] == l[i]) e++; if (l[i] != 0) o.Add(new Run_(i, e - i, Say(l[i]))); i = e; } return o; }
    /// 攤成一個字一個數字；檔案被改過、超出文字的部分不管
    public static int[] Looks(IEnumerable<Run_> r, int count) {
        var l = new int[count]; foreach (var x in r) { int k = Hear(x.Look); for (long i = Math.Max(0, x.At), e = Math.Min(count, (long)x.At + x.Len); i < e; i++) l[i] = (l[i] | k) & 3 | (MarkOf(k) > 0 ? k : l[i]) & 28 | (UnderOf(k) > 0 ? k : l[i]) & 224; } return l;
    }
    /// 一段字換成另一段之後，新的每個字是什麼樣子：只是加減圓圈的行照舊，其他用正在用的樣子
    public static List<int> Carry(string old, IList<int> looks, string now, int pen) {
        var a = old.Split('\n'); var b = now.Split('\n'); var o = new List<int>(); int at = 0;
        for (int i = 0; i < b.Length; i++) {
            if (i > 0) o.Add(0); int m = b[i] != "" && IsMark(b[i][0]) ? 1 : 0; string body = b[i].Substring(m); if (m > 0) o.Add(0); bool keep = false; int k = 0;
            if (a.Length == b.Length) { k = a[i] != "" && IsMark(a[i][0]) ? 1 : 0; keep = a[i].Substring(k) == body; } for (int j = 0; j < body.Length; j++) o.Add(keep ? looks[at + k + j] : pen); if (a.Length == b.Length) at += a[i].Length + 1;
        }
        return o;
    }

    // ── 字的大小 ──

    public static readonly double[] Sizes = { 12, 14, 16, 18, 21, 24, 28 }; public const double Normal = 14; static double Round(double x) { return Math.Floor(x + .5); }
    public static double Size(double s, int step) { int i = Enumerable.Range(0, Sizes.Length).OrderBy(n => Math.Abs(Sizes[n] - s)).First(); return Sizes[Math.Min(Sizes.Length - 1, Math.Max(0, i + step))]; }
    /// 一行多高、字的底在哪、標題多大
    public static double Row(double s) { return Round(s * 1.5 + 5); } public static double Base(double s) { return Round(Row(s) - s * .5 - 1); } public static double Title(double s) { return Round(s * 8 / 7); }

    // ── 貓頭排隊 ──

    /// 橫的一排是 "row"、直的一列是 "column"。位置都從左上角算
    public const double Across = 49, Down = 40, Reach = 16;
    public static double StepX(string way) { return way == "row" ? Across : 0; } public static double StepY(string way) { return way == "row" ? 0 : Down; }
    /// 拖著的那隻（或那隊，Count 隻）現在在 g 的位置，離誰夠近就吸過去；太遠回 null。只拖一隻的時候，可以插進隊伍中間
    public static Spot Snap(Group g, IList<Group> near) {
        double best = double.MaxValue; Spot o = null;
        for (int n = 0; n < near.Count; n++) foreach (string way in new[] { "row", "column" }) {
            var t = near[n]; if ((t.Way ?? way) != way || (g.Way ?? way) != way) continue; double sx = StepX(way), sy = StepY(way); int k = n;
            Action<int, double, double, bool> see = (at, x, y, inside) => { double a = g.X - x - sx * at, b = g.Y - y - sy * at, d = Math.Sqrt(a * a + b * b); if ((inside || d <= Reach) && d < best) { best = d; o = new Spot { Group = k, At = at, Way = way, X = x, Y = y }; } };
            see(t.Count, t.X, t.Y, false); see(0, t.X - sx * g.Count, t.Y - sy * g.Count, false);
            if (g.Count == 1 && t.Way != null) {   // 在隊伍裡面滑：離哪個位子最近就是哪個，其他的讓開
                double along = way == "row" ? g.X - t.X : g.Y - t.Y, off = way == "row" ? g.Y - t.Y : g.X - t.X, one = sx + sy; if (Math.Abs(off) <= Reach && along >= -Reach && along <= one * t.Count) see(Math.Min(t.Count, Math.Max(0, (int)Round(along / one))), t.X, t.Y, true);
            }
        }
        return o;
    }
}
/// 一段連在一起、樣子一樣的字
class Run_ { public int At, Len; public string Look; public Run_(int at, int len, string look) { At = at; Len = len; Look = look; } }
/// 可以靠上去的：一隻（Way 是 null），或排好的一隊
struct Group { public double X, Y; public int Count; public string Way; }
/// 靠上去之後：靠在第幾個、排在第幾位、整隊從哪裡開始
class Spot { public int Group, At; public string Way; public double X, Y; public bool Same(Spot o) { return o != null && o.Group == Group && o.At == At && o.Way == Way && o.X == X && o.Y == Y; } }
