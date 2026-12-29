using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Threading;

/// 靠在一起的一群貓頭，和 mac/Sources/Lines.swift 同一套。打開來的那幾張位子留著，收起來就回到自己的位子
class Team {
    public static readonly List<Team> All = new List<Team>(); public readonly string Id; public readonly List<Sheet> Cats = new List<Sheet>(); public List<Cell> Cells { get; private set; } = new List<Cell>();
    public double X { get; private set; } public double Y { get; private set; }   // 0,0 那一格的左上角
    public Team(double x, double y, string id = null) { Id = id ?? Guid.NewGuid().ToString(); X = x; Y = y; All.Add(this); }
    /// 打開時照存的位子排回來；只剩一隻的不算一群
    public static void Restore() {
        All.Clear(); foreach (var s in Sheet.All) s.Team = null;
        foreach (var g in Sheet.All.Where(s => s.Note.Line != null).GroupBy(s => s.Note.Line.Id).ToList()) {
            var l = g.OrderBy(s => s.Note.Made).ToList(); if (l.Count < 2) { l[0].Note.Line = null; continue; } var a = l[0].Note.Line; var c = l.Select(s => s.Note.Line.At).ToList(); if (!Rules.Clear(c)) c = Rules.Rows(l.Count, "column");
            var q = new Team(a.X - a.At.C * Rules.Across, a.Y - a.At.R * Rules.Down, g.Key); q.Join(l, c); q.Inside(); q.Settle(null, null, false); q.Sort();
        }
    }
    public Point At(Cell c) { return new Point(X + c.C * Rules.Across, Y + c.R * Rules.Down); }
    public Cell Cell(Sheet s) { int i = Cats.IndexOf(s); return i < 0 ? new Cell(0, 0) : Cells[i]; }
    public Point At(Sheet s) { return At(Cell(s)); }
    public Group Group { get { return new Group { X = X, Y = Y, Cells = Cells }; } }
    /// 是不是已經排成一排、一列
    public bool Straight(string way) { return Cells.Select(c => way == "row" ? c.R : c.C).Distinct().Count() == 1; }

