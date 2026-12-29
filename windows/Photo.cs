using System;
using static Words;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Effects;
using System.Windows.Media.Imaging;

/// 便簽上的圖片檔：和便簽放在同一個資料夾，檔名是「便簽的 id.第幾張」
static class Pics {
    const int Longest = 1600; static readonly string[] kinds = { ".jpg", ".jpeg", ".jpe", ".jfif", ".png", ".gif", ".bmp", ".tif", ".tiff", ".webp", ".heic", ".heif", ".avif" };
    static string At(string f) { return Path.Combine(Store.Folder, f); }
    public static bool There(string f) { return File.Exists(At(f)); }
    public static byte[] Data(string f) { try { return File.ReadAllBytes(At(f)); } catch { return null; } }
    /// 拿掉的圖從現在起算一天才清，馬上復原還在
    public static void Touch(string f) { try { File.SetLastWriteTimeUtc(At(f), DateTime.UtcNow); } catch { } }

    public static BitmapSource Open(byte[] b) { return BitmapDecoder.Create(new MemoryStream(b), BitmapCreateOptions.PreservePixelFormat, BitmapCacheOption.None).Frames[0]; }
    /// 手機直著拍的照片，檔案裡是躺著的，方向另外記
    static int Turned(BitmapSource s) { try { var m = s.Metadata as BitmapMetadata; var o = m == null ? null : m.GetQuery("System.Photo.Orientation"); return o == null ? 1 : Convert.ToInt32(o); } catch { return 1; } }
    /// 縮到 1600 點以內再存一份；拍照的地點、時間不留。看得到透明的存 PNG，其他存 JPEG
    public static Pic Keep(BitmapSource s, string id) {
        int o = Turned(s); double k = Math.Min(1, (double)Longest / Math.Max(s.PixelWidth, s.PixelHeight)); var t = new TransformGroup(); t.Children.Add(new ScaleTransform(o == 2 || o == 4 || o == 5 || o == 7 ? -k : k, k)); t.Children.Add(new RotateTransform(o == 3 || o == 4 ? 180 : o == 6 || o == 7 ? 90 : o == 5 || o == 8 ? 270 : 0));
        System.Collections.ObjectModel.ReadOnlyCollection<ColorContext> color = null; try { var f = s as BitmapFrame; if (f != null && s.Format != PixelFormats.Cmyk32) color = f.ColorContexts; } catch { }
        var small = k == 1 && o == 1 ? s : new TransformedBitmap(s, t); bool png = SeeThrough(small); var b = new FormatConvertedBitmap(small, png ? PixelFormats.Bgra32 : PixelFormats.Bgr24, null, 0); byte[] data = null;
        foreach (var c in new[] { color, null }) try { var e = png ? (BitmapEncoder)new PngBitmapEncoder() : new JpegBitmapEncoder { QualityLevel = 85 }; e.Frames.Add(BitmapFrame.Create(b, null, null, c)); using (var m = new MemoryStream()) { e.Save(m); data = m.ToArray(); } break; } catch when (c != null) { }   // 有的色彩描述檔寫不進去，就不帶
        int n = 1; while (There(id + "." + n + ".jpg") || There(id + "." + n + ".png")) n++; string name = id + "." + n + (png ? ".png" : ".jpg"); return Store.Write(data, name) ? new Pic { File = name, W = b.PixelWidth, H = b.PixelHeight } : null;
    }
    static bool SeeThrough(BitmapSource s) {
        if (s.Format == PixelFormats.Bgr24 || s.Format == PixelFormats.Bgr32 || s.Format == PixelFormats.Gray8 || s.Format == PixelFormats.Rgb24 || s.Format == PixelFormats.Cmyk32) return false; double k = Math.Min(1, 96.0 / Math.Max(s.PixelWidth, s.PixelHeight));
        var b = new FormatConvertedBitmap(new TransformedBitmap(s, new ScaleTransform(Math.Max(k, 1.0 / s.PixelWidth), Math.Max(k, 1.0 / s.PixelHeight))), PixelFormats.Bgra32, null, 0); var p = new byte[b.PixelWidth * b.PixelHeight * 4]; b.CopyPixels(p, b.PixelWidth * 4, 0); return Enumerable.Range(0, p.Length / 4).Any(i => p[i * 4 + 3] < 245);
    }
    /// 中間那一段，從上面數下來到哪裡才有東西（0～0.6）
    public static double Crown(BitmapSource s) {
        var b = new FormatConvertedBitmap(s, PixelFormats.Bgra32, null, 0); int w = b.PixelWidth, h = b.PixelHeight, x = w * 46 / 100, n = Math.Max(1, w * 8 / 100); var p = new byte[n * h * 4]; b.CopyPixels(new Int32Rect(x, 0, n, h), p, n * 4, 0); for (int y = 0; y < h * 6 / 10; y++) for (int i = 0; i < n; i++) if (p[(y * n + i) * 4 + 3] > 128) return (double)y / h; return 0;
    }
    /// 只解開畫面用得到的大小
    public static BitmapSource Image(string f, int wide) { try { var b = Data(f); if (b == null) return null; var i = new BitmapImage(); i.BeginInit(); i.CacheOption = BitmapCacheOption.OnLoad; if (wide > 0) i.DecodePixelWidth = Math.Min(wide, Open(b).PixelWidth); i.StreamSource = new MemoryStream(b); i.EndInit(); i.Freeze(); return i; } catch { return null; } }

