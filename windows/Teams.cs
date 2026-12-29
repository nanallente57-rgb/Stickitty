using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Threading;

/// 排成一隊的貓頭，和 mac/Sources/Lines.swift 同一套。打開來的那幾張位子留著，收起來就回到自己的位子
class Team {
    public static readonly List<Team> All = new List<Team>(); public readonly string Id; public readonly List<Sheet> Cats = new List<Sheet>(); public string Way { get; private set; } public double X { get; private set; } public double Y { get; private set; }
    public Team(string way, double x, double y, string id = null) { Id = id ?? Guid.NewGuid().ToString(); Way = way; X = x; Y = y; All.Add(this); }
    /// 打開時照存的位子排回來；只剩一隻的不算一隊
    public static void Restore() {
        All.Clear(); foreach (var s in Sheet.All) s.Team = null;
        foreach (var g in Sheet.All.Where(s => s.Note.Line != null).GroupBy(s => s.Note.Line.Id).ToList()) {
            var l = g.OrderBy(s => s.Note.Line.N).ThenBy(s => s.Note.Made).ToList(); if (l.Count < 2) { l[0].Note.Line = null; continue; }
            var a = l[0].Note.Line; var q = new Team(a.Way, a.X - Rules.StepX(a.Way) * a.N, a.Y - Rules.StepY(a.Way) * a.N, g.Key); q.Join(l, 0); q.Inside(); q.Settle(-1, false); q.Save();
        }
    }
    public Point At(int i) { return new Point(X + Rules.StepX(Way) * i, Y + Rules.StepY(Way) * i); }
    public Point At(Sheet s) { return At(Math.Max(0, Cats.IndexOf(s))); }
    public Group Group { get { return new Group { X = X, Y = Y, Count = Cats.Count, Way = Way }; } }

    public void Join(IEnumerable<Sheet> l, int i) { l = l.ToList(); Cats.InsertRange(i, l); foreach (var s in l) s.Team = this; }
    public void Move(string way, double x, double y) { Way = way; X = x; Y = y; }
    /// 少了一隻，後面的往前補；只剩一隻就解散
    public void Drop(Sheet s, bool now = true) { Cats.Remove(s); s.Team = null; s.Note.Line = null; if (now) Closed(); }
    public void Closed() { Settle(); if (Cats.Count < 2) Scatter(); else Save(); }
    void Scatter() { foreach (var s in Cats) { var p = At(s); s.Team = null; s.Note.Line = null; if (s.Note.Folded) { s.Note.X = p.X; s.Note.Y = p.Y; } Store.Save(s.Note); } Gone(); }
    /// 併到別隊去了
    public void Gone() { Cats.Clear(); All.Remove(this); }
    static void Clear() { foreach (var q in All) { foreach (var s in q.Cats) s.Team = null; q.Cats.Clear(); } All.Clear(); }
    /// 各就各位。hole：先讓出第幾個位子
    public void Settle(int hole = -1, bool glide = true) { for (int i = 0; i < Cats.Count; i++) if (Cats[i].Note.Folded) { var p = At(hole >= 0 && i >= hole ? i + 1 : i); if (glide) Glide.To(Cats[i], p); else { Glide.Stop(Cats[i]); Cats[i].Put(p); } } }
    public void Save() {
        for (int i = 0; i < Cats.Count; i++) { var n = Cats[i].Note; var p = At(i); n.Line = new Seat { Id = Id, N = i, Way = Way, X = p.X, Y = p.Y }; if (n.Folded) { n.X = p.X; n.Y = p.Y; } Store.Later(n); } Store.Flush();
        string at = X.ToString("R", CultureInfo.InvariantCulture) + "," + Y.ToString("R", CultureInfo.InvariantCulture); if (Prefs.Get("lineAt", "") != at) Prefs.Set("lineAt", at); if (Prefs.Get("lineWay", "") != Way) Prefs.Set("lineWay", Way);
    }
    /// 點一隻，整隊都到前面來
    public void Raise(Sheet s) { foreach (var c in Cats) if (c != s && c.Note.Folded && c.Topmost == s.Topmost) Native.Behind(c, s); }
    /// 橫排、直排互換
    public void Turn() { Way = Way == "row" ? "column" : "row"; Inside(); Settle(); Save(); }
    /// 整隊拉回螢幕裡
    public void Inside() {
        var v = Native.Area(At(0)); int n = Cats.Count - 1;
        X = Math.Max(v.Left + 4, Math.Min(X, v.Right - Shape.HeadW - Rules.StepX(Way) * n - 4)); Y = Math.Max(v.Top + 4, Math.Min(Y, v.Bottom - Shape.HeadH - Rules.StepY(Way) * n - 4));
    }
    /// 從隊伍裡打開：放在隊伍旁邊，別的貓才點得到
    public Point Beside(Sheet s) {
        var p = At(s); var n = s.Note; var v = Native.Area(p); double x = p.X, y = p.Y;
        if (Way == "column") { x = p.X + Shape.HeadW + 7; if (x + n.W > v.Right - 4) x = p.X - n.W - 7; } else { y = p.Y + Shape.HeadH + 5; if (y + n.H > v.Bottom - 4) y = p.Y - n.H - 5; }
        return new Point(Math.Max(v.Left, Math.Min(x, v.Right - n.W - 4)), Math.Max(v.Top, Math.Min(y, v.Bottom - n.H - 4)));
    }