    public void Join(IList<Sheet> l, IList<Cell> c) { Cats.AddRange(l); Cells = Cells.Concat(c).ToList(); foreach (var s in l) s.Team = this; }
    public void Set(IList<Cell> c) { Cells = c.ToList(); }
    public void Move(double x, double y) { X = x; Y = y; }
    public void Take(Sheet s, IList<Cell> c) { Cats.Remove(s); Cells = c.ToList(); s.Team = null; s.Note.Line = null; }
    /// 併到別群去了
    public void Gone() { Cats.Clear(); Cells = new List<Cell>(); All.Remove(this); }
    static void Clear() { foreach (var q in All.ToList()) { foreach (var s in q.Cats) s.Team = null; q.Gone(); } }
    /// 少了一隻，後面的往前補
    public void Drop(Sheet s) { int i = Cats.IndexOf(s); if (i < 0) return; var p = At(Cells[i]); Take(s, Rules.Without(Cells, i)); Settle(null, p); Sort(); }
    /// 沒有靠在一起的拆成幾群，只剩一隻的就不算；第一格移到 0,0，再存檔
    public void Sort() {
        var p = Rules.Parts(Cells); var c = Cells; var l = Cats.ToList(); if (p.Count > 1) { Cats.Clear(); Cells = new List<Cell>(); for (int n = 0; n < p.Count; n++) { var q = n == 0 ? this : new Team(X, Y); q.Join(p[n].Select(i => l[i]).ToList(), p[n].Select(i => c[i]).ToList()); if (n > 0) q.Sort(); } }
        if (Cats.Count < 2) { Scatter(); return; } var o = new Cell(Cells.Min(x => x.C), Cells.Min(x => x.R)); var at = At(o); X = at.X; Y = at.Y; Cells = Cells.Select(x => x - o).ToList(); Save();
    }
    void Scatter() { foreach (var s in Cats) { var p = At(s); s.Team = null; s.Note.Line = null; if (s.Note.Folded) { s.Note.X = p.X; s.Note.Y = p.Y; } Store.Save(s.Note); } Gone(); }
    /// 各就各位。to：先擠到這些格子；from：從哪裡開始擠，近的先動、遠的晚一點
    public void Settle(IList<Cell> to = null, Point? from = null, bool glide = true) {
        to = to ?? Cells; for (int i = 0; i < Cats.Count; i++) if (Cats[i].Note.Folded) { var p = At(to[i]); if (glide) Glide.To(Cats[i], p, from == null ? 0 : Math.Max(0, (p - from.Value).Length / Rules.Across - 1) * .035); else { Glide.Stop(Cats[i]); Cats[i].Put(p); } }
    }
    static string Say(double v) { return v.ToString("R", CultureInfo.InvariantCulture); }
    public void Save() {
        for (int i = 0; i < Cats.Count; i++) { var n = Cats[i].Note; var p = At(Cells[i]); n.Line = new Seat { Id = Id, At = Cells[i], X = p.X, Y = p.Y }; if (n.Folded) { n.X = p.X; n.Y = p.Y; } Store.Later(n); } Store.Flush();
        string at = Say(X) + "," + Say(Y), shape = string.Join(";", Cats.Zip(Cells, (s, c) => s.Note.Id + " " + c.C + " " + c.R)); if (Prefs.Get("lineAt", "") != at) Prefs.Set("lineAt", at); if (Prefs.Get("lineShape", "") != shape) Prefs.Set("lineShape", shape);
    }
    /// 點一隻，整群都到前面來
    public void Raise(Sheet s) { foreach (var c in Cats) if (c != s && c.Note.Folded && c.Topmost == s.Topmost) Native.Behind(c, s); }
    /// 排成一排、一列
    public void Lay(string way) { var p = new Point(X, Y); Again(Rules.Rows(Cats.Count, way, Most(way, p), Back(way, p))); Inside(); Settle(); Sort(); }
    /// 換成這些格子；沒說順序就照原本的由上而下、由左而右
    public void Again(IList<Cell> c, IList<int> o = null) { var l = (o ?? Rules.Order(Cells)).Select(i => Cats[i]).ToList(); Cats.Clear(); Cats.AddRange(l); Cells = c.ToList(); }
    /// 甩過去接在別隻後面，整條比螢幕還長：全部重排，貼著邊折成兩列
    public void Fit(string way, Point p) {
        var k = Cells.Select(c => way == "row" ? c.C : c.R).ToList(); int n = Most(way, p); if (k.Max() - k.Min() < n) return; if (way == "row") Y = p.Y; else X = p.X; Again(Rules.Rows(Cats.Count, way, n, Back(way, p)));
    }
    static bool Back(string way, Point p) { var v = Native.Area(p); return way == "row" ? p.Y > v.Top + v.Height / 2 : p.X > v.Left + v.Width / 2; }
    /// 這個螢幕一排（一列）最多放幾隻
    static int Most(string way, Point p) { var v = Native.Area(p); return Math.Max(2, (int)(way == "row" ? (v.Width - 8) / Rules.Across : (v.Height - 8) / Rules.Down)); }
    public Rect Box { get { return new Rect(At(new Cell(Cells.Min(c => c.C), Cells.Min(c => c.R))), At(new Cell(Cells.Max(c => c.C), Cells.Max(c => c.R))) + new Vector(Shape.HeadW, Shape.HeadH)); } }
    /// 整群拉回螢幕裡
    public void Inside() { var b = Box; var v = Native.Area(b.TopLeft); X += Math.Max(v.Left + 4, Math.Min(b.X, v.Right - b.Width - 4)) - b.X; Y += Math.Max(v.Top + 4, Math.Min(b.Y, v.Bottom - b.Height - 4)) - b.Y; }
    /// 打開其中一張：放在整群旁邊，別的貓才點得到
    public Point Beside(Sheet s) {
        var p = At(s); var n = s.Note; var b = Box; var v = Native.Area(p); double x = p.X, y = p.Y;
        if (b.Width > b.Height * 1.3) { y = b.Bottom + 5; if (y + n.H > v.Bottom - 4) y = b.Top - n.H - 5; } else { x = b.Right + 7; if (x + n.W > v.Right - 4) x = b.Left - n.W - 7; }
        return new Point(Math.Max(v.Left, Math.Min(x, v.Right - n.W - 4)), Math.Max(v.Top, Math.Min(y, v.Bottom - n.H - 4)));
    }
    /// 這一隻的哪一邊是空的：提示的小字放那裡才不會蓋到別隻
    public bool Free(Sheet s, int c, int r) { return !Cells.Contains(Cell(s) + new Cell(c, r)); }