    static bool Kind(string f) { return kinds.Contains((Path.GetExtension(f) ?? "").ToLowerInvariant()); }
    static string[] Files(IDataObject d) { try { return d.GetDataPresent(DataFormats.FileDrop) ? ((string[])d.GetData(DataFormats.FileDrop) ?? new string[0]).Where(Kind).ToArray() : new string[0]; } catch { return new string[0]; } }
    static readonly string[] raw = { "PNG", "FileContents" };
    /// 同時有文字的（例如從 Excel 拷貝），照舊收文字；只有網址的不算
    static bool Wordy(IDataObject d) { try { string s = ((d.GetDataPresent(DataFormats.UnicodeText) ? d.GetData(DataFormats.UnicodeText) as string : null) ?? "").Trim(); return s != "" && (s.Any(char.IsWhiteSpace) || !s.StartsWith("http", StringComparison.OrdinalIgnoreCase)); } catch { return false; } }
    public static bool Any(IDataObject d) { return Files(d).Length > 0 || (raw.Any(d.GetDataPresent) || d.GetDataPresent(DataFormats.Bitmap)) && !Wordy(d); }
    /// 剪貼簿、拖進來的東西裡有哪些圖
    public static List<Func<BitmapSource>> Read(IDataObject d) {
        var f = Files(d); if (f.Length > 0) return Files(f); var o = new List<Func<BitmapSource>>(); if (Wordy(d)) return o;
        foreach (string k in raw) try { var s = d.GetDataPresent(k) ? d.GetData(k) as Stream : null; if (s == null) continue; var m = new MemoryStream(); s.Position = 0; s.CopyTo(m); var b = m.ToArray(); if (Open(b).PixelWidth > 0) { o.Add(() => Open(b)); return o; } } catch { }
        // 剪貼簿的點陣圖沒有可靠的透明度，一律當作不透明
        try { var i = d.GetDataPresent(DataFormats.Bitmap) ? d.GetData(DataFormats.Bitmap, true) as BitmapSource : null; if (i != null) o.Add(() => new FormatConvertedBitmap(i, PixelFormats.Bgr32, null, 0)); } catch { }
        return o;
    }
    public static List<Func<BitmapSource>> Files(IEnumerable<string> l) { return l.Select(x => new Func<BitmapSource>(() => Open(File.ReadAllBytes(x)))).ToList(); }

