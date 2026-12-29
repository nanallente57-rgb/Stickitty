using System;
using static Words;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Animation;
using System.Windows.Media.Effects;
using System.Windows.Shapes;
using System.Windows.Threading;

/// 貼在螢幕上的一張便簽。視窗四周多留 Pad 給影子
class Sheet : Window {
    public static readonly List<Sheet> All = new List<Sheet>(); public static bool Hidden_ { get; private set; }
    public const double Pad = 18, LeastW = 172, LeastH = 96;
    public readonly Note Note; public readonly Page Page; public Team Team; public IntPtr Before;   // 叫出來之前在用的視窗，Esc 時還回去
    readonly Canvas root = new Canvas(); readonly Path paper = new Path(), grip = new Path(); readonly Border box = new Border(), hold = new Border(); readonly Face face; readonly TextBlock label = new TextBlock(); readonly List<Tool> tools = new List<Tool>();
    Point? perch, opened; bool over, menu;

    public static Sheet Of(Note n) { return All.FirstOrDefault(s => s.Note == n); }
    public static Sheet Show_(Note n) { var s = Of(n); if (s == null) { s = new Sheet(n); All.Add(s); if (!Hidden_) { s.Show(); s.Hello(); } } else if (!Hidden_) s.Raise(); return s; }
    /// 新的一張，貼在滑鼠附近，馬上可以打字
    /// 新的一張：平常放在滑鼠旁邊；從哪一張按的，就依序找那一張的右邊、下邊、左邊，要放得下、沒有別張
    public static Sheet Fresh(Sheet by = null) {
        var before = Native.GetForegroundWindow(); var n = new Note { CatId = Prefs.NextCat(), Look = Prefs.Get("look", "card"), Lines = Prefs.Get("lines", "") == "1", Font = Prefs.Get("font", ""), Size = Prefs.Size }; var m = Native.Cursor(); m = new Point(m.X / Native.Scale, m.Y / Native.Scale); var v = Native.Area(m); double x = m.X - 60, y = m.Y - 20, edge = 12;
        if (by != null && !by.Note.Folded) { Func<Sheet, Rect> at = s => new Rect(s.Left + Pad, s.Top + Pad, s.Width - 2 * Pad, s.Height - 2 * Pad); var f = at(by); v = Native.Area(new Point(f.X + f.Width / 2, f.Y + 20)); var room = v; room.Inflate(.5, .5);
            var l = new[] { new Rect(f.Right + 12, f.Y, n.W, n.H), new Rect(f.X, f.Bottom + 12, n.W, n.H), new Rect(f.X - 12 - n.W, f.Y, n.W, n.H) }.Where(r => room.Contains(r)).ToList(); int k = l.FindIndex(r => !All.Any(s => s.IsVisible && at(s).IntersectsWith(r))); if (l.Count > 0) { x = l[Math.Max(k, 0)].X; y = l[Math.Max(k, 0)].Y; edge = 0; }
        }
        Action settle = () => { x = Math.Min(Math.Max(x, v.Left + edge), v.Right - n.W - edge); y = Math.Min(Math.Max(y, v.Top + edge), v.Bottom - n.H - edge); };
        settle(); for (int i = 0; i < 12 && All.Any(s => s.IsVisible && Math.Abs(s.Note.X - x) + Math.Abs(s.Note.Y - y) < 28); i++) { x += 26; y += 26; if (x > v.Right - n.W - 12 || y > v.Bottom - n.H - 12) { x = v.Left + 40; y = v.Top + 40; } } settle();
        n.X = x; n.Y = y; Store.Add(n); var t = Show_(n); t.Before = before; t.Write(); return t;
    }
    public static void HideAll(bool h) { Hidden_ = h; foreach (var s in All) if (h) { s.Hide(); foreach (var p in s.Page.Photos) p.Sleep(); } else { s.Show(); s.Page.Relay(); s.Raise(); s.Hello(); } if (h) Bubble.Hide_(); }
    public static void Rescue(Note n) { n.Gone = null; if (Store.Notes.Contains(n)) Store.Save(n); else Store.Add(n); if (Hidden_) HideAll(false); Show_(n).Keep(); }
    /// 螢幕換了，跑到外面的拉回來
    public static void Gather() { foreach (var q in Team.All) { q.Inside(); q.Settle(null, null, false); q.Save(); } foreach (var s in All) if (s.Team == null || !s.Note.Folded) s.Inside(); }
    /// 從清單裡點一張：打開、拿到最前面
    public static void Find(Note n) { var before = Native.GetForegroundWindow(); if (Hidden_) HideAll(false); var s = Show_(n); if (n.Folded) s.Fold(); s.Before = before; s.Write(); }