    // ── 一鍵全部收好 ──

    class Before { public bool Folded; public Point At; public Seat Line; }
    static Dictionary<string, Before> before = new Dictionary<string, Before>();
    static List<Sheet> Sheets { get { return Store.Shown.Select(Sheet.Of).Where(s => s != null).ToList(); } }
    static bool Lined(List<Sheet> l) { return l.Count > 0 && l.All(s => s.Note.Folded && (s.Team != null || l.Count == 1)); }
    /// 剛收好、還沒動過：再按一次就全部放回去
    public static bool CanPutBack { get { var l = Sheets; return before.Count > 0 && Lined(l) && l.All(s => before.ContainsKey(s.Note.Id)); } }
    static bool Number(string s, out double v) { return double.TryParse(s, NumberStyles.Float, CultureInfo.InvariantCulture, out v); }
    /// 上次的樣子：哪一隻在哪一格
    static List<KeyValuePair<string, Cell>> Last() { var o = new List<KeyValuePair<string, Cell>>(); foreach (string x in Prefs.Get("lineShape", "").Split(';')) { var w = x.Split(' '); int c, r; if (w.Length == 3 && int.TryParse(w[1], out c) && int.TryParse(w[2], out r)) o.Add(new KeyValuePair<string, Cell>(w[0], new Cell(c, r))); } return o; }
    public static void Tidy() {
        if (Sheet.Hidden_) Sheet.HideAll(false); var l = Sheets; if (l.Count == 0) return; if (CanPutBack) { PutBack(); return; }
        // 有現成的一群就照牠們的樣子和位置，沒有就照上次的；第一次在右上角排成一列
        var old = All.OrderByDescending(q => q.Cats.Count).FirstOrDefault(); string kind = Prefs.Get("lineAs", ""); bool last = kind != "row" && kind != "column"; var was = old != null ? old.Cats.Zip(old.Cells, (s, c) => new KeyValuePair<string, Cell>(s.Note.Id, c)).ToList() : Last();
        Point? o = old != null ? new Point(old.X, old.Y) : (Point?)null; double ax, ay; var a = Prefs.Get("lineAt", "").Split(','); if (o == null && a.Length == 2 && Number(a[0], out ax) && Number(a[1], out ay)) { var z = Native.Area(new Point(ax, ay)); z.Inflate(8, 8); if (z.Contains(ax, ay)) o = new Point(ax, ay); }
        var v = Native.Area(o ?? new Point()); var at = o ?? new Point(v.Right - Shape.HeadW - 14, v.Top + 14); var first = Rules.Order(was.Select(x => x.Value).ToList()).Select(i => was[i].Key).ToList(); var order = first.Select(i => l.FirstOrDefault(s => s.Note.Id == i)).Where(s => s != null).Concat(l.Where(s => !first.Contains(s.Note.Id))).ToList();
        Func<string, List<Cell>> rows = w => Rules.Rows(order.Count, w, Most(w, at), Back(w, at)); var now = last && was.Count > 0 ? Rules.Again(order.Select(s => s.Note.Id).ToList(), was) : rows(kind == "row" ? "row" : "column");
        if (last && (now.Max(c => c.C) - now.Min(c => c.C) + 1 > Most("row", at) || now.Max(c => c.R) - now.Min(c => c.R) + 1 > Most("column", at))) now = rows(now.Select(c => c.R).Distinct().Count() == 1 ? "row" : "column");
        if (Lined(l) && All.Count < 2 && (order.Count < 2 || order.Zip(now, (s, c) => old != null && old.Cell(s).Equals(c)).All(x => x))) { foreach (var s in l) s.Hello(0, 600); return; }   // 本來就排好了：大家眨個眼
        foreach (var s in l) if (s.Team == null || !before.ContainsKey(s.Note.Id)) before[s.Note.Id] = new Before { Folded = s.Note.Folded, At = s.Team != null && s.Note.Folded ? s.Team.At(s) : s.Where, Line = s.Note.Line };
        foreach (var s in l) if (!s.Note.Folded) s.Fold(); if (l.Count < 2) return; Clear(); var t = new Team(at.X, at.Y); t.Join(order, now); t.Inside(); t.Settle(); t.Sort();
    }
    static void PutBack() {
        var l = Sheets; var was = before; before = new Dictionary<string, Before>(); Clear();
        foreach (var s in l) { Before b; if (!was.TryGetValue(s.Note.Id, out b)) continue; s.Note.Line = b.Line; Glide.Stop(s); if (b.Folded) { s.Note.X = b.At.X; s.Note.Y = b.At.Y; Glide.To(s, b.At); } else s.Turn(false, b.At); Store.Later(s.Note); }
        Restore(); Store.Flush();
    }
}