    /// 文字和圖一起，給 Word、Outlook 這類程式貼上
    public static string Rich(string text, Func<int, IEnumerable<Pic>> under, IEnumerable<Pic> loose) {
        var o = new StringBuilder(@"{\rtf1\ansi\deff0{\fonttbl{\f0 Segoe UI;}}\uc1\f0\fs22 "); Action<Pic> pic = p => {
            var b = Data(p.File); if (b == null) return; BitmapSource s; try { s = Open(b); } catch { return; } double k = Math.Min(1, 560.0 / s.PixelWidth); o.Append(@"\par{\pict").Append(p.File.EndsWith(".png") ? @"\pngblip" : @"\jpegblip").Append(@"\picw" + s.PixelWidth + @"\pich" + s.PixelHeight + @"\picwgoal" + (int)(s.PixelWidth * k * 15) + @"\pichgoal" + (int)(s.PixelHeight * k * 15) + " ").Append(BitConverter.ToString(b).Replace("-", "").ToLowerInvariant()).Append("}"); };
        var l = Rules.ForCopy(text).Split('\n'); for (int i = 0; i < l.Length; i++) { if (i > 0) o.Append(@"\par "); foreach (char c in l[i]) if (c == '\\' || c == '{' || c == '}') o.Append('\\').Append(c); else if (c < 128) o.Append(c); else o.Append(@"\u" + (short)c + "?"); foreach (var p in under(i)) pic(p); } foreach (var p in loose) pic(p); return o.Append("}").ToString();
    }
}