    // ── 一鍵全部收好 ──

    class Before { public bool Folded; public Point At; public Seat Line; }
    static Dictionary<string, Before> before = new Dictionary<string, Before>();
    static List<Sheet> Sheets { get { return Store.Shown.Select(Sheet.Of).Where(s => s != null).ToList(); } }
    static bool Lined(List<Sheet> l) { return l.Count > 0 && l.All(s => s.Note.Folded && (s.Team != null || l.Count == 1)); }
    /// 剛收好、還沒動過：再按一次就全部放回去
    public static bool CanPutBack { get { var l = Sheets; return before.Count > 0 && Lined(l) && l.All(s => before.ContainsKey(s.Note.Id)); } }
    public static void Tidy() {
        if (Sheet.Hidden_) Sheet.HideAll(false); var l = Sheets; if (l.Count == 0) return; if (CanPutBack) { PutBack(); return; }
        if (Lined(l) && All.Count < 2) { foreach (var s in l) s.Hello(0, 600); return; }   // 本來就排好了：大家眨個眼
        foreach (var s in l) if (s.Team == null || !before.ContainsKey(s.Note.Id)) before[s.Note.Id] = new Before { Folded = s.Note.Folded, At = s.Team != null && s.Note.Folded ? s.Team.At(s) : s.Where, Line = s.Note.Line };
        foreach (var s in l) if (!s.Note.Folded) s.Fold(); if (l.Count < 2) return;
        // 有現成的隊伍就排到最長的那隊後面，沒有就排在上次的地方；第一次在右上角排成一列
        var old = All.OrderByDescending(q => q.Cats.Count).FirstOrDefault(); string way = old != null ? old.Way : Prefs.Get("lineWay", "") == "row" ? "row" : "column"; var order = (old != null ? old.Cats : new List<Sheet>()).Concat(l.Where(s => s.Team == null || s.Team != old)).ToList();
        Point? o = old != null ? new Point(old.X, old.Y) : (Point?)null; double ax, ay; var a = Prefs.Get("lineAt", "").Split(','); if (o == null && a.Length == 2 && double.TryParse(a[0], NumberStyles.Float, CultureInfo.InvariantCulture, out ax) && double.TryParse(a[1], NumberStyles.Float, CultureInfo.InvariantCulture, out ay)) { var r = Native.Area(new Point(ax, ay)); r.Inflate(8, 8); if (r.Contains(ax, ay)) o = new Point(ax, ay); }
        var v = Native.Area(o ?? new Point()); var at = o ?? new Point(v.Right - Shape.HeadW - 14, v.Top + 14); bool row = way == "row"; int most = Math.Max(2, (int)((row ? v.Width : v.Height) - 8) / (int)(row ? Rules.Across : Rules.Down)); bool left = row ? at.Y > v.Top + v.Height / 2 : at.X > v.Left + v.Width / 2; Clear();
        for (int i = 0, n = 0; i < order.Count; i += most, n += left ? -1 : 1) {   // 一隊排不下就排第二隊
            var q = new Team(way, at.X + (row ? 0 : Rules.Across * n), at.Y + (row ? Rules.Down * n : 0)); q.Join(order.Skip(i).Take(most), 0); q.Inside(); q.Settle(); q.Save();
        }
        foreach (var q in All.ToList()) if (q.Cats.Count < 2) q.Scatter();
    }
    static void PutBack() {
        var l = Sheets; var was = before; before = new Dictionary<string, Before>(); Clear();
        foreach (var s in l) { Before b; if (!was.TryGetValue(s.Note.Id, out b)) continue; s.Note.Line = b.Line; Glide.Stop(s); if (b.Folded) { s.Note.X = b.At.X; s.Note.Y = b.At.Y; Glide.To(s, b.At); } else s.Turn(false, b.At); Store.Later(s.Note); }
        Restore(); Store.Flush();
    }
}

