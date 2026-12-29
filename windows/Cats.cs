using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Media;

/// 六種貓。圖形和顏色來自 shared/cats.json（Mac 版匯出的），這裡只負責畫
class Cat {
    public string Id, Name; public Brush Paper, Words, Ink, Collar; public Piece[] Coat, Face;
    public struct Piece { public Geometry D; public Brush Fill; public Pen Line; public bool Eye; }
    public bool Black { get { return Id == "black"; } }
    public Color CollarColor { get { return ((SolidColorBrush)Collar).Color; } }

    /// 圖示、文字用的強調色：項圈色，淺色底深一點、深色底亮一點
    public Brush Tint { get { var c = CollarColor; double to = Look.Dark ? 255 : 0; Func<byte, byte> f = v => (byte)Math.Round(v + (to - v) * .18); var b = new SolidColorBrush(Color.FromRgb(f(c.R), f(c.G), f(c.B))); b.Freeze(); return b; } }
    public static readonly Cat[] All; static readonly Geometry Clip, Wink; public static readonly Geometry Head, Paw;
    public static Cat Of(string id) { return All.FirstOrDefault(c => c.Id == id) ?? All[0]; }
    static Cat() {
        string s; using (var r = new StreamReader(typeof(Cat).Assembly.GetManifestResourceStream("cats.json"))) s = r.ReadToEnd();
        var d = (Dictionary<string, object>)new JavaScriptSerializer().DeserializeObject(s); Clip = Shape.Parse((string)d["clip"]); var half = (Dictionary<string, object>)d["long"]; halves = new[] { "rear", "front" }.Select(n => ((string)half[n]).Split(' ').Select(Point.Parse).ToArray()).ToArray(); eyes = ((System.Collections.IEnumerable)half["eyes"]).Cast<System.Collections.IEnumerable>().Select(z => z.Cast<object>().Select(Convert.ToDouble).ToArray()).Select(z => new Rect(z[0], z[1], z[2], z[3])).ToArray(); Wink = Shape.Parse((string)d["wink"]); Head = Shape.Parse((string)d["head"]); Paw = Shape.Parse((string)d["paw"]); Pin.Read(d["pins"]);
        Func<object, Piece[]> pieces = l => ((IEnumerable)l).Cast<Dictionary<string, object>>().Select(p => new Piece { D = Shape.Parse((string)p["d"]), Eye = p.ContainsKey("eye"), Fill = p.ContainsKey("fill") ? Shape.Fill((string)p["fill"]) : null, Line = p.ContainsKey("line") ? Shape.Line(Shape.Fill((string)p["line"]), Convert.ToDouble(p["w"])) : null }).ToArray();
        All = ((IEnumerable)d["cats"]).Cast<Dictionary<string, object>>().Select(c => new Cat { Id = (string)c["id"], Name = (string)c["name"], Paper = Shape.Fill((string)c["paper"]), Words = Shape.Fill((string)c["words"]), Ink = Shape.Fill((string)c["ink"]), Collar = Shape.Fill((string)c["collar"]), Coat = pieces(c["coat"]), Face = pieces(c["face"]) }).ToArray();
    }
    /// 畫一張臉。原點在紙的上緣最左邊，往上是耳朵
    public void Draw(DrawingContext dc, Point at, double k, bool alone, bool wink) {
        dc.PushTransform(new MatrixTransform(k, 0, 0, -k, at.X, at.Y)); dc.PushClip(alone ? Head : Clip); foreach (var p in Coat) dc.DrawGeometry(p.Fill, p.Line, p.D); dc.Pop();
        foreach (var p in Face) if (p.Eye && wink) dc.DrawGeometry(null, Shape.Line(Ink, 1.8), Wink); else dc.DrawGeometry(p.Fill, p.Line, p.D);
        dc.Pop();
    }
    static Point[][] halves; static Rect[] eyes;
    /// 翹著尾巴的貓剪影，從 0 往右拉到 l，腳踩在 y＝foot：後半（屁股和尾巴）往右，前半（頭）不動。尺寸和 Mac 的 Shape.long 一樣
    public void Long(DrawingContext dc, double l, double foot) {
        const double k = .441; double more = Math.Max(0, l / k - 79.8); var g = new StreamGeometry { FillRule = FillRule.EvenOdd };
        using (var c = g.Open()) {
            var rear = halves[0].Select(v => new Point(v.X + more, v.Y)).ToArray(); c.BeginFigure(rear[0], true, true); c.PolyBezierTo(rear.Skip(1).ToArray(), true, true); c.LineTo(halves[1][0], true, true); c.PolyBezierTo(halves[1].Skip(1).ToArray(), true, true);
            foreach (var e in eyes) { double r = e.Width / 2; var a = new Size(r, r); c.BeginFigure(new Point(e.Left, e.Top + r), true, true); c.ArcTo(new Point(e.Right, e.Top + r), a, 0, false, SweepDirection.Clockwise, true, true); c.LineTo(new Point(e.Right, e.Bottom - r), true, true); c.ArcTo(new Point(e.Left, e.Bottom - r), a, 0, false, SweepDirection.Clockwise, true, true); }
        }
        g.Freeze(); dc.PushTransform(new MatrixTransform(k, 0, 0, -k, 0, foot)); dc.DrawGeometry(Collar, null, g); dc.Pop();
    }
    /// 選單裡的小貓頭
    public ImageSource Icon(double side) {
        var g = new DrawingGroup(); using (var dc = g.Open()) {
            double k = (side - 1) / 90; var o = new Point(.5, side / 2 - 8 * k); dc.DrawRectangle(Brushes.Transparent, null, new Rect(0, 0, side, side));
            dc.PushTransform(new MatrixTransform(k, 0, 0, -k, o.X, o.Y)); dc.DrawGeometry(Paper, null, Head); if (!Black) dc.DrawGeometry(Shape.Grey(0, .16), null, Head.GetWidenedPathGeometry(Shape.Line(Brushes.Black, .6 / k), .02, ToleranceType.Absolute).GetOutlinedPathGeometry()); dc.Pop(); Draw(dc, o, k, true, false);
        }
        g.Freeze(); return new DrawingImage(g);
    }
}

