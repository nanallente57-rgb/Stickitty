using System;
using static Words;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Effects;
using System.Windows.Threading;

/// 跟著系統深淺色的幾個顏色
static class Look {
    public static bool Dark; public static Brush Back, Mist, Ink, Soft, Hot, Rule;
    public static void Refresh() { Dark = Native.DarkMode; Back = Shape.Fill(Dark ? "#FF2B2B2E" : "#FFFBFBFC"); Mist = Shape.Fill(Dark ? "#992B2B2E" : "#99FBFBFC"); Ink = Shape.Grey(Dark ? 1 : .11, Dark ? .93 : 1); Soft = Shape.Grey(Dark ? 1 : .1, .5); Hot = Shape.Grey(Dark ? 1 : 0, Dark ? .1 : .06); Rule = Shape.Grey(Dark ? 1 : 0, .11); }
}
/// 點外面就關掉的小視窗：選單、提示都用它。glass＝用 Windows 11 自己的毛玻璃、圓角和影子；舊一點的 Windows 沒有，就用實色
class Flyout : Window {
    readonly double pad; readonly bool glass; bool closing; protected StackPanel Rows = new StackPanel();
    public Flyout(double width = 250, double round = 10, bool glass = false) {
        this.glass = glass; pad = glass ? 0 : 14; Look.Refresh(); WindowStyle = WindowStyle.None; ShowInTaskbar = false; Topmost = true; ResizeMode = ResizeMode.NoResize; SizeToContent = SizeToContent.WidthAndHeight; UseLayoutRounding = true; FontFamily = Words.Font; FontSize = 13; Title = "Stickitty";
        var body = new Border { Padding = new Thickness(5), Child = Rows }; if (width > 0) body.Width = width;
        if (glass) { Background = Look.Back; body.BorderBrush = Look.Rule; body.BorderThickness = new Thickness(1); Content = body; SourceInitialized += delegate { if (Native.Glass(this, Look.Dark)) { Background = Look.Mist; body.BorderThickness = new Thickness(0); body.Padding = new Thickness(6); } }; }
        else { AllowsTransparency = true; Background = Brushes.Transparent; var g = new Grid { Margin = new Thickness(pad) }; g.Children.Add(new Border { Background = Look.Back, CornerRadius = new CornerRadius(round), BorderBrush = Look.Rule, BorderThickness = new Thickness(1), Effect = new DropShadowEffect { BlurRadius = 13, ShadowDepth = 3, Direction = 270, Opacity = .26 } }); g.Children.Add(body); Content = g; }
        SourceInitialized += delegate { Native.Tool(this); }; Closing += delegate { closing = true; }; PreviewKeyDown += (s, e) => { if (e.Key == Key.Escape) Away(); else if (e.Key == Key.Down || e.Key == Key.Up) { var o = Keyboard.FocusedElement as UIElement; if (o != null) o.MoveFocus(new TraversalRequest(e.Key == Key.Down ? FocusNavigationDirection.Next : FocusNavigationDirection.Previous)); e.Handled = true; } };
    }
    public UIElementCollection Kids { get { return Rows.Children; } }
    public Flyout Add(UIElement e) { Rows.Children.Add(e); return this; }
    public Flyout Line() { return Add(new Border { Height = 1, Background = Look.Rule, Margin = new Thickness(9, 4, 9, 4) }); }
    /// check：null＝這個選單沒有打勾的項目，不用留位置
    public Flyout Item(string s, string hint, Action a, bool on = true, bool? check = null) { return Add(new Row(s, hint, () => { Away(); a(); }, check) { IsEnabled = on }); }
    public void Away() { if (!closing) { closing = true; Close(); } }
    /// p 是內容的左上角；up＝往上長（從工作列打開時）
    public void Open(Point p, bool up = false) {
        ShowActivated = true; Left = p.X - pad; Top = p.Y - pad; Show(); UpdateLayout(); var v = Native.Area(p); double w = ActualWidth - pad * 2, h = ActualHeight - pad * 2, y = up ? p.Y - h : p.Y;
        Left = Math.Max(v.Left + 6, Math.Min(p.X, v.Right - w - 6)) - pad; Top = Math.Max(v.Top + 6, Math.Min(y, v.Bottom - h - 6)) - pad; Activate(); Deactivated += delegate { Dispatcher.BeginInvoke(new Action(Away)); };
    }
}
/// 選單的一列
class Row : ButtonBase {
    public Row(string s, string hint, Action a, bool? check = null, ImageSource pic = null, string icon = null, Brush tint = null) {
        var d = new DockPanel { LastChildFill = true, Margin = new Thickness(check == null ? 10 : 7, 0, 10, 0) };
        if (check != null) d.Children.Add(new Glyph(check.Value ? "check" : null, 15, Look.Ink, 2.4) { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 7, 0) }); if (icon != null) d.Children.Add(new Glyph(icon, 18, tint, 1.9) { Margin = new Thickness(0, 0, 10, 0), VerticalAlignment = VerticalAlignment.Center }); if (pic != null) d.Children.Add(new Image { Source = pic, Width = 20, Height = 20, Margin = new Thickness(0, 0, 9, 0), VerticalAlignment = VerticalAlignment.Center });
        if (!string.IsNullOrEmpty(hint)) { var h = new TextBlock { Text = hint, Foreground = Look.Soft, FontSize = 12, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(12, 0, 0, 0) }; DockPanel.SetDock(h, Dock.Right); d.Children.Add(h); }
        d.Children.Add(new TextBlock { Text = s, Foreground = Look.Ink, VerticalAlignment = VerticalAlignment.Center, TextTrimming = TextTrimming.CharacterEllipsis }); Plain(this, d, 30, 5); System.Windows.Automation.AutomationProperties.SetName(this, s); Click += delegate { a(); };
    }
    /// 把系統按鈕的外觀換成：平常透明、滑過去有底色
    public static void Plain(ButtonBase b, FrameworkElement content, double height, double round) {
        var t = new ControlTemplate(b.GetType()); var f = new FrameworkElementFactory(typeof(Border), "b"); f.SetValue(Border.CornerRadiusProperty, new CornerRadius(round)); f.SetValue(Border.BackgroundProperty, Brushes.Transparent); f.AppendChild(new FrameworkElementFactory(typeof(ContentPresenter))); t.VisualTree = f;
        foreach (var p in new[] { UIElement.IsMouseOverProperty, UIElement.IsKeyboardFocusedProperty }) { var g = new Trigger { Property = p, Value = true }; g.Setters.Add(new Setter(Border.BackgroundProperty, Look.Hot, "b")); t.Triggers.Add(g); } var off = new Trigger { Property = UIElement.IsEnabledProperty, Value = false }; off.Setters.Add(new Setter(UIElement.OpacityProperty, .4)); t.Triggers.Add(off);
        b.Template = t; b.Content = content; if (height > 0) b.Height = height; b.FocusVisualStyle = null; b.HorizontalContentAlignment = HorizontalAlignment.Stretch;
    }
}
class Pick : ButtonBase { public Pick(FrameworkElement c, string name, Action a) { Row.Plain(this, c, 0, 9); ToolTip = name; System.Windows.Automation.AutomationProperties.SetName(this, name); Click += delegate { a(); }; } }

