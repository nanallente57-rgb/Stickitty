using System;
using System.Collections;
using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Media;

/// 釘住照片的小東西，圖形來自 shared/cats.json（mac/Sources/Pins.swift 匯出的）。分紙後面和紙前面兩層，看起來才是真的夾住。
/// 原點在照片上緣的正中央，往上是正
class Pin {
    class Part { public Geometry D; public double W; public string Ink; public bool Back, Edge, Wire; }
    public static Pin[] All; Part[] parts; double tilt, low, high, rest; double[] flat;
    public static void Read(object l) {
        All = ((IEnumerable)l).Cast<Dictionary<string, object>>().Select(p => new Pin { tilt = Convert.ToDouble(p["tilt"]), low = Convert.ToDouble(p["low"]), high = Convert.ToDouble(p["high"]), rest = Convert.ToDouble(p["rest"]), flat = ((IEnumerable)p["flat"]).Cast<object>().Select(Convert.ToDouble).ToArray(),
            parts = ((IEnumerable)p["parts"]).Cast<Dictionary<string, object>>().Select(q => new Part { D = Shape.Parse((string)q["d"]), W = Convert.ToDouble(q["w"]), Ink = (string)q["ink"], Back = q.ContainsKey("back"), Edge = q.ContainsKey("edge"), Wire = q.ContainsKey("wire") }).ToArray() }).ToArray();
    }
    static double Ease(double x) { double t = Math.Min(1, Math.Max(0, x)); return t * t * (3 - 2 * t); }
    /// 從拿下來（0）到釘好（1）的路上：先抬高到離開紙，再往下夾住。room 是照片上面還有多少空位
    public void Pose(double u, double room, out double y, out double a, out bool held) {
        double lie = Math.Min(rest, Math.Max(0, room - flat[1] - flat[3])), clear = Math.Max(0, Math.Min(room - high, 1 - low)); held = u >= .4;
        if (held) { y = clear * (1 - Ease((u - .4) / .6)); a = 0; } else { y = lie + (clear - lie) * Ease(u / .4); a = tilt * (1 - Ease(u / .4)); }
    }
    /// 拿下來時佔的地方，往下是正
    public Rect Loose(double room) { double y, a; bool held; Pose(0, room, out y, out a, out held); return new Rect(flat[0], -flat[1] - flat[3] - y, flat[2], flat[3]); }
    static Brush Ink(string n, Cat c) {
        if (n == "tint") return c.Collar; if (n == "fur") return c.Paper; if (n == "white") return Brushes.White; if (n == "gold") return gold; if (n == "steel") return steel; if (n == "ink") return ink;
        var k = c.CollarColor; Func<byte, byte> f = v => (byte)Math.Round(v * .78); return new SolidColorBrush(Color.FromRgb(f(k.R), f(k.G), f(k.B)));
    }
    static readonly Brush gold = Shape.Fill("#FFFFCC52"), steel = Shape.Grey(.62, 1), ink = Shape.Fill("#FF3D4054"), shine = Shape.Grey(1, .55);
    static void Run(DrawingContext dc, IEnumerable<Part> l, Func<Part, Brush> k, Func<Part, double> w) { foreach (var q in l) if (w(q) > 0) dc.DrawGeometry(null, Shape.Line(k(q), w(q)), q.D); else dc.DrawGeometry(k(q), null, q.D); }
    /// 鐵絲：深色的邊、中間亮一條；其他的像貼紙，外面一圈白
    static void Paint(DrawingContext dc, Cat c, Part[] l) {
        var wires = l.Where(q => q.Wire).ToArray(); var rest = l.Where(q => !q.Wire).ToArray(); Run(dc, wires, q => Ink("deep", c), q => q.W); Run(dc, wires, q => c.Collar, q => q.W - .7); Run(dc, wires, q => shine, q => .5); Run(dc, rest.Where(q => q.Edge), q => Brushes.White, q => q.W + 2.2); Run(dc, rest, q => Ink(q.Ink, c), q => q.W);
    }
    /// paper＝照片在這個座標裡的框：夾著的時候，後面那層進到框裡就看不見
    public void Draw(DrawingContext dc, Cat c, Rect paper) {
        if (paper.IsEmpty || !parts.Any(q => q.Back)) { Paint(dc, c, parts); return; }
        var big = paper; big.Inflate(99, 99); var g = new GeometryGroup { FillRule = FillRule.EvenOdd }; g.Children.Add(new RectangleGeometry(big)); g.Children.Add(new RectangleGeometry(paper)); dc.PushClip(g); Paint(dc, c, parts); dc.Pop();
        dc.PushClip(new RectangleGeometry(new Rect(paper.X, paper.Y, paper.Width, paper.Height + .5))); Paint(dc, c, parts.Where(q => !q.Back).ToArray()); dc.Pop();
    }
}