/// 便簽上的一張圖。上面有個小東西釘著，釘著的圖佔住那幾行，拿下來就能到處放
class Photo : Canvas {
    /// 照片的白邊；圖釘那一格在照片上緣上面留多高
    const double Edge = 2.5, Top_ = 34, Curl = .7, Curled = 1.1;
    readonly Page page; Pic pic; readonly Border lift = new Border(); readonly System.Windows.Shapes.Path under = new System.Windows.Shapes.Path(), back = new System.Windows.Shapes.Path(), card = new System.Windows.Shapes.Path(); readonly Image cut = new Image { Stretch = System.Windows.Media.Stretch.Fill }; readonly Knob pin, cross, grip; readonly RotateTransform turn = new RotateTransform(); int px; double crown; bool over, floating, dressed;
    /// 釘好了幾成（0～1）、角落翹多少、歪了幾成（滑過去就轉正，看得清楚）：都會慢慢變
    static readonly DependencyProperty HeldProperty = DependencyProperty.Register("Held", typeof(double), typeof(Photo), new PropertyMetadata(0.0, (o, e) => ((Photo)o).Hang())), CornerProperty = DependencyProperty.Register("Corner", typeof(double), typeof(Photo), new PropertyMetadata(Curl, (o, e) => ((Photo)o).Bend())), SkewProperty = DependencyProperty.Register("Skew", typeof(double), typeof(Photo), new PropertyMetadata(1.0, (o, e) => ((Photo)o).Tip()));
    double Held { get { return (double)GetValue(HeldProperty); } } double Corner { get { return (double)GetValue(CornerProperty); } }
    public Pic Pic { get { return pic; } set { bool same = dressed && (pic.Line == null) == (value.Line == null); pic = value; if (!same) Dress(); } }
    /// 圖在頁面上的框（從文字的左上角算）
    public Rect Box { get { return new Rect(GetLeft(this), GetTop(this), Width, Height); } }
    public Photo(Page p, Pic c) {
        page = p; pic = c; RenderTransform = turn; RenderTransformOrigin = new Point(.5, .5); Cursor = Cursors.SizeAll; lift.CornerRadius = new CornerRadius(3); lift.Background = back.Fill = Brushes.White; SetLeft(lift, 4); RenderOptions.SetBitmapScalingMode(cut, BitmapScalingMode.HighQuality);
        pin = new Knob(40, 66, DrawPin, () => { if (pic.Line != null) return new Rect(6, Top_ - 11, 28, 24); var r = Kind.Loose(Room); r.Offset(20, Top_); r.Inflate(2, 2); return r; }) { Cursor = Cursors.Hand }; cross = new Knob(18, 18, DrawCross) { Cursor = Cursors.Hand }; grip = new Knob(23, 23, DrawGrip) { Cursor = Cursors.SizeNWSE }; foreach (var e in new UIElement[] { lift, under, back, card, cut, pin, cross, grip }) Children.Add(e); SetValue(HeldProperty, c.Line == null ? 0.0 : 1.0); lift.IsHitTestVisible = under.IsHitTestVisible = back.IsHitTestVisible = false; under.Fill = Shape.Grey(.74, 1); under.Effect = new DropShadowEffect { ShadowDepth = 0, BlurRadius = 3, Opacity = .24, RenderingBias = RenderingBias.Performance }; Speak();
        MouseEnter += delegate { Hover(true); }; MouseLeave += delegate { Hover(false); }; MouseLeftButtonDown += Down; MouseRightButtonUp += (s, e) => { e.Handled = true; Menu().Open(new Point(Native.Cursor().X / Native.Scale, Native.Cursor().Y / Native.Scale)); };
    }
    public void Speak() { System.Windows.Automation.AutomationProperties.SetName(this, T("picture")); cross.ToolTip = T("picDelete"); pin.ToolTip = pic.Line == null ? T("pin") : T("unpin"); }
    bool Cut { get { return pic.File.EndsWith(".png"); } }
    /// 去背的圖照它的形狀；其他的像一張沖好的照片：細白邊，上面釘住、下面微微翹起，所以影子在下半截比較重
    void Dress() {
        dressed = true; double up = floating ? 1.5 : 1; Func<double, double, double, Effect> cast = (y, blur, a) => new DropShadowEffect { ShadowDepth = y * up, BlurRadius = blur * up, Opacity = a, Direction = 270, RenderingBias = RenderingBias.Performance };
        if (Cut) cut.Effect = cast(1.8, 6, .32); else { lift.Effect = cast(3, 8, .32); back.Effect = cast(.8, 3.5, .26); } lift.Visibility = under.Visibility = back.Visibility = card.Visibility = Cut ? Visibility.Collapsed : Visibility.Visible; Go(HeldProperty, pic.Line == null ? 0 : 1, .28); Hang(); Hover(over); Speak();
    }
    void Go(DependencyProperty p, double to, double secs) {
        double from = (double)GetValue(p); if (from == to) return; BeginAnimation(p, null); SetValue(p, to); if (!global::Glide.Still && IsVisible) BeginAnimation(p, new System.Windows.Media.Animation.DoubleAnimation(from, to, TimeSpan.FromSeconds(secs)) { FillBehavior = System.Windows.Media.Animation.FillBehavior.Stop });
    }
    /// 釘著的一直看得到；沒釘的滑過去才出現，點一下釘住。照片的角落平常就微微翹著，改大小的斜線滑過去才有
    public void Hover(bool on) { over = on; cross.Visibility = on ? Visibility.Visible : Visibility.Hidden; grip.Visibility = on || !Cut ? Visibility.Visible : Visibility.Hidden; pin.Visibility = on || pic.Line != null ? Visibility.Visible : Visibility.Hidden; Go(CornerProperty, on ? Curled : Curl, .13); Go(SkewProperty, on ? 0 : 1, .18); foreach (var k in new[] { pin, cross, grip }) k.InvalidateVisual(); }
    public void Put(Rect r) {
        SetLeft(this, r.X); SetTop(this, r.Y); Width = r.Width; Height = r.Height; cut.Width = r.Width; cut.Height = r.Height; SetTop(lift, r.Height / 2); lift.Height = r.Height / 2 - 1; SetLeft(cross, r.Width - 10); SetTop(cross, -8); SetLeft(grip, r.Width - 18); SetTop(grip, r.Height - 18); Load(); SetLeft(pin, r.Width / 2 - 20); SetTop(pin, r.Height * crown - Top_); Bend(); Tip(); Hang(); var b = card.Fill as ImageBrush; if (b != null) b.Viewbox = new Rect(Edge / r.Width, Edge / r.Height, 1 - 2 * Edge / r.Width, 1 - 2 * Edge / r.Height);
    }
    /// 照片的形狀：右下角往裡面翹 f，從離角落 n 的地方慢慢彎進去
    static Geometry Sheet_(double x0, double y0, double x, double y, double k, double f, double n) {
        double t = .8, a = f * t * t, q = y - n + n * .55 * 2 * t * (1 - t) + (n - f) * t * t; var g = new StreamGeometry(); var z = new Size(k, k); using (var c = g.Open()) {
            c.BeginFigure(new Point(x0 + k, y0), true, true); c.LineTo(new Point(x - k, y0), true, false); c.ArcTo(new Point(x, y0 + k), z, 0, false, SweepDirection.Clockwise, true, false); c.LineTo(new Point(x, y - n), true, false); c.QuadraticBezierTo(new Point(x, y - n + n * .55 * t), new Point(x - a, q), true, false);
            c.QuadraticBezierTo(new Point(x - f, y - f), new Point(x - (y - q), y - a), true, false); c.QuadraticBezierTo(new Point(x - n + n * .55 * t, y), new Point(x - n, y), true, false); c.LineTo(new Point(x0 + k, y), true, false); c.ArcTo(new Point(x0, y - k), z, 0, false, SweepDirection.Clockwise, true, false); c.LineTo(new Point(x0, y0 + k), true, false); c.ArcTo(new Point(x0 + k, y0), z, 0, false, SweepDirection.Clockwise, true, false); }
        g.Freeze(); return g;
    }
    void Tip() { double u = (double)GetValue(SkewProperty); if (Width > 0) turn.Angle = Rules.Lean(pic.File, Width, Height) * u * u * (3 - 2 * u); }
    void Bend() {
        if (Cut || double.IsNaN(Width)) return; double w = Width, h = Height, f = Corner, e = Edge; lift.Width = Math.Max(1, w - 14);
        back.Data = Sheet_(0, 0, w, h, 4, f, 16); card.Data = Sheet_(e, e, w - e, h - e, 2, f, 16 - e); under.Data = Shape.Loop(w, h - 13, .1, w, h, 5, w - 13, h, .1, w - 12, h - 12, 1); grip.InvalidateVisual();
    }
    /// 收起來、藏起來時把圖放掉，不佔記憶體
    public void Sleep() { card.Fill = null; cut.Source = null; px = 0; }
    void Load() {
        if (!page.IsVisible) return; int need = (int)Math.Ceiling(Width * Native.Scale / 128) * 128; if (px >= need && px <= need * 2) return; px = need; var i = Pics.Image(pic.File, need); if (Cut) { cut.Source = i; if (i != null) crown = Pics.Crown(i); } else { var b = new ImageBrush(i) { Stretch = System.Windows.Media.Stretch.Fill }; RenderOptions.SetBitmapScalingMode(b, BitmapScalingMode.HighQuality); card.Fill = b; }
    }

