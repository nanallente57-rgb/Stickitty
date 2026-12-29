using System;
using static Words;
using System.Collections.Generic;
using System.Linq;
using System.Reflection;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System.Runtime.Versioning;
using System.Threading;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using Forms = System.Windows.Forms;

[assembly: AssemblyTitle("Stickitty")] [assembly: AssemblyProduct("Stickitty")] [assembly: AssemblyDescription("Cat sticky notes")] [assembly: AssemblyVersion("1.1.0.0")] [assembly: AssemblyFileVersion("1.1.0.0")] [assembly: TargetFramework(".NETFramework,Version=v4.8", FrameworkDisplayName = ".NET Framework 4.8")]

/// 從這裡開始。這裡不直接碰視窗的東西，所以不管是電腦上少了什麼，還是我們自己出錯，都說得出原因，不會悄悄不見
static class Entry {
    public const string Version = "1.1";
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int MessageBoxW(IntPtr h, string s, string title, uint kind);
    [STAThread] static void Main() { try { Go(); } catch (Exception e) { Say(e); } }
    [MethodImpl(MethodImplOptions.NoInlining)] static void Go() {
        #if SELFTEST
        SelfTest.Break("Early");
        #endif
        App.Begin();
    }
    public static void Say(Exception e) {
        string a = "Stickitty ran into a problem and has to close. Notes you have saved are still there.", b = "To report it, press Ctrl+C to copy this message."; try { a = T("broke"); b = T("brokeSay"); } catch { }
        string s = e.ToString(), me = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile); if (me != "") s = s.Replace(me, "%USERPROFILE%"); if (s.Length > 1500) s = s.Substring(0, 1500) + "…";
        s = a + "\n\n" + b + "\n\n" + s + "\n\nStickitty " + Version + ", Windows " + Environment.OSVersion.Version + ", .NET " + Environment.Version;
        #if SELFTEST
        SelfTest.Heard(s);
        #else
        MessageBoxW(IntPtr.Zero, s, "Stickitty", 0x10);
        #endif
    }
}

class App : Application {
    public static bool Leaving; static Forms.NotifyIcon tray; static Flyout menu; static DateTime shut; public static readonly Keys Keys = new Keys();
    /// 測試版把便簽放在別的地方，才不會碰到真的
    #if SELFTEST
    public static readonly string Elsewhere = Environment.GetEnvironmentVariable("STICKITTY_HOME");
    #else
    public const string Elsewhere = null;
    #endif
    static bool broken;
    public static void Begin() {
        bool first; using (new Mutex(true, "Stickitty.One" + Elsewhere?.GetHashCode(), out first)) using (var knock = new EventWaitHandle(false, EventResetMode.AutoReset, "Stickitty.Knock" + Elsewhere?.GetHashCode())) {
            if (!first) { knock.Set(); return; }   // 已經開著：叫它把便簽都拿出來，自己結束
            var a = new App { ShutdownMode = ShutdownMode.OnExplicitShutdown }; a.Startup += delegate { Start(); ThreadPool.RegisterWaitForSingleObject(knock, delegate { a.Dispatcher.BeginInvoke(new Action(Knock)); }, null, -1, false); };
            a.SessionEnding += delegate { Leaving = true; Store.Flush(); }; a.Exit += delegate { Leaving = true; Store.Flush(); if (tray != null) tray.Dispose(); Keys.Off(); }; a.DispatcherUnhandledException += (s, e) => { e.Handled = true; if (broken) return; broken = true; try { Store.Flush(); } catch { } Entry.Say(e.Exception); Quit(); }; a.Run();
        }
    }
    /// 先說好是要結束，視窗才不會把「關閉」當成收成貓頭
    public static void Quit() { Leaving = true; Store.Flush(); Current.Shutdown(); }
    static void Knock() { if (Store.Shown.Count == 0) New(); else Sheet.HideAll(false); }
    static void Start() {
        #if SELFTEST
        SelfTest.Break("Late");
        #endif
        Look.Refresh(); Prefs.Load(); Words.Refresh(); Store.Load(); if (Prefs.Get("met", "") == "") { Prefs.Set("met", "1"); if (Store.Notes.Count == 0) Welcome(); } foreach (var n in Store.Shown) Sheet.Show_(n); Team.Restore();
        tray = new Forms.NotifyIcon { Icon = Small(), Text = "Stickitty", Visible = true };
        tray.MouseUp += (s, e) => { if (e.Button == Forms.MouseButtons.Left || e.Button == Forms.MouseButtons.Right) Menu(); }; Keys.Fire = k => { if (k == "new") New(); else if (k == "line") Team.Tidy(); else Sheet.HideAll(!Sheet.Hidden_); }; Keys.Reload(); Microsoft.Win32.SystemEvents.DisplaySettingsChanged += delegate { Current.Dispatcher.BeginInvoke(new Action(Sheet.Gather)); };
        #if SELFTEST
        SelfTest.Go();
        #endif
    }
    static System.Drawing.Icon Small() { try { using (var s = typeof(App).Assembly.GetManifestResourceStream("icon.ico")) return new System.Drawing.Icon(s, Forms.SystemInformation.SmallIconSize); } catch { return System.Drawing.SystemIcons.Application; } }
    static void Welcome() {
        var v = SystemParameters.WorkArea; var n = new Note { CatId = "orange", W = 262, H = 222, Text = T("hello") }; n.X = v.Right - n.W - 60; n.Y = v.Top + 60; Prefs.Set("lastCat", "orange"); Store.Add(n);
    }
    public static void New() { if (Sheet.Hidden_) Sheet.HideAll(false); Sheet.Fresh(); }