/// 右鍵或「…」：換貓、換紙、透明度，再來才是一般的選單項目
static class Options {
    public static Flyout Menu(Sheet s) {
        var f = new Flyout(250, 10, true); var top = new StackPanel(); f.Add(top); Action fill = null;
        fill = () => { top.Children.Clear(); top.Children.Add(Cats(s.Note.CatId, c => { s.Wear(c); fill(); })); if (!s.Note.Folded) { top.Children.Add(Papers(s, fill)); if (Faces.Here.Count > 1) top.Children.Add(FaceRow(s.Note.Font, s.Note.Cat.Collar, x => { s.Type_(x); fill(); })); top.Children.Add(SizeRow(T("size"), s.Note.Size, s.Note.Cat, z => { s.Type_(z); fill(); })); } top.Children.Add(Fade(s)); }; fill(); f.Line();
        f.Item(T("onTop"), "", s.ToggleTop, true, s.Note.Top).Item(s.Note.Folded ? T("open") : T("fold"), "Ctrl+W", s.Fold, true, false);
        if (s.Team != null) { f.Line(); if (s.Note.Folded) foreach (string w in new[] { "row", "column" }) if (!s.Team.Straight(w)) { string k = w; f.Item(w == "row" ? T("toRow") : T("toColumn"), "", () => { if (s.Team != null) s.Team.Lay(k); }, true, false); } f.Item(T("leaveLine"), "", s.LeaveLine, true, false); }
        return f.Line().Item(T("another"), "Ctrl+N", () => Sheet.Fresh(), true, false).Item(T("delete"), "", s.Discard, true, false);
    }
    public static UIElement Cats(string on, Action<Cat> pick) {
        var g = new UniformGrid { Rows = 1, Margin = new Thickness(2, 3, 2, 3) };
        foreach (var c in Cat.All) { var k = c; g.Children.Add(new Pick(new Border { CornerRadius = new CornerRadius(9), Background = c.Id == on ? Shape.Grey(Look.Dark ? 1 : 0, .12) : Brushes.Transparent, Child = new Image { Source = c.Icon(29), Width = 29, Height = 29, Margin = new Thickness(2, 3, 2, 3) } }, c.Name, () => pick(k))); } return g;
    }
    static UIElement Papers(Sheet s, Action again) {
        var g = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 3, 0, 4) }; var n = s.Note;
        Action<string, string, bool, bool, Action> add = (t, look, lines, on, a) => {
            var v = new StackPanel { Margin = new Thickness(3) }; v.Children.Add(new Border { CornerRadius = new CornerRadius(8.5), BorderThickness = new Thickness(2), BorderBrush = on ? n.Cat.Collar : Brushes.Transparent, Padding = new Thickness(2), Child = new Thumb(n.Cat, look == "fur", lines) });
            v.Children.Add(new TextBlock { Text = t, FontSize = 11.5, Foreground = on ? Look.Ink : Look.Soft, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 2, 0, 0) }); g.Children.Add(new Pick(v, t, () => { a(); again(); }));
        };
        add(T("card"), "card", false, !n.Fur, () => s.Paper("card", n.Lines)); add(T("fur"), "fur", false, n.Fur, () => s.Paper("fur", n.Lines)); g.Children.Add(new Border { Width = 1, Background = Look.Rule, Margin = new Thickness(6, 8, 6, 24) });
        add(T("plain"), n.Look, false, !n.Lines, () => s.Paper(n.Look, false)); add(T("lined"), n.Look, true, n.Lines, () => s.Paper(n.Look, true)); return g;
    }
    /// 選字體：每一格就用那種字體寫。名字只給滑鼠停著的時候和讀螢幕的軟體
    public static UIElement FaceRow(string on, Brush tint, Action<string> pick, bool left = false) {
        var g = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = left ? HorizontalAlignment.Left : HorizontalAlignment.Center, Margin = new Thickness(0, 1, 0, 4) }; var l = Faces.Here; if (!l.Contains(on)) on = "";
        foreach (string x in l) { string id = x; g.Children.Add(new Pick(new Border { Margin = new Thickness(1, 2, 1, 2), CornerRadius = new CornerRadius(8.5), BorderThickness = new Thickness(2), BorderBrush = id == on ? tint : Brushes.Transparent, Padding = new Thickness(1.5), Child = new Border { Width = 38, Height = 27, CornerRadius = new CornerRadius(6), Background = Brushes.White, BorderBrush = Shape.Grey(0, .14), BorderThickness = new Thickness(1), Child = new TextBlock { Text = T("font.sample"), FontFamily = Faces.Of(id), FontSize = 16, Foreground = Shape.Grey(.16, 1), HorizontalAlignment = HorizontalAlignment.Center, VerticalAlignment = VerticalAlignment.Center } } }, Faces.Name(id), () => pick(id))); } return g;
    }
    /// 選字的大小：腳印就是貓寫的字，由小到大七個
    public static UIElement SizeRow(string label, double on, Cat cat, Action<double> pick) {
        var d = new DockPanel { Margin = new Thickness(label == "" ? 4 : 10, 1, 6, 1), LastChildFill = false, Height = 30 }; if (label != "") d.Children.Add(new TextBlock { Text = label, Foreground = Look.Ink, VerticalAlignment = VerticalAlignment.Center }); var g = new StackPanel { Orientation = Orientation.Horizontal }; DockPanel.SetDock(g, label != "" ? Dock.Right : Dock.Left); d.Children.Add(g); on = Rules.Size(on, 0); var wide = new[] { 8.5, 10.5, 12.5, 14.5, 17, 19.5, 22.5 };
        for (int i = 0; i < Rules.Sizes.Length; i++) { double z = Rules.Sizes[i]; g.Children.Add(new Pick(new Border { Width = wide[i] + 6, Height = 30, Background = Brushes.Transparent, Child = new Print(wide[i], z == on ? cat.Collar : Shape.Grey(Look.Dark ? 1 : 0, .2), i % 2 == 0 ? 6 : -6) }, z + "", () => pick(z))); }
        return d;
    }
    /// 一個腳印，w 是寬
    class Print : FrameworkElement {
        readonly Brush ink; readonly double turn; public Print(double w, Brush b, double a) { ink = b; turn = a; Width = w; Height = w * .8; HorizontalAlignment = HorizontalAlignment.Center; VerticalAlignment = VerticalAlignment.Bottom; Margin = new Thickness(0, 0, 0, 5); }
        protected override void OnRender(DrawingContext dc) { var b = Cat.Paw.Bounds; double k = Width / b.Width; dc.PushTransform(new RotateTransform(turn, Width / 2, Height / 2)); dc.PushTransform(new MatrixTransform(k, 0, 0, -k, Width / 2 - (b.X + b.Width / 2) * k, Height / 2 + (b.Y + b.Height / 2) * k)); dc.DrawGeometry(ink, null, Cat.Paw); dc.Pop(); dc.Pop(); }
    }
    /// 一鍵排隊排成什麼樣子：一排、一列、照上次
    public static UIElement Ways(Cat cat, Action again) {
        var g = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(4, 1, 0, 2) }; string on = Prefs.Get("lineAs", ""); var three = new[] { "white", "orange", "grey" };
        foreach (var x in new[] { new { K = "", S = T("asLast"), P = new[] { -.5, -.5, .5, -.5, .5, .5 } }, new { K = "row", S = T("asRow"), P = new[] { -1.0, 0, 0, 0, 1, 0 } }, new { K = "column", S = T("asColumn"), P = new[] { 0, -1.0, 0, 0, 0, 1 } } }) {
            var c = new Canvas { Width = 58, Height = 44 }; for (int i = 0; i < 3; i++) { var p = new Image { Source = Cat.Of(three[i]).Icon(14), Width = 14, Height = 14 }; Canvas.SetLeft(p, 22 + x.P[i * 2] * 15.5); Canvas.SetTop(p, 15 + x.P[i * 2 + 1] * 12.5); c.Children.Add(p); }
            var k = x; bool me = on == x.K; var v = new StackPanel { Margin = new Thickness(2) }; v.Children.Add(new Border { CornerRadius = new CornerRadius(9.5), BorderThickness = new Thickness(2), BorderBrush = me ? cat.Collar : Brushes.Transparent, Padding = new Thickness(2), HorizontalAlignment = HorizontalAlignment.Center, Child = new Border { CornerRadius = new CornerRadius(7), Background = Look.Hot, BorderBrush = Look.Rule, BorderThickness = new Thickness(1), Child = c } });
            v.Children.Add(new TextBlock { Text = x.S, FontSize = 11.5, Foreground = me ? Look.Ink : Look.Soft, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 2, 0, 0) }); g.Children.Add(new Pick(v, x.S, () => { Prefs.Set("lineAs", k.K); again(); }) { ToolTip = null });
        }
        return g;
    }
    class Thumb : FrameworkElement {
        readonly Cat c; readonly bool fur, lines; public Thumb(Cat x, bool f, bool l) { c = x; fur = f; lines = l; Width = 42; Height = 31; }
        protected override void OnRender(DrawingContext dc) {
            dc.DrawRoundedRectangle(c.Paper, new Pen(Shape.Grey(0, .16), .6), new Rect(0, 0, 42, 31), 6, 6); if (!fur) dc.DrawRoundedRectangle(Brushes.White, null, new Rect(2, 6, 38, 23), 4, 4);
            if (lines) { var p = new Pen(fur && c.Black ? Shape.Grey(1, .5) : Shape.Grey(0, .34), 1) { DashStyle = new DashStyle(new[] { 2.5, 2.5 }, 0), DashCap = PenLineCap.Flat }; for (int i = 0; i < 3; i++) dc.DrawLine(p, new Point(7, 12 + i * 6), new Point(35, 12 + i * 6)); }
        }
    }
    static UIElement Fade(Sheet s) {
        var d = new DockPanel { Margin = new Thickness(10, 1, 8, 1) }; d.Children.Add(new TextBlock { Text = T("opacity"), Foreground = Look.Ink, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 8, 0) }); d.Children.Add(new LongCat(s.Note.Alpha, s.Note.Cat, s.Fade)); return d;
    }
}
/// 調透明度：抓著尾巴往右拉，貓就變長，頭留在左邊。貓越長，便簽越清楚；普通長度的貓是 20％，整條拉滿是 100％。方向鍵也能調
class LongCat : FrameworkElement {
    public const double Least = .2, Short = 62; public double Value { get; private set; } readonly Cat cat; readonly Action<double> change; double hold; public Mood Mood { get; private set; }
    static readonly DependencyProperty ShownProperty = DependencyProperty.Register("Shown", typeof(double), typeof(LongCat), new FrameworkPropertyMetadata(1.0, FrameworkPropertyMetadataOptions.AffectsRender));
    public LongCat(double v, Cat c, Action<double> f) { Value = v; cat = c; change = f; Mood = Moods.Roll(Moods.All); SetValue(ShownProperty, v); Height = 31; Focusable = true; FocusVisualStyle = null; Cursor = Cursors.Hand; System.Windows.Automation.AutomationProperties.SetName(this, T("opacity")); }
    /// glide：點在遠處時慢慢長過去
    public void Set(double v, bool glide = false) {
        v = Math.Round(Math.Min(1, Math.Max(Least, v > .975 ? 1 : v)), 2); if (v != Value) { Value = v; change(v); } double from = (double)GetValue(ShownProperty); BeginAnimation(ShownProperty, null); SetValue(ShownProperty, v);
        if (glide && !global::Glide.Still) BeginAnimation(ShownProperty, new System.Windows.Media.Animation.DoubleAnimation(from, v, TimeSpan.FromSeconds(.22)) { EasingFunction = new System.Windows.Media.Animation.CubicEase(), FillBehavior = System.Windows.Media.Animation.FillBehavior.Stop });
    }
    /// 抓住尾巴就跟著手走；點別的地方，尾巴會過去
    public void Grab(double x) { double l = Long(Value); bool tail = x >= l - 22 && x <= l + 6; hold = tail ? l - x : 9; Mood = Moods.Other(Mood); InvalidateVisual(); if (!tail) Set(Clear(x + hold), true); }
    public void Pull(double x) { Set(Clear(x + hold)); }
    /// 透明度和貓的長度互換
    double Long(double v) { return Short + (ActualWidth - Short) * (v - Least) / (1 - Least); } double Clear(double l) { return Least + (1 - Least) * (l - Short) / Math.Max(1, ActualWidth - Short); }
    protected override void OnMouseLeftButtonDown(MouseButtonEventArgs e) { Focus(); CaptureMouse(); Grab(at = e.GetPosition(this).X); e.Handled = true; } double at;
    protected override void OnMouseMove(MouseEventArgs e) { double x = e.GetPosition(this).X; if (IsMouseCaptured && x != at) { at = x; Pull(x); } }
    protected override void OnMouseLeftButtonUp(MouseButtonEventArgs e) { ReleaseMouseCapture(); }
    protected override void OnKeyDown(KeyEventArgs e) { if (e.Key == Key.Left || e.Key == Key.Right) { Set(Value + (e.Key == Key.Left ? -.05 : .05)); e.Handled = true; } }
    protected override void OnRender(DrawingContext dc) { dc.DrawRectangle(Brushes.Transparent, null, new Rect(0, 0, ActualWidth, ActualHeight)); double h = -Cat.LongLow * Cat.LongK; dc.DrawRoundedRectangle(Shape.Grey(Look.Dark ? 1 : 0, .08), null, new Rect(1, 30 - h, Math.Max(0, ActualWidth - 2), h), h / 2, h / 2); cat.Long(dc, new Point(1, 30), Math.Max(Short, Long((double)GetValue(ShownProperty))) - 2, Mood); }
}