    Pin Kind { get { return Pin.All[Rules.Pin(pic.File)]; } }
    /// 圖釘到便簽最上面還有多少，抬起來才不會被切掉
    double Room { get { double y = GetTop(this); return Math.Max(0, Math.Min(Top_, (double.IsNaN(y) ? 0 : y) + Page.Top_ + Height * crown) - 2); } }
    /// 抬得越高，影子越遠
    void Hang() { double high = 1 - Held; pin.Effect = new DropShadowEffect { ShadowDepth = 1 + 2 * high, BlurRadius = 3 + 4 * high, Opacity = .36, Direction = 270, RenderingBias = RenderingBias.Performance }; pin.InvalidateVisual(); }
    void DrawPin(DrawingContext dc) {
        double y, a; bool held; Kind.Pose(Held, Room, out y, out a, out held); dc.PushTransform(new MatrixTransform(1, 0, 0, -1, 20, Top_ - y)); dc.PushTransform(new RotateTransform(a * 180 / Math.PI)); Kind.Draw(dc, page.Cat, held && !Cut ? new Rect(-Width / 2, -Height - y, Width, Height) : Rect.Empty); dc.Pop(); dc.Pop();
    }
    /// 叉叉是白底一圈項圈色
    void DrawCross(DrawingContext dc) { dc.DrawEllipse(Shape.Grey(0, .2), null, new Point(9, 10), 7.8, 7.8); dc.DrawEllipse(Brushes.White, new Pen(page.Cat.Collar, 1.8), new Point(9, 9), 6.6, 6.6); var p = Shape.Line(page.Cat.Collar, 1.6); foreach (int s in new[] { -1, 1 }) dc.DrawLine(p, new Point(6.8, 9 - 2.2 * s), new Point(11.2, 9 + 2.2 * s)); }
    /// 拉右下角改大小：滑過去有兩條斜線，和便簽右下角一樣。照片的角落平常就微微翹著，有一點明暗
    void DrawGrip(DrawingContext dc) {
        double f = Cut ? 0 : Corner, n = 13.5 - f;
        if (!Cut) { double c = 18 - f; var g = new LinearGradientBrush { MappingMode = BrushMappingMode.Absolute, StartPoint = new Point(c - 8, c - 8), EndPoint = new Point(c, c) }; g.GradientStops.Add(new GradientStop(Color.FromArgb(0, 0, 0, 0), 0)); g.GradientStops.Add(new GradientStop(Color.FromArgb(9, 0, 0, 0), .5)); g.GradientStops.Add(new GradientStop(Color.FromArgb(51, 255, 255, 255), 1)); dc.PushClip(Sheet_(-9, -9, 18, 18, .1, f, 16)); dc.DrawRectangle(g, null, new Rect(-4, -4, 22, 22)); dc.Pop(); }
        if (!over) return; Action<double, Pen> put = (y, p) => { foreach (double d in new[] { 4.5, 9.5 }) dc.DrawLine(p, new Point(n - d, n + y), new Point(n, n - d + y)); }; dc.PushOpacity(.2); put(1, Shape.Line(Brushes.Black, 4)); dc.Pop(); put(0, Shape.Line(Brushes.White, 4)); put(0, Shape.Line(page.Cat.Collar, 1.8));
    }