    /// 右下角圖示的選單
    static void Menu() {
        if (menu != null || (DateTime.UtcNow - shut).TotalMilliseconds < 250) return; var p = Native.Cursor(); var at = new Point(p.X / Native.Scale - 110, p.Y / Native.Scale - 12); menu = TrayMenu(); menu.Closed += delegate { menu = null; shut = DateTime.UtcNow; }; menu.Open(at, true);
    }
    /// 兩種樣子，設定裡換：系統選單那樣的純文字，或有貓、有圖示的面板
    public static Flyout TrayMenu() {
        Store.Sweep(); bool panel = Prefs.Panel; var cat = Prefs.Face; var f = new Flyout(panel ? 256 : 238, 10, true); var bin = Store.Bin; var tint = cat.Tint; Func<string, string> icon = n => panel ? n : null;
        if (panel) {
            var top = new DockPanel { Margin = new Thickness(8, 6, 3, 6), LastChildFill = false }; top.Children.Add(new Image { Source = cat.Icon(27), Width = 27, Height = 27, Margin = new Thickness(0, 0, 9, 0) }); top.Children.Add(new TextBlock { Text = "Stickitty", FontSize = 15, FontWeight = FontWeights.SemiBold, Foreground = Look.Ink, VerticalAlignment = VerticalAlignment.Center });
            foreach (var t in new[] { new Tool("quit", T("quitApp"), () => { f.Away(); Quit(); }), new Tool("gear", T("settings"), () => { f.Away(); Settings.Open(); }) }) { t.Tint(Look.Soft); t.Opacity = 1; t.Width = t.Height = 26; DockPanel.SetDock(t, Dock.Right); top.Children.Add(t); } f.Add(top);
        }
        f.Add(new Row(T("new"), Keys.Label("new"), () => { f.Away(); New(); }, null, null, icon("new"), tint)); if (!panel) f.Line();
        f.Add(new Row(Sheet.Hidden_ ? T("showAll") : T("hideAll"), Keys.Label("hide"), () => { f.Away(); Sheet.HideAll(!Sheet.Hidden_); }, null, null, icon(Sheet.Hidden_ ? "show" : "hide"), tint) { IsEnabled = Store.Shown.Count > 0 }); var all = Store.Shown;
        f.Add(new Row(Team.CanPutBack ? T("putBack") : T("lineUp"), Keys.Label("line"), () => { f.Away(); Team.Tidy(); }, null, null, icon(Team.CanPutBack ? "undo" : "line"), tint) { IsEnabled = all.Count > 0 });
        // 點一下展開，整個選單往上長
        Action<string, int, string, List<Row>> drop = (name, count, pic, rows) => {
            var l = new StackPanel(); foreach (var r in rows) { r.Margin = new Thickness(panel ? 0 : 12, 0, 0, 0); l.Children.Add(r); } UIElement body = rows.Count > 9 ? new ScrollViewer { Content = l, MaxHeight = 264, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Focusable = false } : (UIElement)l; body.Visibility = Visibility.Collapsed;
            f.Add(new Row(name, count > 0 ? T("sheets", count) : "", () => { double b = f.Top + f.ActualHeight; body.Visibility = body.Visibility != Visibility.Visible ? Visibility.Visible : Visibility.Collapsed; f.UpdateLayout(); f.Top = Math.Max(0, b - f.ActualHeight); }, null, null, icon(pic), tint) { IsEnabled = count > 0 }); f.Add(body);
        };
        drop(T("find"), all.Count, "find", all.Select(n => { string t; int a, b; Rules.Sum(n.Text, out t, out a, out b); return new Row(n.Name, a > 0 ? a + "" : "", () => { f.Away(); Sheet.Find(n); }, null, n.Cat.Icon(20)); }).ToList()); if (panel) f.Line();
        var gone = new List<Row>();
        foreach (var n in bin.Take(8)) { var k = n; gone.Add(new Row(n.Name, n.Gone.Value.ToLocalTime().ToString("M/d"), () => { f.Away(); Sheet.Rescue(k); }, null, n.Cat.Icon(20))); }
        if (bin.Count > 0) gone.Add(new Row(T("empty"), "", () => { f.Away(); if (MessageBox.Show(T("emptyAsk", bin.Count) + "\n\n" + T("emptySay", Rules.DaysInBin), "Stickitty", MessageBoxButton.OKCancel, MessageBoxImage.None, MessageBoxResult.Cancel) == MessageBoxResult.OK) bin.ForEach(Store.Erase); }, null, null, icon("trash"), tint)); drop(T("bin"), bin.Count, "back", gone); return panel ? f : f.Line().Item(T("settings"), "", () => Settings.Open()).Item(T("quit"), "", Quit);
    }
}