/// 收起來的貓頭旁邊的小字：這是哪一張
static class Bubble {
    static Flyout w;
    public static void Show_(string s, Sheet p) {
        Hide_(); w = new Flyout(0, 9) { ShowActivated = false, IsHitTestVisible = false, Focusable = false }; w.Add(new TextBlock { Text = s, FontSize = 12, Foreground = Look.Ink, Margin = new Thickness(6, 1, 6, 2) }); w.Left = -9000; w.Show(); w.UpdateLayout();
        // 放在旁邊沒有貓的那一邊；都有貓或超出螢幕，就換下一邊
        var o = new Point(p.Left + Sheet.Pad, p.Top + Sheet.Pad); var v = Native.Area(o); double wide = w.ActualWidth - 28, high = w.ActualHeight - 28, mid = o.X + (Shape.HeadW - wide) / 2; Rect at = Rect.Empty, spare = Rect.Empty;
        foreach (var x in new[] { new { C = 1, R = 0, X = o.X + Shape.HeadW + 6, Y = o.Y + 5 }, new { C = 0, R = 1, X = mid, Y = o.Y + Shape.HeadH + 5 }, new { C = 0, R = -1, X = mid, Y = o.Y - 3 - high }, new { C = -1, R = 0, X = o.X - 6 - wide, Y = o.Y + 5 } }) {
            var r = new Rect(x.X, x.Y, wide, high); bool fits = x.C > 0 ? r.Right < v.Right : x.C < 0 ? r.X > v.Left : x.R > 0 ? r.Bottom < v.Bottom : r.Y > v.Top, free = p.Team != null ? p.Team.Free(p, x.C, x.R) : x.R == 0; if (fits && spare.IsEmpty) spare = r; if (fits && free && at.IsEmpty) at = r;
        }
        if (at.IsEmpty) at = spare.IsEmpty ? new Rect(o.X + Shape.HeadW + 6, o.Y + 5, wide, high) : spare; w.Left = Math.Min(Math.Max(at.X, v.Left + 4), v.Right - wide - 4) - 14; w.Top = at.Y - 14;
    }
    public static void Hide_() { if (w != null) { w.Away(); w = null; } }
}
/// 剛刪掉的那一張：留幾秒讓人反悔
static class Toast {
    public static Flyout Now { get; private set; }
    public static void Show_(Note n, Rect r) {
        Hide_(); var f = Now = new Flyout(0, 19) { ShowActivated = false }; var d = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(7, 0, 3, 0), Height = 28 }; d.Children.Add(new Image { Source = n.Cat.Icon(24), Width = 24, Height = 24, Margin = new Thickness(0, 0, 8, 0) }); d.Children.Add(new TextBlock { Text = T("gone"), Foreground = Look.Ink, VerticalAlignment = VerticalAlignment.Center });
        d.Children.Add(new Pick(new TextBlock { Text = T("rescue"), Foreground = n.Cat.Tint, FontWeight = FontWeights.SemiBold, Margin = new Thickness(9, 5, 9, 5) }, T("rescue"), () => { Hide_(); Sheet.Rescue(n); }) { VerticalAlignment = VerticalAlignment.Center, ToolTip = null }); f.Add(d);
        var v = Native.Area(new Point(r.X, r.Y)); f.Left = Math.Min(Math.Max(r.X, v.Left + 12), v.Right - 190) - 14; f.Top = Math.Min(Math.Max(r.Y + 10, v.Top + 12), v.Bottom - 60) - 14; f.Show(); var t = new DispatcherTimer { Interval = TimeSpan.FromSeconds(6) }; t.Tick += delegate { t.Stop(); f.Away(); if (Now == f) Now = null; }; t.Start();
    }
    public static void Hide_() { if (Now != null) { Now.Away(); Now = null; } }
}