/// 拖貓頭：平常拖一隻，整群一起走；按住 Shift 只帶走那一隻。靠近別隻就吸過去，靠到中間就把別隻擠開
class Carry {
    readonly Sheet lead; readonly Team team, from; readonly List<Team> teams; readonly List<Sheet> cats; readonly Point start; IList<Cell> mine;
    /// 帶走一隻時：原本的格子（牠那格空著）、補上之後的格子
    readonly List<Cell> hole, shut; readonly Cell seat; bool home;
    Spot spot; Vector off; double since; Point aim; DispatcherTimer timer; readonly List<KeyValuePair<double, Point>> trail = new List<KeyValuePair<double, Point>>();
    public Carry(Sheet s, bool alone) {
        lead = s; var q = s.Team; team = alone ? null : q; from = alone ? q : null; start = q == null ? s.Where : alone ? q.At(s) : new Point(q.X, q.Y); mine = team != null ? team.Cells : new List<Cell> { new Cell(0, 0) };
        if (from != null) { int i = from.Cats.IndexOf(s); seat = from.Cells[i]; hole = from.Cells.ToList(); hole.RemoveAt(i); shut = Rules.Without(from.Cells, i); from.Take(s, hole); home = true; }
        teams = Team.All.Where(t => t != team).ToList(); cats = Sheet.All.Where(c => c != s && c.Team == null && c.Note.Folded && c.IsVisible).ToList();
        foreach (var c in team != null ? team.Cats : new List<Sheet> { s }) Glide.Stop(c); aim = start; off = s.Where - (team != null ? team.At(s) : start); since = Glide.Now;
    }
    List<Group> Near { get { return teams.Select(t => t.Group).Concat(cats.Select(c => new Group { X = c.Note.X, Y = c.Note.Y })).ToList(); } }
    /// x、y：滑鼠從按下去的地方走了多遠
    public void To(double x, double y) {
        if (trail.Count == 0 || trail.Last().Value != new Point(x, y)) { trail.Add(new KeyValuePair<double, Point>(Glide.Now, new Point(x, y))); if (trail.Count > 40) trail.RemoveRange(0, 20); }
        var p = new Point(start.X + x, start.Y + y); bool back = from != null && Math.Sqrt(x * x + y * y) <= Rules.Reach;
        if (from != null && back != home) { home = back; from.Set(back ? hole : shut); if (spot == null || !spot.Push || spot.Group >= teams.Count || teams[spot.Group] != from) from.Settle(null, start); }   // 走遠了，後面的才補上來
        var near = Near; var now = Prefs.Get("lineUp", "1") == "1" && !back ? Rules.Snap(new Group { X = p.X, Y = p.Y, Cells = mine }, near) : null; var there = back ? start : now == null ? p : new Point(near[now.Group].X + now.At.C * Rules.Across, near[now.Group].Y + now.At.R * Rules.Down);
        bool same = now == null ? spot == null : now.Same(spot);
        if (!same) {
            if (spot != null && spot.Push && (now == null || !now.Push || now.Group != spot.Group)) teams[spot.Group].Settle(null, aim);
            if (now != null && now.Push) { var q = teams[now.Group]; q.Settle(now.Cells, there); for (int i = 0; i < q.Cats.Count; i++) if (!now.Cells[i].Equals(q.Cells[i])) q.Cats[i].Hello(0, 500); }   // 被擠的瞇一下眼
            off = aim + Left - there; since = Glide.Now;   // 吸過去、拉開都是滑的
        }
        spot = now; aim = there; Place();
    }
    /// 還差多少沒滑到
    Vector Left { get { if (Glide.Still) return new Vector(); double t = Math.Min(1, (Glide.Now - since) / .13); return off * Math.Pow(1 - t, 3); } }
    void Place() {
        var e = Left; var p = aim + e; if (team != null) { team.Move(p.X, p.Y); team.Settle(null, null, false); } else lead.Put(p);
        if (e.Length < .01) { if (timer != null) { timer.Stop(); timer = null; } } else if (timer == null) { timer = new DispatcherTimer(DispatcherPriority.Render) { Interval = TimeSpan.FromMilliseconds(10) }; timer.Tick += delegate { Place(); }; timer.Start(); }
    }
    /// 放開前那一瞬間有多快；停下來才放就是 0
    Vector Speed { get { double t = Glide.Now; var l = trail.Where(z => z.Key > t - .09).ToList(); if (l.Count < 2 || l.Last().Key <= t - .05 || l.Last().Key - l[0].Key <= .012) return new Vector(); return (l.Last().Value - l[0].Value) / (l.Last().Key - l[0].Key); } }
    /// 甩出去：整群貼著螢幕邊排好；那裡有別隻就靠過去。edge：貼著邊的那個位置
    bool Toss(Vector v, out string way, out Point edge) {
        way = null; edge = aim; if (home || Prefs.Get("lineUp", "1") != "1") return false; var r = Native.Area(aim); var b = team != null ? team.Box : new Rect(aim.X, aim.Y, Shape.HeadW, Shape.HeadH); double lo, hi; Spot s;
        var t = Rules.Toss(b.X, b.Y, b.Width, b.Height, mine.Count, Shape.HeadW, Shape.HeadH, v.X, v.Y, r.X, r.Y, r.Width, r.Height, out way, out lo, out hi); if (t == null) return false; var l = Near; edge = new Point(t.X, t.Y); var g = Rules.Land(t, l, way, lo, hi, out s);
        if (spot != null && spot.Push && (s == null || !s.Push || s.Group != spot.Group)) teams[spot.Group].Settle(null, aim); if (team != null) team.Again(g.Cells, Press.Order(mine, way, (way == "column" ? v.X : v.Y) > 0)); mine = g.Cells.ToList();
        spot = s; aim = s == null ? new Point(g.X, g.Y) : new Point(l[s.Group].X + s.At.C * Rules.Across, l[s.Group].Y + s.At.R * Rules.Down); return true;
    }
    /// 回傳是不是甩出去的
    public bool Done() {
        if (timer != null) { timer.Stop(); timer = null; } if (team != null) team.Move(aim.X, aim.Y); var v = Speed; string way; Point edge; var at = team != null ? team.Cats.ToDictionary(s => s, s => team.At(s)) : new Dictionary<Sheet, Point> { { lead, aim } }; bool flung = Toss(v, out way, out edge); if (team != null) team.Move(aim.X, aim.Y); var all = team != null ? team.Cats.ToList() : new List<Sheet> { lead };
        Action<List<Point>> slide = to => { if (flung) Glide.Toss(all, all.Select(s => at[s]).ToList(), to, way, v); };
        if (home && from != null) { from.Join(new[] { lead }, new[] { seat }); from.Settle(); from.Sort(); return false; }
        if (spot != null) {
            Team q; if (spot.Group < teams.Count) { q = teams[spot.Group]; q.Set(spot.Cells); } else { var g = Near[spot.Group]; q = new Team(g.X, g.Y); q.Join(new[] { cats[spot.Group - teams.Count] }, spot.Cells); }
            var c = mine.Select(z => z + spot.At).ToList(); if (team != null) team.Gone(); q.Join(all, c); if (flung) { q.Fit(way, edge); q.Inside(); } slide(all.Select(s => q.At(s)).ToList()); q.Settle(); q.Sort(); foreach (var s in q.Cats.ToList()) if (s.Note.Folded) s.Hello(0, 600);   // 排好了，大家眨個眼
        } else if (team != null) { slide(all.Select(s => team.At(s)).ToList()); team.Settle(); team.Sort(); } else { if (flung) slide(new List<Point> { aim }); else Glide.To(lead, aim); lead.Note.X = aim.X; lead.Note.Y = aim.Y; Store.Save(lead.Note); }
        if (from != null && from.Cats.Count > 0) from.Sort(); return flung;
    }
}