static class Shape {
    /// 尺寸和 mac/Sources/Cat.swift 的 Shape 一樣
    public const double K = .52, Ear = 15, Strip = 18, Edge = 5, Round = 16, HeadW = 47, HeadTop = 24, HeadH = Ear + HeadTop;
    public static Geometry Parse(string d) { var g = Geometry.Parse("F1 " + d); g.Freeze(); return g; }
    public static Brush Fill(string hex) { var b = new SolidColorBrush((Color)ColorConverter.ConvertFromString(hex)); b.Freeze(); return b; }
    public static Brush Grey(double v, double a) { byte g = (byte)Math.Round(v * 255); var b = new SolidColorBrush(Color.FromArgb((byte)Math.Round(a * 255), g, g, g)); b.Freeze(); return b; }
    public static Pen Line(Brush b, double w) { var p = new Pen(b, w) { StartLineCap = PenLineCap.Round, EndLineCap = PenLineCap.Round, LineJoin = PenLineJoin.Round }; p.Freeze(); return p; }
    /// 頂點加圓角半徑，圍成一圈（x、y、半徑，三個一組）
    public static Geometry Loop(params double[] q) {
        int n = q.Length / 3; var g = new StreamGeometry(); Func<int, Point> at = i => new Point(q[(i + n) % n * 3], q[(i + n) % n * 3 + 1]);
        using (var c = g.Open()) for (int i = 0; i < n; i++) {
            Point p = at(i); Vector a = at(i - 1) - p, b = at(i + 1) - p; a.Normalize(); b.Normalize(); double r = q[i * 3 + 2], turn = Math.Acos(Math.Max(-1, Math.Min(1, a * b))), t = r / Math.Tan(turn / 2);
            if (i == 0) c.BeginFigure(p + a * t, true, true); else c.LineTo(p + a * t, true, true);
            c.ArcTo(p + b * t, new Size(r, r), 0, false, Vector.CrossProduct(a, b) < 0 ? SweepDirection.Clockwise : SweepDirection.Counterclockwise, true, true);
        }
        g.FillRule = FillRule.Nonzero; g.Freeze(); return g;
    }
    /// 整張便簽的外框；上緣是耳尖
    public static Geometry Outline(double w, double h) {
        double k = K, t = Ear; return Loop(0, t + 8 * k, 30 * k, 10 * k, t - 29 * k, 6.5 * k, 36 * k, t - 7 * k, 7 * k, 54 * k, t - 7 * k, 7 * k, 80 * k, t - 29 * k, 6.5 * k, 90 * k, t, 9 * k, w, t, Round, w, h, Round, 0, h, Round);
    }
    public static Geometry HeadOutline() { var g = Cat.Head.Clone(); g.Transform = new MatrixTransform(K, 0, 0, -K, 0, Ear); g.Freeze(); return g; }
}

