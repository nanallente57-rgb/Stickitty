using System;
using static Words;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using System.Windows.Media.Effects;

/// 用滑鼠選好字，旁邊跳出來的一排筆：粗、斜、刪除線、四種螢光筆、四種底線
static class Pens {
    /// 順序和 Rules.Marks、Rules.Unders 一樣
    public static readonly Color[] Marks = { Color.FromRgb(0xFF, 0xE0, 0x4A), Color.FromRgb(0xFF, 0xAF, 0xCB), Color.FromRgb(0xA9, 0xE5, 0x8F), Color.FromRgb(0x9B, 0xD9, 0xFF) }, Unders = { Color.FromRgb(0xF2, 0x60, 0x4C), Color.FromRgb(0xF7, 0xA3, 0x25), Color.FromRgb(0x4D, 0xB5, 0x6A), Color.FromRgb(0x4A, 0x90, 0xE2) };
    public static Popup Now { get; private set; } static Page page; public static List<Nib> Nibs = new List<Nib>();

    public static void Show(Page p) {
        Hide(); var box = p.Boxes(p.At, p.Length_); if (box.Count == 0) return; page = p; Nibs = new List<Nib>(); var row = new StackPanel { Orientation = Orientation.Horizontal, Margin = new Thickness(5, 4, 5, 4) };
        Action<string, int, string> add = (w, n, tip) => { var b = new Nib(w, n, tip); b.Click += delegate { p.Wear(w, n); Refresh(); }; Nibs.Add(b); row.Children.Add(b); }; Action gap = () => row.Children.Add(new Border { Width = 1, Height = 15, Background = Shape.Grey(0, .12), Margin = new Thickness(4, 0, 4, 0) });
        add("bold", 0, T("bold", "Ctrl+B")); add("slant", 0, T("slant", "Ctrl+I")); add("strike", 0, T("strike", "Ctrl+Shift+X")); gap(); for (int i = 1; i <= 4; i++) add("mark", i, T("mark", "Ctrl+Shift+H")); gap(); for (int i = 1; i <= 4; i++) add("under", i, T("under", "Ctrl+U"));
        // Popup 不會搶走鍵盤；放在選到的字上面，太靠近螢幕上緣時系統會改放下面
        var g = new Grid { Margin = new Thickness(9) }; g.Children.Add(new Border { Background = Brushes.White, CornerRadius = new CornerRadius(10), BorderBrush = Shape.Grey(0, .1), BorderThickness = new Thickness(1), Effect = new DropShadowEffect { BlurRadius = 9, ShadowDepth = 2, Direction = 270, Opacity = .24 } }); g.Children.Add(row); g.Measure(new Size(double.PositiveInfinity, double.PositiveInfinity));
        double top = Math.Min(p.ActualHeight, Math.Max(0, box.Min(b => b.Top))), low = Math.Max(top, Math.Min(p.ActualHeight, box.Max(b => b.Bottom))), mid = (box.Min(b => b.Left) + box.Max(b => b.Right)) / 2;
        Now = new Popup { AllowsTransparency = true, StaysOpen = true, PlacementTarget = p, Placement = PlacementMode.Top, PlacementRectangle = new Rect(mid - g.DesiredSize.Width / 2, top - 1, g.DesiredSize.Width, low - top + 2), VerticalOffset = 5, Child = g }; Refresh(); Now.IsOpen = true;
    }
    public static void Hide() { if (Now != null) { Now.IsOpen = false; Now = null; page = null; } }
    /// 選到的字現在是什麼樣子，那枝筆就有底色
    public static void Refresh() { if (Now == null) return; int k = page.Worn; foreach (var b in Nibs) b.On = b.Pen_ == "bold" ? (k & Rules.Bold) != 0 : b.Pen_ == "slant" ? (k & Rules.Slant) != 0 : b.Pen_ == "strike" ? (k & Rules.Struck) != 0 : (b.Pen_ == "mark" ? Rules.MarkOf(k) : Rules.UnderOf(k)) == b.N; }
}
/// 一枝筆
class Nib : ButtonBase {
    public readonly string Pen_; public readonly int N; bool on; public bool On { get { return on; } set { if (on != value) { on = value; InvalidateVisual(); } } }
    public Nib(string w, int n, string tip) { Pen_ = w; N = n; Width = Height = 23; Focusable = false; ToolTip = tip; System.Windows.Automation.AutomationProperties.SetName(this, tip); MouseEnter += delegate { InvalidateVisual(); }; MouseLeave += delegate { InvalidateVisual(); }; }
    protected override void OnRender(DrawingContext dc) {
        dc.DrawRoundedRectangle(On ? Shape.Grey(0, .13) : IsMouseOver ? Shape.Grey(0, .06) : Brushes.Transparent, null, new Rect(.5, .5, 22, 22), 6, 6); double x = 11.5, y = 11.5, size = 13, dy = 0; string s = "A"; var w = FontWeights.SemiBold; var st = FontStyles.Normal;
        if (Pen_ == "bold") { s = "B"; w = FontWeights.Black; size = 14; } else if (Pen_ == "slant") { s = "I"; w = FontWeights.Normal; st = FontStyles.Italic; size = 14; } else if (Pen_ == "strike") { s = "S"; w = FontWeights.Normal; size = 14; }
        else if (Pen_ == "mark") { dc.DrawRoundedRectangle(new SolidColorBrush(Pens.Marks[N - 1]), null, new Rect(x - 7.5, y - 7.5, 15, 15), 4.5, 4.5); size = 11; } else { dc.DrawLine(Shape.Line(new SolidColorBrush(Pens.Unders[N - 1]), 2.4), new Point(x - 5, y + 7), new Point(x + 5, y + 7)); size = 12; dy = -2; }
        var t = new FormattedText(s, CultureInfo.InvariantCulture, FlowDirection.LeftToRight, new Typeface(new FontFamily("Segoe UI"), st, w, FontStretches.Normal), size, Shape.Grey(.18, 1), VisualTreeHelper.GetDpi(this).PixelsPerDip); dc.DrawText(t, new Point(x - t.Width / 2, y - t.Height / 2 + dy)); if (Pen_ == "strike") dc.DrawLine(Shape.Line(Shape.Grey(.18, 1), 1.3), new Point(x - 6, y + .5), new Point(x + 6, y + .5));
    }
}
