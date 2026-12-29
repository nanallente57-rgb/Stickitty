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

    /// 每個字的樣子收成一個數字：1 粗、2 斜、再來三個位元是螢光筆、再三個是底線（0 沒有，1 起是第幾種顏色）、256 刪除線
    public const int Bold = 1, Slant = 2, Struck = 256, Plain = 1 | 2 | 256; public static readonly string[] Marks = { "yellow", "pink", "green", "blue" }, Unders = { "red", "orange", "green", "blue" };
    public static int MarkOf(int k) { return k >> 2 & 7; } public static int UnderOf(int k) { return k >> 5 & 7; } public static int Marked(int k, int n) { return k & ~28 | n << 2; } public static int Undered(int k, int n) { return k & ~224 | n << 5; }
    /// 存檔時寫成字：「bold mark-yellow」。看不懂的字跳過
    public static string Say(int k) { var l = new List<string>(); if ((k & Bold) != 0) l.Add("bold"); if ((k & Slant) != 0) l.Add("italic"); if ((k & Struck) != 0) l.Add("strike"); if (MarkOf(k) > 0) l.Add("mark-" + Marks[MarkOf(k) - 1]); if (UnderOf(k) > 0) l.Add("line-" + Unders[UnderOf(k) - 1]); return string.Join(" ", l); }
    public static int Hear(string s) {
        int k = 0, n; foreach (string w in s.Split(' ')) if (w == "bold") k |= Bold; else if (w == "italic") k |= Slant; else if (w == "strike") k |= Struck; else if (w.StartsWith("mark-") && (n = Array.IndexOf(Marks, w.Substring(5))) >= 0) k = Marked(k, n + 1); else if (w.StartsWith("line-") && (n = Array.IndexOf(Unders, w.Substring(5))) >= 0) k = Undered(k, n + 1);
        return k;
    }
    public static List<Run_> Runs(IList<int> l) { var o = new List<Run_>(); for (int i = 0; i < l.Count;) { int e = i + 1; while (e < l.Count && l[e] == l[i]) e++; if (l[i] != 0) o.Add(new Run_(i, e - i, Say(l[i]))); i = e; } return o; }
    /// 攤成一個字一個數字；檔案被改過、超出文字的部分不管
    public static int[] Looks(IEnumerable<Run_> r, int count) {
        var l = new int[count]; foreach (var x in r) { int k = Hear(x.Look); for (long i = Math.Max(0, x.At), e = Math.Min(count, (long)x.At + x.Len); i < e; i++) l[i] = (l[i] | k) & Plain | (MarkOf(k) > 0 ? k : l[i]) & 28 | (UnderOf(k) > 0 ? k : l[i]) & 224; } return l;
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

    // ── 圖片 ──

    public const double PicGap = 8, PicLeast = 48;
    /// 哪一種圖釘：看檔名，同一張圖永遠一樣，同一張便簽裡接連的幾張都不一樣。去背的圖沒有邊可以夾，只用貓爪、紙膠帶、貓手
    public static int Pin(string file) { int n, s = Told(file, out n); return file.EndsWith(".png") ? new[] { 0, 5, 6 }[(s + n) % 3] : (s + n * 3) % 7; }
    /// 照片微微歪幾度（順時針是正），看檔名決定，所以每次打開都一樣。邊緣最多移動 3 點，碰不到上下的字
    public static double Lean(string file, double w, double h) { int n, s = Told(file, out n); return ((s + n) % 2 == 0 ? 1 : -1) * (.45 + .055 * ((s * 7 + n * 5) % 11)) * Math.Min(2.2, 6 / Math.Max(w, h) * 180 / Math.PI); }
    static int Told(string file, out int n) { var p = file.Split('.'); n = 0; if (p.Length > 1) int.TryParse(p[p.Length - 2], out n); return System.Text.Encoding.UTF8.GetBytes(p[0]).Sum(b => (int)b); }
    /// 同一行下面的幾張圖：由左排到右，放不下就換下一層；每一層佔整數行，下面的字才會踩在虛線上
    public static List<Point_> Flow(IList<Size_> z, double width, double row, out int rows) {
        var at = new List<Point_>(); rows = 0;
        for (int i = 0; i < z.Count;) {
            int e = i; double x = 0, high = 0; while (e < z.Count && (e == i || x + z[e].W <= width)) { x += z[e].W + PicGap; high = Math.Max(high, z[e].H); e++; }
            int n = (int)Math.Ceiling((high + PicGap) / row); x = 0; for (int k = i; k < e; k++) { at.Add(new Point_(x, rows * row + (n * row - high) / 2)); x += z[k].W + PicGap; } rows += n; i = e;
        }
        return at;
    }
    /// 改字之後，釘在第 line 行下面的圖該跟到第幾行。在一行的尾巴按 Enter，圖留在原地，新的一行在圖下面
    public static int Follow(int line, string old, int at, int len, string with) {
        int a = old.Take(at).Count(c => c == '\n'), b = a + old.Skip(at).Take(len).Count(c => c == '\n'), k = with.Count(c => c == '\n'); if (line < a) return line; if (line > b) return line + k - (b - a);
        return with.StartsWith("\n", StringComparison.Ordinal) && LineEnd(old, at + len) == at + len && line == b ? a : a + k;
    }

    // ── 貓頭排隊 ──

    /// 貓頭放在格子上，一隻一格，往右往下變大。位置都從左上角算
    public const double Across = 49, Down = 40, Reach = 16;
    /// 橫的一排是 "row"、直的一列是 "column"
    public static Cell Step(string way) { return way == "row" ? new Cell(1, 0) : new Cell(0, 1); }
    static bool Touch(Cell a, Cell b) { return Math.Abs(a.C - b.C) + Math.Abs(a.R - b.R) == 1; }
    /// 靠在一起的各算一塊；回傳每一塊有哪幾隻
    public static List<List<int>> Parts(IList<Cell> l) {
        var left = Enumerable.Range(0, l.Count).ToList(); var o = new List<List<int>>();
        while (left.Count > 0) { var p = new List<int> { left[0] }; left.RemoveAt(0); for (int k = 0; k < p.Count; k++) { var n = left.Where(i => Touch(l[i], l[p[k]])).ToList(); p.AddRange(n); left.RemoveAll(n.Contains); } p.Sort(); o.Add(p); }
        return o;
    }
    public static bool Whole(IList<Cell> l) { return Parts(l).Count < 2; }
    public static bool Clear(IList<Cell> l) { return l.Distinct().Count() == l.Count; }
    /// 由上而下、由左而右
    public static List<int> Order(IList<Cell> l) { return Enumerable.Range(0, l.Count).OrderBy(i => l[i].R).ThenBy(i => l[i].C).ToList(); }
    /// 拖著的那群現在在 g 的位置，離誰夠近就吸過去；太遠回 null。四面都能靠；同一排、同一列的可以插進中間，把後面的擠開
    public static Spot Snap(Group g, IList<Group> near) {
        double best = double.MaxValue; Spot o = null; var m = g.Cells; Action<double, Spot> see = (d, s) => { if (d < best) { best = d; o = s; } };
        for (int i = 0; i < near.Count; i++) {
            var t = near[i]; double dx = (g.X - t.X) / Across, dy = (g.Y - t.Y) / Down; if (!(Math.Abs(dx) < 1000 && Math.Abs(dy) < 1000)) continue;
            var at = new Cell((int)Round(dx), (int)Round(dy)); var put = m.Select(c => c + at).ToList(); double far = Far((dx - at.C) * Across, (dy - at.R) * Down);
            if (far <= Reach && !put.Any(t.Cells.Contains) && put.Any(a => t.Cells.Any(b => Touch(a, b)))) see(far, new Spot { Group = i, At = at, Cells = t.Cells });
            foreach (string w in new[] { "row", "column" }) {   // 插隊：拖著的那群正好疊在兩隻中間
                var step = Step(w); bool row = w == "row"; var l = m.OrderBy(c => c.C).ThenBy(c => c.R).ToList(); if (!l.Zip(l.Skip(1), (a, b) => (b - a).Equals(step)).All(x => x)) continue; double half = l.Count / 2.0;
                foreach (var c in t.Cells.Where(c => t.Cells.Contains(c + step))) {
                    var q = c + step - l[0]; double x = (dx - q.C + (row ? half : 0)) * Across, y = (dy - q.R + (row ? 0 : half)) * Down; if (!(row ? Math.Abs(x) <= Across / 2 && Math.Abs(y) <= 14 : Math.Abs(y) <= Down / 2 && Math.Abs(x) <= 14)) continue;
                    var into = m.Select(z => z + q).ToList(); var now = Pushed(t.Cells, into, w); if (Whole(now.Concat(into).ToList())) see(row ? Far(x / 2, y) : Far(x, y / 2), new Spot { Group = i, At = q, Cells = now, Push = true });
                }
            }
        }
        return o;
    }
    static double Far(double x, double y) { return Math.Sqrt(x * x + y * y); }
    /// 有貓插進來：擋到的往右（或往下）讓，讓的時候又擠到後面的
    static List<Cell> Pushed(IList<Cell> l, IList<Cell> put, string w) {
        var o = l.ToList(); var there = new HashSet<Cell>(put); foreach (int i in Enumerable.Range(0, l.Count).OrderBy(i => w == "row" ? l[i].C : l[i].R)) { while (there.Contains(o[i])) o[i] = o[i] + Step(w); if (!o[i].Equals(l[i])) there.Add(o[i]); } return o;
    }
    /// 帶走第 i 隻：同一排後面的往前補；後面沒有就換下面的往上補。補了反而會散掉的話，整塊一起靠過來；都不行就留著空位
    public static List<Cell> Without(IList<Cell> l, int i) {
        var p = l[i]; var rest = l.ToList(); rest.RemoveAt(i);
        foreach (var s in new[] { Step("row"), Step("column") }) {
            var run = new HashSet<Cell>(); for (var q = p + s; rest.Contains(q); q = q + s) run.Add(q); var now = rest.Select(c => run.Contains(c) ? c - s : c).ToList(); if (run.Count > 0 && Clear(now) && Whole(now)) return now;
            var b = Parts(rest); if (b.Count == 2) { now = rest.Select((c, k) => b[1].Contains(k) ? c - s : c).ToList(); if (Clear(now) && Whole(now)) return now; }
        }
        return rest;
    }
    /// 排成一排（一列）；一排放 most 隻，排不下就再來一排。back：往左（往上）加
    public static List<Cell> Rows(int n, string way, int most = int.MaxValue, bool back = false) { return Enumerable.Range(0, n).Select(i => { int a = i % most, b = i / most * (back ? -1 : 1); return way == "row" ? new Cell(a, b) : new Cell(b, a); }).ToList(); }
    /// 照上次的樣子：上次就在的回自己那格，新來的補空位，再有多的接在後面
    public static List<Cell> Again(IList<string> ids, IList<KeyValuePair<string, Cell>> was) {
        var o = new Dictionary<string, Cell>(); foreach (var x in was) if (ids.Contains(x.Key)) o[x.Key] = x.Value; var cells = was.Select(x => x.Value).ToList();
        var old = Order(cells).Select(i => was[i]).ToList(); var free = new Queue<Cell>(old.Where(x => !ids.Contains(x.Key)).Select(x => x.Value));
        foreach (string x in ids) {
            if (o.ContainsKey(x)) continue; if (free.Count > 0) { o[x] = free.Dequeue(); continue; } var v = o.Values.ToList(); if (v.Count == 0) { o[x] = new Cell(0, 0); continue; }
            int low = v.Max(c => c.R), wide = v.Max(c => c.C); var last = v.Where(c => c.R == low).Select(c => c.C).ToList(); bool one = v.Count > 1 && v.Select(c => c.C).Distinct().Count() == 1;
            o[x] = !one && (v.Select(c => c.R).Distinct().Count() == 1 || last.Max() < wide) ? new Cell(last.Max() + 1, low) : new Cell(last.Min(), low + 1);
        }
        var l = ids.Select(x => o[x]).ToList(); if (Clear(l) && Whole(l)) return l; var some = old.Take(ids.Count).Select(x => x.Value).ToList(); if (some.Count == ids.Count && Whole(some) && Clear(some)) return some;
        return Rows(ids.Count, cells.Select(c => c.R).Distinct().Count() > cells.Select(c => c.C).Distinct().Count() ? "column" : "row");
    }
    /// 甩出去：放開時夠快（每秒 1200 點以上），就順著甩的方向滑到螢幕邊，貼著邊排好：甩左右是一列，甩上下是一排，放不下就往裡面多排一列。
    /// x、y、w、h：那群的框，n：幾隻，hw、hh：一隻多大，vx、vy：放開時的速度，後面四個：螢幕能用的範圍；lo、hi：沿著邊能放的範圍。太慢回 null
    public static Group Toss(double x, double y, double w, double h, int n, double hw, double hh, double vx, double vy, double rx, double ry, double rw, double rh, out string way, out double lo, out double hi) {
        way = null; lo = hi = 0; if (Math.Sqrt(vx * vx + vy * vy) < 1200) return null; bool side = Math.Abs(vx) >= Math.Abs(vy), fore = (side ? vx : vy) > 0; int most = Math.Max(2, (int)(side ? (rh - 8) / Down : (rw - 8) / Across));
        double edge = side ? (fore ? rx + rw - 4 - hw : rx + 4) : (fore ? ry + rh - 4 - hh : ry + 4), t = Math.Max(0, side ? (edge - (fore ? x + w - hw : x)) / vx : (edge - (fore ? y + h - hh : y)) / vy);
        double len = (Math.Min(n, most) - 1) * (side ? Down : Across) + (side ? hh : hw); lo = (side ? ry : rx) + 4; hi = Math.Max(lo, (side ? ry + rh : rx + rw) - 4 - len); way = side ? "column" : "row";
        double at = Math.Min(hi, Math.Max(lo, Math.Floor((side ? y + h / 2 + vy * t : x + w / 2 + vx * t) - len / 2 + .5))); return new Group { X = side ? edge : at, Y = side ? at : edge, Cells = Rows(n, way, most, fore) };
    }
    /// 滑到邊上時那裡已經有別隻：沿著邊往兩頭找最近的地方，靠得上去就靠，沒靠上也不會疊在一起。整條邊都沒空位，就接在那群的尾巴。way：邊是橫的還是直的；lo、hi：沿著邊能放的範圍
    public static Group Land(Group g, IList<Group> near, string way, double lo, double hi, out Spot spot) {
        Func<Group, Group, bool> over = (q, t) => t.Cells.Any(a => q.Cells.Any(b => Math.Abs(q.X - t.X + (b.C - a.C) * Across) < Across - 2 && Math.Abs(q.Y - t.Y + (b.R - a.R) * Down) < Down - 2));
        for (int k = 0; k < 500; k++) foreach (int s in k == 0 ? new[] { 0 } : new[] { 1, -1 }) {
            var q = new Group { X = g.X + (way == "row" ? s * k * 8 : 0), Y = g.Y + (way == "row" ? 0 : s * k * 8), Cells = g.Cells }; double at = way == "row" ? q.X : q.Y; if (k > 0 && (at < lo || at > hi)) continue;
            spot = Snap(q, near); if (spot != null || !near.Any(t => over(q, t))) return q;
        }
        spot = null; int i = near.ToList().FindIndex(t => over(g, t)); if (i < 0) return g; var c = near[i].Cells;
        spot = new Spot { Group = i, At = way == "row" ? new Cell(c.Max(z => z.C) + 1, c.Min(z => z.R)) : new Cell(c.Min(z => z.C), c.Max(z => z.R) + 1), Cells = c }; return g;
    }
}
/// 甩過去怎麼擠成一列（一排）：整群先照原樣滑過去，最前面的撞到邊停住，後一隻頂上來從中間鑽進去，把前面的往兩邊推開，一隻接一隻。牠們圓圓的，碰到就滾開，不會疊在一起。
/// a：現在的位置，照排好的順序；e：排好後第一隻的位置；v：放開時的速度
class Press {
    /// 擠好之後由上而下（由左而右）是原本的第幾隻。fore：往右、往下甩
    public static List<int> Order(IList<Cell> l, string way, bool fore) {
        Func<int, int> lane = i => way == "column" ? l[i].R : l[i].C, deep = i => (way == "column" ? l[i].C : l[i].R) * (fore ? -1 : 1); var ids = Enumerable.Range(0, l.Count).ToList(); var all = ids.Select(lane).Distinct().OrderBy(z => z).ToList(); var res = new List<int>();
        for (int n = 0; n < all.Count; n++) { var o = new List<int>(); bool up = n * 2 < all.Count; foreach (int i in ids.Where(z => lane(z) == all[n]).OrderBy(deep)) { int k = o.Count; if (k % 2 == 0) o.Insert(k / 2, i); else { o.Insert(up ? k / 2 : k / 2 + 1, i); up = !up; } } res.AddRange(o); }   // 正中間有一隻的時候，輪流從牠上面、下面鑽
        return res;
    }
    readonly bool side; readonly bool[] lead; readonly int[] lane; readonly double dir, gap, step, edge, top, land, end, far, u, pace, slide; readonly double[] m;
    /// 每一隻什麼時候撞到邊、全部擠好要多久
    public readonly double[] Hit; public readonly double Last;
    public Press(IList<Point_> a, Point_ e, string way, double vx, double vy) {
        side = way == "column"; dir = (side ? vx : vy) < 0 ? -1 : 1; gap = side ? Rules.Across : Rules.Down; step = side ? Rules.Down : Rules.Across; m = a.Select(p => (side ? p.X : p.Y) * dir).ToArray(); var n = a.Select(p => side ? p.Y : p.X).ToArray(); top = n.Min();
        lane = n.Select(z => (int)Math.Floor((z - top) / step + .5)).ToArray(); lead = m.Select((z, i) => !m.Where((o, k) => lane[k] == lane[i] && o > z + 1).Any()).ToArray(); int lanes = lane.Max() + 1; edge = (side ? e.X : e.Y) * dir; end = side ? e.Y : e.X; far = Math.Max(0, edge - m.Max()); u = Math.Abs(side ? vx : vy); double late = Math.Max(0, edge - m.Min() - far);
        pace = late == 0 ? 250 : Math.Max(450, late / .7); slide = Math.Min(.45, 2 * far / (u + pace)); Hit = m.Select(z => Math.Max(0, slide + (edge - z - far) / pace)).ToArray(); Last = slide + late / pace; land = Math.Min(end + step * Math.Max(0, a.Count - lanes), Math.Max(end, top + (side ? vy : vx) * (u > 0 ? far / u : 0)));
    }
    public Point_ At(double t, int i) {
        double q = slide > 0 ? Math.Min(1, t / slide) : 1, go = t < slide ? far * q * q * (3 - 2 * q) + u * slide * q * (1 - q) * (1 - q) - pace * slide * q * q * (1 - q) : far + pace * (t - slide), all = 0, sum = 0, own = 0, push = 0; int more = 0; bool first = false; double before = 0;
        for (int k = 0; k < m.Length; k++) { double x = Math.Min(1, (edge - Math.Min(edge, m[k] + go)) / gap), p = lead[k] ? 1 : Math.Sqrt(1 - x * x); if (lane[k] == lane[i]) { if (!first) { first = true; before = all; } own += p; } if (k == i) { sum = all; push = p; } all += p; if (!lead[k]) more++; }
        // 整堆的上緣；自己那一排現在的正中間；擠進去之後的位置。還沒碰到邊的走正中間，一邊擠一邊過去
        double mid = before + own / 2, at = top + (land - top) * (far > 0 ? Math.Min(1, go / far) : 1) + (more > 0 ? (end - land) * (all - (m.Length - more)) / more : 0) + step * (mid + (sum + push / 2 - mid) * push - .5), to = Math.Min(edge, m[i] + go) * dir; return side ? new Point_(to, at) : new Point_(at, to);
    }
}
struct Size_ { public double W, H; public Size_(double w, double h) { W = w; H = h; } } struct Point_ { public double X, Y; public Point_(double x, double y) { X = x; Y = y; } }
/// 第幾格：C 往右、R 往下
struct Cell { public int C, R; public Cell(int c, int r) { C = c; R = r; } public static Cell operator +(Cell a, Cell b) { return new Cell(a.C + b.C, a.R + b.R); } public static Cell operator -(Cell a, Cell b) { return new Cell(a.C - b.C, a.R - b.R); } }
/// 一段連在一起、樣子一樣的字
class Run_ { public int At, Len; public string Look; public Run_(int at, int len, string look) { At = at; Len = len; Look = look; } }
/// 一群貓頭（一隻也算）：0,0 那一格的左上角在 X、Y
class Group { public double X, Y; public IList<Cell> Cells = new[] { new Cell(0, 0) }; }
/// 靠上去之後：靠在第幾群、拖著的那群的 0,0 在哪一格、原本那群各自該在哪一格（Push：有貓插進來，被擠開了）
class Spot { public int Group; public Cell At; public IList<Cell> Cells; public bool Push; public bool Same(Spot o) { return o != null && o.Group == Group && o.At.Equals(At) && o.Push == Push && o.Cells.SequenceEqual(Cells); } }