/// 圓潤的線條圖示，24 點的格子，和 Mac 版同一套
static class Icons {
    static readonly Dictionary<string, string> D = new Dictionary<string, string> {
        { "new", "M12,5.4V18.6M5.4,12H18.6" }, { "list", "M4,7.4a2.6,2.6 0 1 0 5.2,0a2.6,2.6 0 1 0 -5.2,0M13,7.4H20M4,16.6a2.6,2.6 0 1 0 5.2,0a2.6,2.6 0 1 0 -5.2,0M13,16.6H20" },
        { "trash", "M4.6,7H19.4M9,6.8C9.2,3.2 14.8,3.2 15,6.8M6.6,7.2L7.3,17.2C7.5,19 8.6,20 10.4,20H13.6C15.4,20 16.5,19 16.7,17.2L17.4,7.2M10.3,11L10.5,16M13.7,11L13.5,16" },
        { "pin", "M9.4,4.4H14.6V9.6C14.6,11.2 16.8,11.4 16.8,13.4H7.2C7.2,11.4 9.4,11.2 9.4,9.6ZM12,13.4V20" },
        { "copy", "M11.8,8.4H16.4A3.2,3.2 0 0 1 19.6,11.6V16.6A3.2,3.2 0 0 1 16.4,19.8H11.8A3.2,3.2 0 0 1 8.6,16.6V11.6A3.2,3.2 0 0 1 11.8,8.4ZM5.6,15.4C4.8,15.4 4.4,15 4.4,14.2V7.4A3.2,3.2 0 0 1 7.6,4.2H12C14,4.2 15.2,4.6 15.2,5.4" },
        { "show", "M3.6,12C7.2,4.8 16.8,4.8 20.4,12C16.8,19.2 7.2,19.2 3.6,12Z" }, { "hide", "M3.6,12C7.2,4.8 16.8,4.8 20.4,12C16.8,19.2 7.2,19.2 3.6,12ZM5.6,18.8L18.4,5.2" },
        { "find", "M4.6,10.6A6,6 0 1 1 16.6,10.6A6,6 0 1 1 4.6,10.6ZM15,15L19.6,19.6" }, { "line", "M9.6,4.2H14.4A1.8,1.8 0 0 1 14.4,7.8H9.6A1.8,1.8 0 0 1 9.6,4.2ZM9.6,10.2H14.4A1.8,1.8 0 0 1 14.4,13.8H9.6A1.8,1.8 0 0 1 9.6,10.2ZM9.6,16.2H14.4A1.8,1.8 0 0 1 14.4,19.8H9.6A1.8,1.8 0 0 1 9.6,16.2Z" }, { "undo", "M8.6,4.8L4.6,8.8L8.6,12.8M5,8.8H14.4A4.9,4.9 0 0 1 14.4,18.6H8" }, { "back", "M6.07,8.96A7.2,7.2 0 1 1 6.7,16.13M3.3,6L5.7,9.4L9.4,7.7M12.6,8.2V12.3L15.4,13.9" }, { "close", "M6.6,6.6L17.4,17.4M17.4,6.6L6.6,17.4" }, { "check", "M5.4,12.6L10,17L18.6,7.4" }, { "gear", "M4.4,7.4H12.4M17.4,7.4H19.6M12.4,7.4a2.5,2.5 0 1 0 5,0a2.5,2.5 0 1 0 -5,0M4.4,16.6H6.6M11.6,16.6H19.6M6.6,16.6a2.5,2.5 0 1 0 5,0a2.5,2.5 0 1 0 -5,0" }, { "quit", "M7.2,6.8A7.2,7.2 0 1 0 16.8,6.8M12,3.6V11.4" },
    };
    public static void Draw(DrawingContext dc, string n, Brush b, double side, double w = 1.7) {
        double k = side / 24; dc.PushTransform(new ScaleTransform(k, k)); if (n == "pin") dc.PushTransform(new RotateTransform(40, 12, 12)); var p = Shape.Line(b, w);
        if (n == "more") foreach (double x in new[] { 6.0, 12, 18 }) dc.DrawEllipse(b, null, new Point(x, 12), 1.7, 1.7);
        else if (n == "fold") { dc.DrawGeometry(null, p, Shape.Loop(3.8, 19.6, 5.6, 3.8, 9.4, 3, 4.8, 3.2, 1.6, 9.2, 7.6, 1, 14.8, 7.6, 1, 19.2, 3.2, 1.6, 20.2, 9.4, 3, 20.2, 19.6, 5.6)); foreach (double x in new[] { 8.8, 15.2 }) dc.DrawEllipse(b, null, new Point(x, 13), w * .72, w * .72); }
        else { dc.DrawGeometry(null, p, Geometry.Parse(D[n])); if (n == "show" || n == "hide") dc.DrawEllipse(b, null, new Point(12, 12), 2.5, 2.5); }
        if (n == "pin") dc.Pop(); dc.Pop();
    }
}
/// 一個圖示
class Glyph : FrameworkElement {
    public string Name_; public Brush Ink; public double Weight = 1.7;
    public Glyph(string n, double side, Brush ink, double w = 1.7) { Name_ = n; Ink = ink; Weight = w; Width = Height = side; IsHitTestVisible = false; }
    protected override void OnRender(DrawingContext dc) { if (Name_ != null) Icons.Draw(dc, Name_, Ink, Width, Weight); }
}