/// 全域快速鍵：預設 Ctrl+Alt+N 新增、Ctrl+Alt+H 全部隱藏／顯示、Ctrl+Alt+L 全部收好排隊
class Keys {
    public Action<string> Fire = s => { }; public static readonly string[] Names = { "new", "hide", "line" }; HwndSource w; readonly HashSet<string> taken = new HashSet<string>();
    /// 存成「修飾鍵,按鍵」；空字串＝不用
    static string Raw(string n) { return Prefs.Get("key." + n, ((int)(ModifierKeys.Control | ModifierKeys.Alt)) + "," + (int)(n == "new" ? Key.N : n == "hide" ? Key.H : Key.L)); }
    static bool Parse(string n, out ModifierKeys m, out Key k) { var p = Raw(n).Split(','); int a = 0, b = 0; bool ok = p.Length == 2 && int.TryParse(p[0], out a) && int.TryParse(p[1], out b); m = (ModifierKeys)a; k = (Key)b; return ok; }
    public static string Label(string n) { ModifierKeys m; Key k; return Parse(n, out m, out k) ? Text(m, k) : ""; }
    public static string Text(ModifierKeys m, Key k) { string s = ""; if ((m & ModifierKeys.Control) != 0) s += "Ctrl+"; if ((m & ModifierKeys.Alt) != 0) s += "Alt+"; if ((m & ModifierKeys.Shift) != 0) s += "Shift+"; if ((m & ModifierKeys.Windows) != 0) s += "Win+"; string t = k.ToString(); return s + (t.Length == 2 && t[0] == 'D' && char.IsDigit(t[1]) ? t.Substring(1) : t); }
    public void Set(string n, ModifierKeys m, Key k) { Prefs.Set("key." + n, k == Key.None ? "" : (int)m + "," + (int)k); Reload(); }
    public bool Taken(string n) { return taken.Contains(n); }
    public void Off() { if (w != null) for (int i = 0; i < Names.Length; i++) Native.UnregisterHotKey(w.Handle, i + 1); }
    public void Reload() {
        if (w == null) { w = new HwndSource(new HwndSourceParameters("Stickitty keys") { ParentWindow = new IntPtr(-3), WindowStyle = 0, Width = 0, Height = 0 }); w.AddHook(delegate (IntPtr h, int msg, IntPtr a, IntPtr b, ref bool done) { if (msg == 0x312) { done = true; int i = a.ToInt32() - 1; if (i >= 0 && i < Names.Length) Fire(Names[i]); } return IntPtr.Zero; }); }
        Off(); taken.Clear(); for (int i = 0; i < Names.Length; i++) { ModifierKeys m; Key k; if (Parse(Names[i], out m, out k) && !Native.RegisterHotKey(w.Handle, i + 1, (uint)m | 0x4000, (uint)KeyInterop.VirtualKeyFromKey(k))) taken.Add(Names[i]); }
    }
}