    Sheet(Note n) {
        Note = n; n.W = Math.Max(n.W, LeastW); n.H = Math.Max(n.H, LeastH); Page = new Page(n.Text, Rules.Looks(n.Styles, n.Text.Length), n.Pictures.Where(p => Pics.There(p.File)).ToList(), n.Id); face = new Face(this);
        WindowStyle = WindowStyle.None; AllowsTransparency = true; Background = Brushes.Transparent; ShowInTaskbar = false; ShowActivated = false; ResizeMode = ResizeMode.NoResize; WindowStartupLocation = WindowStartupLocation.Manual; UseLayoutRounding = true; FontFamily = Words.Font; Topmost = n.Top; Opacity = n.Alpha; 
        Content = root; paper.Effect = new DropShadowEffect { BlurRadius = 15, ShadowDepth = 3.5, Direction = 270, Opacity = .3, RenderingBias = RenderingBias.Performance };
        box.CornerRadius = new CornerRadius(Shape.Round - Shape.Edge); box.Background = Brushes.White; box.BorderBrush = Shape.Grey(0, .09); box.BorderThickness = new Thickness(.6); hold.Child = Page; label.FontSize = 11; label.TextAlignment = TextAlignment.Right; label.IsHitTestVisible = false; grip.StrokeThickness = 1.3; grip.StrokeStartLineCap = grip.StrokeEndLineCap = PenLineCap.Round; grip.Opacity = 0; grip.IsHitTestVisible = false;
        tools.Add(new Tool("trash", "", Discard)); tools.Add(new Tool("more", "", Options_)); tools.Add(new Tool("cat", "", () => Fresh(this))); tools.Add(new Tool("copy", "", CopyAll)); tools.Add(new Tool("list", "", () => { Write(); Page.ToggleList(); }));
        foreach (var e in new UIElement[] { paper, box, Page.Under, hold, Page.Over, label }.Concat(tools).Concat(new UIElement[] { face, grip })) root.Children.Add(e);
        Page.Changed = () => { Note.Text = Page.Text; Note.Styles = Rules.Runs(Page.Looks); Note.Pictures = Page.Pics; Note.Changed = DateTime.UtcNow; Store.Later(Note); Count(); }; Page.Ticked = b => { if (b) Hello(0, 600); }; Page.Leave = Leave; Page.Grow = Grow; Page.Grew = Rise; Deactivated += delegate { Pens.Hide(); };
        MouseEnter += delegate { Hover(true); }; MouseLeave += delegate { Hover(false); }; MouseMove += (s, e) => { if (e.LeftButton != MouseButtonState.Released) return; if (!over && !Note.Folded) Hover(true); Cursor = CursorAt(Spot(e)); }; PreviewMouseLeftButtonDown += Down; MouseRightButtonUp += (s, e) => { e.Handled = true; Options_(); }; PreviewKeyDown += (s, e) => { if (Keyboard.Modifiers == ModifierKeys.Control) { if (e.Key == Key.W) { e.Handled = true; Fold(); } else if (e.Key == Key.N) { e.Handled = true; Fresh(); } } };
        SourceInitialized += delegate { Native.Tool(this); }; SizeChanged += delegate { Arrange_(); }; Closing += (s, e) => { if (All.Contains(this) && !App.Leaving) { e.Cancel = true; Fold(); } }; Size_(n.X, n.Y); Inside(); Dress(); Speak();
    }
    double W_ { get { return Note.Folded ? Shape.HeadW : Note.W; } } double H_ { get { return Note.Folded ? Shape.HeadH : Note.H; } }
    void Size_(double x, double y) { Left = x - Pad; Top = y - Pad; Width = W_ + Pad * 2; Height = H_ + Pad * 2; }
    void Inside() { double x = Left + Pad, y = Top + Pad; if (Native.OnScreen(new Rect(x, y, 56, 34))) return; var v = Native.Area(new Point(x, y)); Left = Math.Min(Math.Max(x, v.Left + 12), Math.Max(v.Left + 12, v.Right - W_ - 12)) - Pad; Top = Math.Min(Math.Max(y, v.Top + 12), Math.Max(v.Top + 12, v.Bottom - H_ - 12)) - Pad; }
    /// 左上角在哪（不算影子）
    public Point Where { get { return new Point(Left + Pad, Top + Pad); } }
    public void Put(Point p) { Left = p.X - Pad; Top = p.Y - Pad; }
    public void Keep() { var p = Note.Folded && Team != null ? Team.At(this) : Where; Note.X = p.X; Note.Y = p.Y; if (!Note.Folded) { Note.W = Width - Pad * 2; Note.H = Height - Pad * 2; } Store.Save(Note); }
    void Raise() { if (Topmost) { Topmost = false; Topmost = true; } else { Topmost = true; Topmost = false; } }
    /// 開始打字；寫完按 Esc 還給原本在用的程式
    public void Write() { if (Note.Folded || Hidden_) return; Activate(); Page.Focus(); Keyboard.Focus(Page); }
    void Leave() { Keyboard.ClearFocus(); if (Native.Usable(Before)) Native.SetForegroundWindow(Before); }