/// 拖貓頭：平常拖一隻，整隊一起走；按住 Shift 只帶走那一隻。靠近別隻就吸過去
class Carry {
    readonly Sheet lead; readonly Team team, from; readonly List<Team> teams; readonly List<Sheet> cats; readonly Point start; Spot spot;
    public Carry(Sheet s, bool alone) {
        lead = s; var q = s.Team; team = alone ? null : q; from = alone ? q : null; start = q == null ? s.Where : alone ? q.At(s) : new Point(q.X, q.Y); if (from != null) from.Drop(s, false);
        teams = Team.All.Where(t => t != team).ToList(); cats = Sheet.All.Where(c => c != s && c.Team == null && c.Note.Folded && c.IsVisible).ToList(); To(0, 0); if (from != null && !Into(from)) from.Settle();
    }
    bool Into(Team t) { return spot != null && spot.Group < teams.Count && teams[spot.Group] == t; }
    /// x、y：滑鼠從按下去的地方走了多遠
    public void To(double x, double y) {
        x += start.X; y += start.Y; var near = teams.Select(t => t.Group).Concat(cats.Select(c => new Group { X = c.Note.X, Y = c.Note.Y, Count = 1 })).ToList();
        var now = Prefs.Get("lineUp", "1") == "1" ? Rules.Snap(new Group { X = x, Y = y, Count = team == null ? 1 : team.Cats.Count, Way = team?.Way }, near) : null;
        if (now == null ? spot != null : !now.Same(spot)) {
            if (spot != null && spot.Group < teams.Count && (now == null || now.Group != spot.Group)) teams[spot.Group].Settle();
            if (now != null && now.Group < teams.Count) { var q = teams[now.Group]; q.Settle(now.At < q.Cats.Count && now.X == q.X && now.Y == q.Y ? now.At : -1); }   // 插進中間：後面的讓一格
            spot = now;
        }
        if (spot != null) { x = spot.X + Rules.StepX(spot.Way) * spot.At; y = spot.Y + Rules.StepY(spot.Way) * spot.At; }
        if (team != null) { team.Move(team.Way, x, y); team.Settle(-1, false); } else { Glide.Stop(lead); lead.Put(new Point(x, y)); }
    }
    public void Done() {
        if (spot != null) {
            var movers = team != null ? team.Cats.ToList() : new List<Sheet> { lead }; Team q; if (spot.Group < teams.Count) q = teams[spot.Group]; else { q = new Team(spot.Way, spot.X, spot.Y); q.Join(new[] { cats[spot.Group - teams.Count] }, 0); }
            if (team != null) team.Gone(); q.Join(movers, spot.At); q.Move(spot.Way, spot.X, spot.Y); q.Settle(); q.Save(); foreach (var s in q.Cats) if (s.Note.Folded) s.Hello(0, 600);   // 排好了，大家眨個眼
        } else if (team != null) team.Save(); else lead.Keep();
        if (from != null && (from.Cats.Count < 2 || !Into(from))) from.Closed();
    }
}

/// 讓貓頭滑過去，不是跳過去；都到了就停，不會一直跑
static class Glide {
    class Trip { public Point A, B; public double T; } static readonly Dictionary<Sheet, Trip> going = new Dictionary<Sheet, Trip>(); static DispatcherTimer timer; static readonly Stopwatch clock = Stopwatch.StartNew();
    public static void To(Sheet s, Point b) {
        Trip g; if (going.TryGetValue(s, out g) && g.B == b) return; var a = s.Where; if (Math.Abs(a.X - b.X) + Math.Abs(a.Y - b.Y) < .5 || !s.IsVisible || !SystemParameters.ClientAreaAnimation) { Stop(s); s.Put(b); return; }
        going[s] = new Trip { A = a, B = b, T = clock.Elapsed.TotalSeconds }; if (timer == null) { timer = new DispatcherTimer(DispatcherPriority.Render) { Interval = TimeSpan.FromMilliseconds(15) }; timer.Tick += delegate { Step(); }; } timer.Start();
    }
    public static void Stop(Sheet s) { if (going.Remove(s) && going.Count == 0) timer.Stop(); }
    static void Step() { double now = clock.Elapsed.TotalSeconds; foreach (var g in going.ToList()) { double t = Math.Min(1, (now - g.Value.T) / .17), e = 1 - Math.Pow(1 - t, 3); var a = g.Value.A; var b = g.Value.B; if (t >= 1) { Stop(g.Key); g.Key.Put(b); } else g.Key.Put(new Point(a.X + (b.X - a.X) * e, a.Y + (b.Y - a.Y) * e)); } }
}