    // ── 滑鼠 ──

    void Down(object o, MouseButtonEventArgs e) {
        e.Handled = true; Pens.Hide(); page.Tidy(); var a = e.GetPosition(page); double top = page.VerticalOffset; var at = Box; bool resizing = e.OriginalSource == grip, moved = false; var pressed = e.OriginalSource as Knob; double w = at.Width; if (!CaptureMouse()) return;
        Action<MouseEventArgs> move = m => {
            var d = m.GetPosition(page) - a + new Vector(0, page.VerticalOffset - top); if (d.Length > 3) moved = true; if (!moved) return;
            if (resizing) { double most = page.Wide - (pic.Line == null ? Math.Min(pic.X, page.Wide - Rules.PicLeast) : 0); w = Math.Min(most, Math.Max(Rules.PicLeast, at.Width + (d.X + d.Y * at.Width / at.Height) / 2)); if (most - w < 6) w = most; page.Resize(this, w); }   // 右下角：等比例。拉到快滿時剛好滿
            else if (pressed == null) { if (!floating) { floating = true; Panel.SetZIndex(this, 1); Dress(); } page.Carry(this, new Point(at.X + d.X, at.Y + d.Y)); }
        };
        bool up = false; MouseEventHandler go = (s, m) => move(m), lost = null; MouseButtonEventHandler done = (s, m) => { m.Handled = true; move(m); up = true; ReleaseMouseCapture(); };
        lost = delegate {
            MouseMove -= go; MouseLeftButtonUp -= done; LostMouseCapture -= lost; bool end = floating; floating = false; Panel.SetZIndex(this, 0); Dress(); if (!IsMouseOver) Hover(false);
            if (moved && resizing) page.Resized(this); else if (end) page.Land(this); else if (up && !moved) { if (pressed == cross) page.Remove(this); else if (pressed == pin) page.Pin(this); else if (e.ClickCount == 2) page.Widen(this); }
        };
        MouseMove += go; MouseLeftButtonUp += done; LostMouseCapture += lost;
    }
    public Flyout Menu() {
        return new Flyout(190, 10, true).Item(pic.Line == null ? T("pin") : T("unpin"), "", () => page.Pin(this)).Item(T("picWide"), "", () => page.Widen(this)).Line().Item(T("picCopy.win"), "", () => { try { Clipboard.SetImage(Pics.Image(pic.File, 0)); } catch { } }).Item(T("picDelete"), "", () => page.Remove(this));
    }
    /// 圖釘、叉叉、把手：各自有提示和游標。zone 是碰得到的範圍，沒說就是整塊
    class Knob : FrameworkElement {
        readonly Action<DrawingContext> draw; readonly Func<Rect> zone; public Knob(double w, double h, Action<DrawingContext> d, Func<Rect> z = null) { draw = d; zone = z; Width = w; Height = h; }
        protected override void OnRender(DrawingContext dc) { dc.DrawRectangle(Brushes.Transparent, null, zone != null ? zone() : new Rect(0, 0, Width, Height)); draw(dc); }
    }
}