    // ── 樣子 ──

    void Dress() {
        var c = Note.Cat; bool dark = Note.Fur && c.Black; paper.Fill = c.Paper; grip.Stroke = dark ? Shape.Grey(1, .5) : Shape.Grey(0, .28); label.Foreground = c.Words; foreach (var t in tools) t.Tint(c.Words); Page.Cat = c; Page.Fur = Note.Fur; Page.Ruled = Note.Lines; Page.Face = Faces.Known(Note.Font); Page.Big = Note.Size; Page.Dress(); face.InvalidateVisual(); Arrange_();
        var v = Note.Folded ? Visibility.Collapsed : Visibility.Visible; foreach (var e in new UIElement[] { Page.Under, hold, Page.Over, label, grip }.Concat(tools)) e.Visibility = v; if (Note.Folded) foreach (var p in Page.Photos) p.Sleep(); box.Visibility = Note.Folded || Note.Fur ? Visibility.Collapsed : Visibility.Visible;
    }
    static void At_(FrameworkElement e, double x, double y, double w = double.NaN, double h = double.NaN) { Canvas.SetLeft(e, x); Canvas.SetTop(e, y); if (!double.IsNaN(w)) { e.Width = w; e.Height = h; } }
    void Arrange_() {
        double w = Width - Pad * 2, h = Height - Pad * 2; At_(paper, Pad, Pad); At_(face, Pad, Pad, Shape.HeadW, Shape.HeadH + 2); if (Note.Folded) { paper.Data = Shape.HeadOutline(); return; } if (w < 60 || h < 60) return;
        paper.Data = Shape.Outline(w, h); double x = Pad + Shape.Edge, y = Pad + Shape.Ear + Shape.Strip, iw = w - Shape.Edge * 2, ih = h - Shape.Ear - Shape.Strip - Shape.Edge; foreach (var e in new FrameworkElement[] { box, hold, Page.Under, Page.Over }) At_(e, x, y, iw, ih); hold.Clip = new RectangleGeometry(new Rect(0, 0, iw, ih), 11, 11);
        for (int i = 0; i < tools.Count; i++) At_(tools[i], Pad + w - 30 - i * 23, Pad + Shape.Ear, 22, 18); label.Measure(new Size(200, 40)); At_(label, Pad + 60, Pad + Shape.Ear + (Shape.Strip - label.DesiredSize.Height) / 2, w - 73, label.DesiredSize.Height);
        var g = new GeometryGroup(); foreach (double d in new[] { 4.0, 8 }) g.Children.Add(new LineGeometry(new Point(w - 8 - d, h - 8), new Point(w - 8, h - 8 - d))); grip.Data = g; At_(grip, Pad, Pad);
    }
    void Count() { string t; int a, b; Rules.Sum(Note.Text, out t, out a, out b); label.Text = Words.Left(a, b); Title = Note.Empty ? T("note") : Note.Name; System.Windows.Automation.AutomationProperties.SetName(this, T("noteNamed", Title)); }
    /// 換成現在的語言
    public void Speak() { FontFamily = Words.Font; var w = new[] { T("delete"), T("tip.more"), T("another"), T("copyAll.win"), T("tip.todo", "Ctrl+Shift+L") }; for (int i = 0; i < w.Length; i++) tools[i].Say(w[i]); Page.Speak(); Count(); Arrange_(); }
    public Mood Mood { get { return face.Mood; } }
    public void Hello(int after = 350, int last = 280) { After(after, () => { face.Wear(Note.Cat.Mood == Mood.Wink ? Mood.Glad : Mood.Wink); After(last, () => face.Wear(over ? Note.Cat.Mood : Mood.Plain)); }); }
    static void After(int ms, Action f) { if (ms == 0) { f(); return; } var t = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(ms) }; t.Tick += delegate { t.Stop(); f(); }; t.Start(); }

    // ── 選單裡的動作 ──

    public void Fold() {
        Glide.Stop(this); double x = Left + Pad, y = Top + Pad; bool folding = !Note.Folded; if (folding && IsActive) Leave();
        if (Team != null) { if (folding) { Turn(true, Where); Glide.To(this, Team.At(this)); } else Turn(false, Team.Beside(this)); return; }   // 在隊伍裡：打開放在隊伍旁邊，收起來回自己的位子
        Point now = new Point(x, y), to = now; Func<Point?, bool> still = p => p != null && Math.Abs(p.Value.X - x) < 1 && Math.Abs(p.Value.Y - y) < 1;
        if (folding) { if (still(opened)) to = perch.Value; perch = to; opened = now; }   // 沒搬動的話，收起、打開都回原位
        else { if (still(perch)) to = opened.Value; else { var v = Native.Area(now); to = new Point(Math.Max(v.Left, Math.Min(x, v.Right - Note.W - 8)), Math.Max(v.Top, Math.Min(y, v.Bottom - Note.H - 8))); } perch = now; opened = to; }   // 從角落打開不跑出螢幕
        Turn(folding, to);
    }
    /// 換成貓頭或打開，左上角放在 p
    public void Turn(bool folding, Point p) {
        Note.Folded = folding; Bubble.Hide_(); Pens.Hide(); over = false; foreach (var t in tools) t.Fade(0, true); label.Opacity = 1; grip.Opacity = 0; Size_(p.X, p.Y); Dress(); Keep(); Hello();
        Dispatcher.BeginInvoke(DispatcherPriority.Background, new Action(() => { if (!Note.Folded && !over && IsMouseOver) Hover(true); }));   // 滑鼠一直沒離開的話，系統不會再報一次「進來了」
    }
    public void Wear(Cat c) { Note.CatId = c.Id; Store.Save(Note); Dress(); Hello(); }
    public void Paper(string look, bool lines) { if (Note.Look != look) Prefs.Set("look", look); if (Note.Lines != lines) Prefs.Set("lines", lines ? "1" : ""); Note.Look = look; Note.Lines = lines; Store.Save(Note); Dress(); }
    public void Type_(string font) { Note.Font = font; Store.Later(Note); Dress(); }
    public void Type_(double size) { Note.Size = size; Store.Later(Note); Dress(); }
    /// 1 放大一級、-1 縮小一級、0 回到設定裡的大小
    public void Grow(int n) { Type_(n == 0 ? Prefs.Size : Rules.Size(Note.Size, n)); }
    public void CopyAll() { if (Note.Empty) return; if (!Page.CopyAll()) return; tools[3].Flash("check"); Hello(0, 600); }
    /// 放了圖之後便簽太矮：往下長到看得到，下面沒位子就往上挪，最多 560
    void Rise() { Page.UpdateLayout(); double need = Page.ExtentHeight - Page.ViewportHeight; if (need < 1) return; var p = Where; var v = Native.Area(p); double h = Math.Min(Math.Max(Note.H, Math.Min(560, v.Height - 8)), Note.H + need); Top = Math.Min(p.Y, Math.Max(v.Bottom - 4, p.Y + Note.H) - h) - Pad; Height = h + Pad * 2; Keep(); UpdateLayout(); }
    public void LeaveLine() { if (Team != null) Team.Drop(this); Keep(); }
    public void Fade(double a) { Note.Alpha = Math.Min(1, Math.Max(LongCat.Least, a)); Opacity = Note.Alpha; Store.Later(Note); }
    public void ToggleTop() { Note.Top = !Note.Top; Topmost = Note.Top; Store.Save(Note); }
    /// 丟掉；有內容的先放進「最近刪除的」
    public void Discard() { var r = new Rect(Left + Pad, Top + Pad, W_, H_); Bubble.Hide_(); Pens.Hide(); Glide.Stop(this); if (Team != null) Team.Drop(this); All.Remove(this); Close(); if (Note.Empty) Store.Erase(Note); else { Note.Gone = DateTime.UtcNow; Store.Save(Note); Toast.Show_(Note, r); } }
    void Options_() { Bubble.Hide_(); menu = true; var f = Options.Menu(this); f.Closed += delegate { menu = false; if (!IsMouseOver) Hover(false); }; f.Open(Note.Folded ? new Point(Left + Pad + Shape.HeadW + 6, Top + Pad) : new Point(Left + Width - Pad - 60, Top + Pad + Shape.Ear + Shape.Strip + 4)); }

    // ── 滑鼠 ──

    public void Hover(bool on) {
        if (!on && menu) return; if (over != on) face.Wear(on ? Note.Cat.Mood : Mood.Plain); over = on;
        if (Note.Folded) { if (on) { string t; int a, b; Rules.Sum(Note.Text, out t, out a, out b); string w = Words.Left(a, b); Bubble.Show_(Note.Name + (w == "" ? "" : "・" + w), this); } else Bubble.Hide_(); return; }
        foreach (var t in tools) t.Fade(on ? 1 : 0); label.BeginAnimation(OpacityProperty, null); label.Opacity = on ? 0 : 1; grip.Opacity = on ? 1 : 0; Page.Under.Bar = on; Page.Under.Later();
    }
    Point Spot(MouseEventArgs e) { var p = e.GetPosition(root); return new Point(p.X - Pad, p.Y - Pad); }
    [Flags] enum Sides { None = 0, Left = 1, Right = 2, Low = 4 }
    /// 拉大小的地方：左右和下面的邊、下面兩個角
    Sides SidesAt(Point p) {
        double w = Width - Pad * 2, h = Height - Pad * 2, c = 15; if (Note.Folded || p.X < 0 || p.X > w || p.Y > h || p.Y < Shape.Ear + Shape.Strip) return Sides.None;
        if (p.Y > h - c) { if (p.X < c) return Sides.Left | Sides.Low; if (p.X > w - c) return Sides.Right | Sides.Low; } return p.Y > h - 6 ? Sides.Low : p.X < 6 ? Sides.Left : p.X > w - 6 ? Sides.Right : Sides.None;
    }
    bool OnHead(Point p) { return Note.Folded || p.X < 90 * Shape.K && p.Y < Shape.Ear + Shape.Strip; }
    Cursor CursorAt(Point p) { var s = SidesAt(p); return s == Sides.None ? (OnHead(p) ? Cursors.Hand : Cursors.Arrow) : s == Sides.Low ? Cursors.SizeNS : s == Sides.Left || s == Sides.Right ? Cursors.SizeWE : (s & Sides.Left) != 0 ? Cursors.SizeNESW : Cursors.SizeNWSE; }
    void Down(object o, MouseButtonEventArgs e) {
        var p = Spot(e); var s = SidesAt(p); if (s != Sides.None) { e.Handled = true; Stretch(s); return; }
        for (var d = e.OriginalSource as DependencyObject; d != null && d != root; d = d is Visual ? VisualTreeHelper.GetParent(d) : LogicalTreeHelper.GetParent(d)) if (d == Page || d is Tool || d is Photo) return;
        e.Handled = true; Bubble.Hide_(); Pens.Hide(); if (Note.Folded) { Lift(e.ClickCount); return; } Raise(); double x = Left, y = Top; try { DragMove(); } catch (InvalidOperationException) { }
        if (Math.Abs(Left - x) + Math.Abs(Top - y) > 2) Keep(); else if (OnHead(p) && e.ClickCount == 1) Fold();
    }
    void Stretch(Sides s) {
        var a = Native.Cursor(); var r = Native.Box(this); double k = r.Width / Width, lw = (LeastW + Pad * 2) * k, lh = (LeastH + Pad * 2) * k;
        Drag(() => {
            var m = Native.Cursor(); var n = r; if ((s & Sides.Right) != 0) n.Width = Math.Max(lw, r.Width + m.X - a.X); if ((s & Sides.Left) != 0) { n.Width = Math.Max(lw, r.Width - m.X + a.X); n.X = r.Right - n.Width; } if ((s & Sides.Low) != 0) n.Height = Math.Max(lh, r.Height + m.Y - a.Y); Native.Place(this, n);
        }, up => Keep());
    }
    /// 拖貓頭：整隊一起走，靠近別隻就吸過去；按住 Shift 只帶走這一隻。沒拖就是點一下，打開
    void Lift(int clicks) {
        var a = Native.Cursor(); Carry c = null; bool alone = Native.Shift; if (Team != null) Team.Raise(this);
        Drag(() => { var m = Native.Cursor(); double x = (m.X - a.X) / Native.Scale, y = (m.Y - a.Y) / Native.Scale; if (c == null) { if (Math.Abs(x) + Math.Abs(y) <= 3) return; c = new Carry(this, alone || Native.Shift); } c.To(x, y); }, up => { if (c != null) { if (c.Done()) Hover(false); else if (IsMouseOver) Hover(true); } else if (up && clicks == 1) Fold(); });
    }
    /// 按住拖的時候一直叫 move，放開（true）或被打斷時叫 end。放開時再 move 一次：最後一段路系統不一定會說
    void Drag(Action move, Action<bool> end) {
        bool up = false; MouseEventHandler m = delegate { move(); }, lost = null; MouseButtonEventHandler done = delegate { move(); up = true; ReleaseMouseCapture(); }; lost = delegate { MouseMove -= m; MouseLeftButtonUp -= done; LostMouseCapture -= lost; end(up); };
        if (!CaptureMouse()) return; MouseMove += m; MouseLeftButtonUp += done; LostMouseCapture += lost;
    }

    class Face : FrameworkElement {
        readonly Sheet s; public Mood Mood { get; private set; } public Face(Sheet x) { s = x; } public void Wear(Mood m) { if (Mood != m) { Mood = m; InvalidateVisual(); } }
        protected override HitTestResult HitTestCore(PointHitTestParameters p) { return p.HitPoint.Y < Shape.Ear + Shape.Strip || s.Note.Folded ? base.HitTestCore(p) : null; }
        protected override void OnRender(DrawingContext dc) { s.Note.Cat.Draw(dc, new Point(0, Shape.Ear), Shape.K, s.Note.Folded, Mood); }
    }
}