/// 讓貓頭滑過去，不是跳過去：像彈簧一樣，慢慢讓開、稍微過頭再回來。都到了就停，不會一直跑
static class Glide {
    class Trip { public Point P, B; public Vector V; public double Go, W = 17, Z = .74; public Func<double, Point?> Way; } static readonly Dictionary<Sheet, Trip> going = new Dictionary<Sheet, Trip>(); static DispatcherTimer timer; static readonly Stopwatch clock = Stopwatch.StartNew(); static double last;
    public static double Now { get { return clock.Elapsed.TotalSeconds; } } public static bool Still { get { return Force ?? !SystemParameters.ClientAreaAnimation; } }
    /// 測試用：不管系統有沒有關掉動畫
    public static bool? Force;
    /// 半路改去別的地方，速度接著走，不會頓一下
    public static void To(Sheet s, Point b, double wait = 0) {
        Trip g; if (going.TryGetValue(s, out g)) { if (g.B != b) { g.B = b; g.Way = null; } return; } var a = s.Where; if ((a - b).Length < .5 || !s.IsVisible || Still) { s.Put(b); return; }
        going[s] = new Trip { P = a, B = b, Go = Now + Math.Min(wait, .2) }; Run();
    }
    /// 甩出去的：接著放開時的速度滑，一隻隻擠到邊上，不會衝過頭；撞到的時候瞇一下眼。a：現在排成的樣子，b：要去的地方
    public static void Toss(IList<Sheet> l, IList<Point> a, IList<Point> b, string way, Vector v) {
        var p = new Press(a.Select(z => new Point_(z.X, z.Y)).ToList(), new Point_(b[0].X, b[0].Y), way, v.X, v.Y); bool line = b.Select((z, i) => (z - b[0] - (way == "row" ? new Vector(i * Rules.Across, 0) : new Vector(0, i * Rules.Down))).Length < 1).All(z => z); const double k = 45;   // 折成兩列的那種就各走各的
        Func<double, double, double> cap = (s, d) => s * d <= 0 ? 0 : Math.Max(-k * Math.Abs(d), Math.Min(k * Math.Abs(d), s));
        for (int n = 0; n < l.Count; n++) {
            int i = n; var s = l[i]; if (!s.Note.Folded) continue; if (!s.IsVisible || Still) { Stop(s); s.Put(b[i]); continue; } var d = b[i] - s.Where;
            going[s] = new Trip { P = s.Where, V = new Vector(cap(v.X, d.X), cap(v.Y, d.Y)), B = b[i], Go = Now, W = line ? k : 14, Z = 1, Way = line ? t => { if (t >= p.Last) return null; var o = p.At(t, i); return new Point(o.X, o.Y); } : (Func<double, Point?>)null }; s.Hello((int)(p.Hit[i] * 1000), 600);
        } if (going.Count > 0) Run();
    }
    static void Run() {
        if (timer == null) { timer = new DispatcherTimer(DispatcherPriority.Render) { Interval = TimeSpan.FromMilliseconds(10) }; timer.Tick += delegate { Step(); }; } if (!timer.IsEnabled) { last = Now; timer.Start(); }
    }
    public static void Stop(Sheet s) { if (going.Remove(s) && going.Count == 0) timer.Stop(); }
    static void Step() {
        double t = Now, dt = Math.Min(.05, t - last); int n = Math.Max(1, (int)Math.Ceiling(dt / .004)); double h = dt / n; last = t;
        foreach (var x in going.Where(x => x.Value.Go <= t).ToList()) { var g = x.Value; double w = g.W, z = g.Z; var on = g.Way == null ? null : g.Way(t - g.Go); var b = on ?? g.B; for (int i = 0; i < n; i++) { g.V += (-w * w * (g.P - b) - 2 * z * w * g.V) * h; g.P += g.V * h; } if (on == null && (g.P - g.B).Length < .4 && g.V.Length < 12) { Stop(x.Key); x.Key.Put(g.B); } else x.Key.Put(g.P); }
    }
}
