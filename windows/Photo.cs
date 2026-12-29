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
    public static string Filter { get { return T("picture") + "|" + string.Join(";", kinds.Select(k => "*" + k)); } }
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

/// 便簽上的一張圖。上面的貓爪是釘子：釘著的圖佔住那幾行，拿下釘子就能到處放
class Photo : Canvas {
    readonly Page page; Pic pic; readonly Border back = new Border(), card = new Border(); readonly Image cut = new Image { Stretch = Stretch.Fill }; readonly Knob paw, cross, grip; int px; bool over, floating, dressed;
    public Pic Pic { get { return pic; } set { bool same = dressed && (pic.Line == null) == (value.Line == null); pic = value; if (!same) Dress(); } }
    /// 圖在頁面上的框（從文字的左上角算）
    public Rect Box { get { return new Rect(GetLeft(this), GetTop(this), Width, Height); } }
    public Photo(Page p, Pic c) {
        page = p; pic = c; Cursor = Cursors.SizeAll; back.CornerRadius = card.CornerRadius = new CornerRadius(5); back.Background = Brushes.White; card.BorderBrush = Shape.Grey(0, .14); card.BorderThickness = new Thickness(.6); RenderOptions.SetBitmapScalingMode(cut, BitmapScalingMode.HighQuality);
        paw = new Knob(24, DrawPaw) { Cursor = Cursors.Hand }; cross = new Knob(18, DrawCross) { Cursor = Cursors.Hand }; grip = new Knob(20, DrawGrip) { Cursor = Cursors.SizeNWSE }; foreach (var e in new UIElement[] { back, card, cut, paw, cross, grip }) Children.Add(e); back.IsHitTestVisible = false; Speak();
        MouseEnter += delegate { Hover(true); }; MouseLeave += delegate { Hover(false); }; MouseLeftButtonDown += Down; MouseRightButtonUp += (s, e) => { e.Handled = true; Menu().Open(new Point(Native.Cursor().X / Native.Scale, Native.Cursor().Y / Native.Scale)); };
    }
    public void Speak() { System.Windows.Automation.AutomationProperties.SetName(this, T("picture")); cross.ToolTip = T("picDelete"); paw.ToolTip = pic.Line == null ? T("pin") : T("unpin"); }
    bool Cut { get { return pic.File.EndsWith(".png"); } }
    void Dress() { dressed = true; bool loose = pic.Line == null || floating; var e = new DropShadowEffect { BlurRadius = loose ? 8 : 4, ShadowDepth = loose ? 2.5 : 1, Direction = 270, Opacity = loose ? .36 : .24, RenderingBias = RenderingBias.Performance }; if (Cut) cut.Effect = e; else back.Effect = e; back.Visibility = card.Visibility = Cut ? Visibility.Collapsed : Visibility.Visible; Hover(over); Speak(); }
    /// 釘著：實心的貓爪；沒釘：滑過去才看得到空心的，點一下釘住
    public void Hover(bool on) { over = on; cross.Visibility = grip.Visibility = on ? Visibility.Visible : Visibility.Hidden; paw.Visibility = on || pic.Line != null ? Visibility.Visible : Visibility.Hidden; foreach (var k in new[] { paw, cross, grip }) k.InvalidateVisual(); }
    public void Put(Rect r) {
        SetLeft(this, r.X); SetTop(this, r.Y); Width = r.Width; Height = r.Height; foreach (var e in new FrameworkElement[] { back, card, cut }) { e.Width = r.Width; e.Height = r.Height; } SetLeft(paw, r.Width / 2 - 12); SetTop(paw, -11); SetLeft(cross, r.Width - 10); SetTop(cross, -8); SetLeft(grip, r.Width - 11); SetTop(grip, r.Height - 11); Load();
    }
    /// 收起來、藏起來時把圖放掉，不佔記憶體
    public void Sleep() { card.Background = null; cut.Source = null; px = 0; }
    void Load() { if (!page.IsVisible) return; int need = (int)Math.Ceiling(Width * Native.Scale / 128) * 128; if (px >= need && px <= need * 2) return; px = need; var i = Pics.Image(pic.File, need); if (Cut) cut.Source = i; else { var b = new ImageBrush(i) { Stretch = Stretch.Fill }; RenderOptions.SetBitmapScalingMode(b, BitmapScalingMode.HighQuality); card.Background = b; } }

    void DrawPaw(DrawingContext dc) {
        bool on = pic.Line != null; var tint = page.Cat.Collar; Action<double, Brush, Brush> put = (y, line, fill) => { dc.PushTransform(new MatrixTransform(1.36, 0, 0, -1.36, 12, 11.5 + y)); dc.DrawGeometry(null, Shape.Line(line, 2.4), Cat.Paw); if (fill != null) dc.DrawGeometry(fill, null, Cat.Paw); dc.Pop(); };
        dc.PushOpacity(.24); put(1.2, Brushes.Black, null); dc.Pop(); put(0, on ? Brushes.White : tint, on ? tint : Brushes.White);
    }
    static void DrawCross(DrawingContext dc) { dc.DrawEllipse(Shape.Grey(.15, .82), null, new Point(9, 9), 7.5, 7.5); var p = Shape.Line(Brushes.White, 1.5); foreach (int s in new[] { -1, 1 }) dc.DrawLine(p, new Point(6.4, 9 - 2.6 * s), new Point(11.6, 9 + 2.6 * s)); }
    void DrawGrip(DrawingContext dc) { dc.DrawEllipse(Shape.Grey(0, .2), null, new Point(10, 11), 6, 6); dc.DrawEllipse(Brushes.White, new Pen(page.Cat.Collar, 2.4), new Point(10, 10), 4.3, 4.3); }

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
            if (moved && resizing) page.Resized(this); else if (end) page.Land(this); else if (up && !moved) { if (pressed == cross) page.Remove(this); else if (pressed == paw) page.Pin(this); else if (e.ClickCount == 2) page.Widen(this); }
        };
        MouseMove += go; MouseLeftButtonUp += done; LostMouseCapture += lost;
    }
    public Flyout Menu() {
        return new Flyout(190, 10, true).Item(pic.Line == null ? T("pin") : T("unpinShort"), "", () => page.Pin(this)).Item(T("picWide"), "", () => page.Widen(this)).Line().Item(T("picCopy.win"), "", () => { try { Clipboard.SetImage(Pics.Image(pic.File, 0)); } catch { } }).Item(T("picDelete"), "", () => page.Remove(this));
    }
    /// 貓爪、叉叉、把手：各自有提示和游標
    class Knob : FrameworkElement {
        readonly Action<DrawingContext> draw; public Knob(double side, Action<DrawingContext> d) { draw = d; Width = Height = side; }
        protected override void OnRender(DrawingContext dc) { dc.DrawRectangle(Brushes.Transparent, null, new Rect(0, 0, Width, Height)); draw(dc); }
    }
}