/// 便簽上緣的小按鈕
class Tool : Border {
    Brush ink; readonly Glyph g; readonly Action act; readonly string name;
    public Tool(string icon, string tip, Action a) {
        act = a; name = icon; g = new Glyph(icon, 16, Brushes.Black, 2) { HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center }; Child = g; CornerRadius = new CornerRadius(6); Background = Brushes.Transparent; Opacity = 0; ToolTip = tip; Cursor = Cursors.Hand; System.Windows.Automation.AutomationProperties.SetName(this, tip);
        MouseEnter += delegate { var c = ((SolidColorBrush)ink).Color; c.A = (byte)(c.A * .18); Background = new SolidColorBrush(c); }; MouseLeave += delegate { Background = Brushes.Transparent; }; MouseLeftButtonDown += (s, e) => { e.Handled = true; }; MouseLeftButtonUp += (s, e) => { e.Handled = true; act(); };
    }
    public void Say(string s) { ToolTip = s; System.Windows.Automation.AutomationProperties.SetName(this, s); }
    /// 先換成別的圖示，一秒後換回來
    public void Flash(string icon) { g.Name_ = icon; g.InvalidateVisual(); var t = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) }; t.Tick += delegate { t.Stop(); g.Name_ = name; g.InvalidateVisual(); }; t.Start(); }
    public void Tint(Brush b) { ink = b; g.Ink = b; g.InvalidateVisual(); }
    public void Fade(double to, bool now = false) { if (now) { BeginAnimation(OpacityProperty, null); Opacity = to; } else BeginAnimation(OpacityProperty, new DoubleAnimation(to, TimeSpan.FromMilliseconds(120))); IsHitTestVisible = to > 0; }
}