/// 設定：只有一頁
class Settings : Flyout {
    static Settings now; const string Run = @"Software\Microsoft\Windows\CurrentVersion\Run"; string asking; bool more; ScrollViewer scroll;
    public static void Open() { if (now == null) { now = new Settings(); now.Closed += delegate { now = null; App.Keys.Reload(); }; var v = SystemParameters.WorkArea; now.WindowStartupLocation = WindowStartupLocation.CenterScreen; now.Show(); } now.Activate(); }
    static bool Login { get { using (var k = Microsoft.Win32.Registry.CurrentUser.OpenSubKey(Run)) return k != null && k.GetValue("Stickitty") != null; } set { using (var k = Microsoft.Win32.Registry.CurrentUser.CreateSubKey(Run)) if (value) k.SetValue("Stickitty", "\"" + Assembly.GetExecutingAssembly().Location + "\""); else k.DeleteValue("Stickitty", false); } }
    public Settings() : base(452, 14) { Topmost = false; Fill(); MouseLeftButtonDown += delegate { try { DragMove(); } catch (InvalidOperationException) { } }; PreviewKeyDown += Pressed; }
    static TextBlock Say(string s, double left = 7) { return new TextBlock { Text = s, FontSize = 11.5, TextWrapping = TextWrapping.Wrap, Foreground = Look.Soft, Margin = new Thickness(left, 0, 4, 2) }; }
    StackPanel all;
    /// 一段：左邊是名字，右邊是選項
    void Part(string name, params UIElement[] l) {
        var g = new Grid { Margin = new Thickness(0, 0, 0, 7) }; g.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(126) }); g.ColumnDefinitions.Add(new ColumnDefinition());
        g.Children.Add(new TextBlock { Text = name, Foreground = Look.Soft, TextWrapping = TextWrapping.Wrap, TextAlignment = TextAlignment.Right, Margin = new Thickness(0, 6, 9, 0) }); var r = new StackPanel(); Grid.SetColumn(r, 1); foreach (var e in l) r.Children.Add(e); g.Children.Add(r); all.Children.Add(g);
    }
    void Fill() {
        double was = scroll == null ? 0 : scroll.VerticalOffset; Rows.Children.Clear(); all = new StackPanel(); scroll = new ScrollViewer { Content = all, MaxHeight = SystemParameters.WorkArea.Height - 150, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Focusable = false };
        var x = new Tool("close", T("close"), Away) { Opacity = 1, Width = 26, Height = 24, HorizontalAlignment = HorizontalAlignment.Right, Margin = new Thickness(0, 2, 3, 0) }; x.Tint(Look.Soft); Add(x);
        var top = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, -12, 0, 12) }; using (var s = typeof(App).Assembly.GetManifestResourceStream("icon.ico")) if (s != null) top.Children.Add(new Image { Source = new IconBitmapDecoder(s, BitmapCreateOptions.None, BitmapCacheOption.OnLoad).Frames.OrderByDescending(f => f.PixelWidth).First(), Width = 56, Height = 56, Margin = new Thickness(0, 0, 12, 0) });
        var name = new StackPanel { VerticalAlignment = VerticalAlignment.Center }; name.Children.Add(new TextBlock { Text = "Stickitty", FontSize = 17, FontWeight = FontWeights.SemiBold, Foreground = Look.Ink }); name.Children.Add(new TextBlock { Text = T("version", Entry.Version), FontSize = 11.5, Foreground = Look.Soft }); top.Children.Add(name); Add(top); Line(); all.Margin = new Thickness(4, 8, 6, 2); Add(scroll);
        Part(T("startup"), new Row(T("login"), "", () => { try { Login = !Login; } catch { } Fill(); }, Login), Say(T("loginSay"), 29));
        var two = new System.Windows.Controls.Primitives.UniformGrid { Rows = 1 }; foreach (bool p in new[] { false, true }) { bool q = p; two.Children.Add(new Row(p ? T("panel") : T("menu"), "", () => { Prefs.Set("panel", q ? "1" : ""); Fill(); }, Prefs.Panel == p)); } Part(T("icon.win"), two);
        string on = Prefs.Get("cat", ""); Part(T("newCat"), Options.Cats(on, c => { Prefs.Set("cat", c.Id); Fill(); }), new Row(T("eachTime"), "", () => { Prefs.Set("cat", ""); Fill(); }, on == ""));
        var cat = on == "" ? Prefs.Face : Cat.Of(on); var words = new List<UIElement>(); if (Faces.Here.Count > 1) words.Add(Options.FaceRow(Prefs.Get("font", ""), cat.Collar, id => { Prefs.Set("font", id); foreach (var s in Sheet.All) s.Type_(id); Fill(); }, true));
        words.Add(Options.SizeRow("", Prefs.Size, cat, z => { Prefs.Size = z; foreach (var s in Sheet.All) s.Type_(z); Fill(); })); words.Add(Say(T("wordsSay"))); Part(T("words"), words.ToArray());
        bool snap = Prefs.Get("lineUp", "1") == "1"; Part(T("heads"), new Row(T("snap"), "", () => { Prefs.Set("lineUp", snap ? "" : "1"); Fill(); }, snap), Say(T("snapSay", "Shift"), 29), new TextBlock { Text = T("lineUpAs"), Foreground = Look.Ink, Margin = new Thickness(7, 6, 0, 1) }, Options.Ways(cat, Fill));
        var keys = new List<UIElement>(); foreach (string n in Keys.Names) { string k = n, l = Keys.Label(n); keys.Add(new Row(n == "new" ? T("new") : n == "hide" ? T("hideShow") : T("lineUpBack"), asking == n ? T("press") : l == "" ? T("none") : l, () => { asking = k; App.Keys.Off(); Fill(); })); if (App.Keys.Taken(n)) keys.Add(new TextBlock { Text = T("taken.win"), FontSize = 11.5, Foreground = Shape.Fill("#FFD9730D"), Margin = new Thickness(10, 0, 0, 2) }); } keys.Add(Say(T("keysSay"), 10)); Part(T("keys"), keys.ToArray());
        // 語言：平常跟著系統，點一下才展開
        int at = Array.IndexOf(Words.Codes, Prefs.Get("lang", "")); var tongue = new List<UIElement> { new Row(at < 0 ? "System" : Words.Names[at], "", () => { more = !more; Fill(); }) }; if (more) foreach (int k in new[] { -1, 2, 0, 1, 3 }) { tongue.Add(new Row(k < 0 ? "System" : Words.Names[k], "", () => { more = false; Prefs.Set("lang", k < 0 ? "" : Words.Codes[k]); Words.Refresh(); FontFamily = Words.Font; foreach (var s in Sheet.All) s.Speak(); Fill(); }, k == at) { Margin = new Thickness(10, 0, 0, 0) }); } Part("Language", tongue.ToArray());
        scroll.ScrollToVerticalOffset(was);
    }
    void Pressed(object o, KeyEventArgs e) {
        if (asking == null) return; var k = e.Key == Key.System ? e.SystemKey : e.Key == Key.ImeProcessed ? e.ImeProcessedKey : e.Key; e.Handled = true; if (new[] { Key.LeftCtrl, Key.RightCtrl, Key.LeftAlt, Key.RightAlt, Key.LeftShift, Key.RightShift, Key.LWin, Key.RWin }.Contains(k)) return; var m = Keyboard.Modifiers;
        if (k == Key.Escape) { asking = null; App.Keys.Reload(); } else if (k == Key.Back && m == 0) { App.Keys.Set(asking, 0, Key.None); asking = null; } else if ((m & (ModifierKeys.Control | ModifierKeys.Alt)) != 0 || k >= Key.F1 && k <= Key.F12) { App.Keys.Set(asking, m, k); asking = null; } else return; Fill();
    }
}
