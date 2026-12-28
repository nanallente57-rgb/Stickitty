using System;
using static Words;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;

/// 測試版才有：自己操作自己。STEP=1 做一輪並存檔，STEP=2 重開後核對，STEP=show 把各種樣子存成圖
static class SelfTest {
    static int bad, n; static readonly string Out = Environment.GetEnvironmentVariable("STICKITTY_OUT") ?? "."; static void Say(string s) { File.AppendAllText(Path.Combine(Out, "out.txt"), s + "\n"); }
    static void Ok(string s, bool b, string more = "") { n++; if (!b) bad++; Say((b ? "✓ " : "✗ ") + s + (b ? "" : "　" + more)); }
    static void Same(string s, string a, string b) { Ok(s, a == b, "要 [" + b.Replace("\n", "|") + "] 得 [" + a.Replace("\n", "|") + "]"); }
    static async Task Wait(int ms = 0) { if (ms > 0) await Task.Delay(ms); await Application.Current.Dispatcher.InvokeAsync(() => { }, System.Windows.Threading.DispatcherPriority.ApplicationIdle); }
    /// 像系統那樣把字送進正在用的格子
    static void Type(string s) { TextCompositionManager.StartComposition(new TextComposition(InputManager.Current, Keyboard.FocusedElement as IInputElement, s)); }
    static void Tap(Page p, Key k) { var e = new KeyEventArgs(Keyboard.PrimaryDevice, PresentationSource.FromVisual(p), Environment.TickCount, k) { RoutedEvent = Keyboard.PreviewKeyDownEvent }; p.RaiseEvent(e); if (!e.Handled) p.RaiseEvent(new KeyEventArgs(Keyboard.PrimaryDevice, PresentationSource.FromVisual(p), Environment.TickCount, k) { RoutedEvent = Keyboard.KeyDownEvent }); }
    static void Shot(string f, Window w, double k = 2) {
        w.UpdateLayout(); var c = (FrameworkElement)w.Content; double x = w.ActualWidth, y = w.ActualHeight; var b = new RenderTargetBitmap((int)(x * k), (int)(y * k), 96 * k, 96 * k, PixelFormats.Pbgra32); var v = new DrawingVisual();
        using (var dc = v.RenderOpen()) { dc.DrawRectangle(new LinearGradientBrush(Color.FromRgb(120, 160, 190), Color.FromRgb(224, 205, 178), 45), null, new Rect(0, 0, x, y)); if (w.Background != Brushes.Transparent) dc.DrawRectangle(w.Background, null, new Rect(0, 0, x, y)); } b.Render(v); b.Render(c); var e = new PngBitmapEncoder(); e.Frames.Add(BitmapFrame.Create(b)); using (var s = File.Create(Path.Combine(Out, f + ".png"))) e.Save(s);
    }
    public static async void Go() {
        try { await Wait(500); string s = Environment.GetEnvironmentVariable("STEP"); if (s == "1") await One(); else if (s == "2") await Two(); else if (s == "heavy") await Heavy(); else await Show(); } catch (Exception e) { bad++; Say("✗ 出錯：" + e); }
        Say((n - bad) + "/" + n + " 通過"); App.Quit();
    }
    /// 故意在打開時出錯，看說不說得出原因。Early＝視窗都還沒有，Late＝正要放出便簽
    public static void Break(string when) { if (Environment.GetEnvironmentVariable("STEP") == "broken" + when) throw new InvalidOperationException("故意的 " + Environment.GetFolderPath(Environment.SpecialFolder.UserProfile)); }
    public static void Heard(string s) { Ok("打不開時說得出原因", s.Contains("InvalidOperationException: 故意的") && s.Contains("Ctrl+C"), s); Ok("原因裡沒有使用者的資料夾", s.Contains("%USERPROFILE%") && !s.Contains(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile)), s); Say((n - bad) + "/" + n + " 通過"); }
    static void Clear() { foreach (var x in Sheet.All.ToList()) x.Discard(); Toast.Hide_(); foreach (var x in Store.Notes.ToList()) Store.Erase(x); }
    static Rect Box(Sheet s) { return new Rect(s.Left, s.Top, s.Width, s.Height); }

    static async Task One() {
        Ok("第一次打開有一張說明", Store.Shown.Count == 1 && Store.Shown[0].Text == T("hello") && T("hello").Contains("☐")); Clear(); var a = Sheet.Fresh(); var p = a.Page; await Wait(300); Ok("新增後馬上可以打字", a.IsActive && p.IsKeyboardFocusWithin, a.IsActive + " " + p.IsKeyboardFocusWithin);
        Type("這週"); await Wait(); Same("打字", p.Text, "這週"); Tap(p, Key.Enter); await Wait(); p.Press(Key.L, ModifierKeys.Control | ModifierKeys.Shift); await Wait(); Same("Ctrl+Shift+L 變待辦", p.Text, "這週\n☐");
        Type("回信給阿姨"); await Wait(); Same("待辦裡打字", p.Text, "這週\n☐回信給阿姨"); Tap(p, Key.Enter); await Wait(); Type("買咖啡豆"); await Wait(); Tap(p, Key.Enter); await Wait(); Same("Enter 接下一項", p.Text, "這週\n☐回信給阿姨\n☐買咖啡豆\n☐");
        Tap(p, Key.Enter); await Wait(); Same("空的一項再按就離開", p.Text, "這週\n☐回信給阿姨\n☐買咖啡豆\n"); Type("普通的字"); await Wait(100);
        var r = p.Rings(); Ok("圓圈對齊那一行", r.Count == 2 && r[0].Key == 3 && Math.Abs(r[1].Value.Top - r[0].Value.Top - Page.Row) < .6 && r[0].Value.X == Page.Left_ && Math.Abs(p.Document.Blocks.FirstBlock.ContentStart.GetCharacterRect(System.Windows.Documents.LogicalDirection.Forward).X - Page.Left_) < 1 && Math.Abs(r[0].Value.Top + 7.5 - (Page.Top_ + Page.Row * 1.5)) < 5, string.Join(" ", r.Select(x => x.Key + ":" + x.Value)));
        p.Tick(r[0].Key); await Wait(); Same("打勾", p.Text, "這週\n☑回信給阿姨\n☐買咖啡豆\n普通的字"); Func<int, bool> struck = i => p.Document.Blocks.OfType<System.Windows.Documents.Paragraph>().ElementAt(i).Inlines.OfType<System.Windows.Documents.Run>().All(x => x.TextDecorations != null && x.TextDecorations.Count == 1); Ok("做完的畫掉", struck(1) && !struck(2) && !struck(0)); const string all = "這週\n☑回信給阿姨\n☐買咖啡豆\n普通的字"; p.Press(Key.Z, ModifierKeys.Control); await Wait(); Same("Ctrl+Z 復原打勾", p.Text, all.Replace("☑", "☐")); p.Press(Key.Y, ModifierKeys.Control); await Wait(); Same("Ctrl+Y 重做", p.Text, all);
        for (int i = 0; i < 30; i++) p.Press(Key.Z, ModifierKeys.Control); await Wait(); Same("一路復原到空的", p.Text, ""); for (int i = 0; i < 30; i++) p.Press(Key.Z, ModifierKeys.Control | ModifierKeys.Shift); await Wait(); Same("一路重做回來", p.Text, all);
        p.Select(4, 0); Ok("游標位置對得上", p.At == 4, p.At + ""); Tap(p, Key.Back); await Wait(); Same("退格拿掉圓圈", p.Text, "這週\n回信給阿姨\n☐買咖啡豆\n普通的字"); p.Press(Key.Z, ModifierKeys.Control); await Wait(); Same("復原退格", p.Text, all);
        p.Select(5, 8); Type("寄"); await Wait(); Same("選了兩行直接打字", p.Text, "這週\n☑回寄啡豆\n普通的字"); p.Press(Key.Z, ModifierKeys.Control); await Wait(); Same("復原兩行", p.Text, all);
        p.Select(all.Length, 0); Type("快"); Type("手"); Tap(p, Key.Space); Type("打"); Tap(p, Key.Enter); Type("字"); Same("打很快再按 Enter 順序不亂", p.Text, all + "快手 打\n字"); p.Press(Key.Z, ModifierKeys.Control); p.Press(Key.Z, ModifierKeys.Control); p.Press(Key.Z, ModifierKeys.Control); await Wait(); Same("連著打的一次復原", p.Text, all);
        p.Select(all.Length, 0); p.Insert("\r\n- [ ] 貼一\r\n- [x] 貼二"); await Wait(); Same("貼上 Markdown 待辦", p.Text, all + "\n☐貼一\n☑貼二"); p.Select(2, 0); Type("！"); await Wait(); Same("標題後面補字", p.Text, all.Replace("這週", "這週！") + "\n☐貼一\n☑貼二");
        // 收起、打開
        a.Left = 200; a.Top = 150; a.Keep(); var g = Box(a); a.Fold(); Ok("收成貓頭，位置不動", a.Note.Folded && a.Left == g.Left && a.Top == g.Top && a.Width == Shape.HeadW + 36, Box(a) + ""); a.Fold(); Ok("再打開大小位置一樣", Box(a) == g, g + " → " + Box(a));
        var v = Native.Area(new Point(a.Left, a.Top)); a.Fold(); a.Left = v.Right - 70; a.Top = v.Bottom - 70; a.Keep(); var h = Box(a); a.Fold(); Ok("在角落打開不會跑出螢幕", a.Left + a.Width - 18 <= v.Right && a.Top + a.Height - 18 <= v.Bottom, Box(a) + " " + v); a.Fold(); Ok("沒搬動就收回原位", Box(a) == h, h + " → " + Box(a)); a.Fold(); a.Left = 200; a.Top = 150; a.Keep();
        a.Hover(true); Func<bool> tools = () => ((System.Windows.Controls.Canvas)a.Content).Children.OfType<Tool>().All(t => t.IsHitTestVisible && t.IsVisible); Ok("滑過去按鈕出來", tools()); a.Fold(); a.Fold(); Ok("收合後先收起按鈕", !tools()); a.RaiseEvent(new MouseEventArgs(Mouse.PrimaryDevice, Environment.TickCount) { RoutedEvent = Mouse.MouseMoveEvent }); Ok("滑鼠一動按鈕就回來", tools()); a.Hover(false);
        a.Wear(Cat.Of("siamese")); a.Paper("fur", true); a.Fade(.6); a.ToggleTop(); Ok("透明度、不浮在上面", a.Opacity == .6 && !a.Topmost); double got = 0; var paws = new Paws(1, Brushes.Black, x => got = x); paws.Set(8); Ok("透明度腳印", got == .65 && paws.Steps == 8, got + ""); paws.Set(-3); Ok("最少留一個腳印", got == .3 && paws.Steps == 1, got + "");
        await Tongues();
        a.Width = 300 + 36; a.Height = 260 + 36; a.Keep();
        var b = Sheet.Fresh(); await Wait(100); var c = Sheet.Fresh(); await Wait(100); Ok("新的不會蓋在一起", b.Left != c.Left); Ok("新的跟著上次的紙、換一隻貓", b.Note.Fur && b.Note.Lines && b.Note.CatId != c.Note.CatId); Ok("第三張拿到鍵盤", c.Page.IsKeyboardFocusWithin); Type("要丟的"); await Wait(); Same("打在第三張", c.Page.Text, "要丟的"); Ok("沒打到別張", b.Page.Text == "");
        c.Discard(); Ok("刪掉後在最近刪除", Store.Bin.Count == 1 && Sheet.All.Count == 2 && Toast.Now != null); Sheet.Rescue(Store.Bin[0]); await Wait(); Ok("救得回來", Store.Bin.Count == 0 && Sheet.All.Count == 3 && Sheet.All[2].Page.Text == "要丟的"); Sheet.All[2].Discard();
        var e = Sheet.Fresh(); e.Discard(); Ok("空白的直接丟", Store.Bin.Count == 1); b.Write(); await Wait(); Type("第二張"); await Wait(); Tap(b.Page, Key.Enter); Type("第二行"); await Wait(); b.Left = 520; b.Top = 260; b.Keep(); b.Fold(); Sheet.HideAll(true); Ok("全部隱藏", Sheet.All.All(x => !x.IsVisible)); Sheet.HideAll(false); Ok("全部顯示", Sheet.All.All(x => x.IsVisible));
        await Clean(); a.Write(); p.Select(3, 0); Type("～"); await Wait();   // 不等存檔就結束
    }
    static bool There(string s) { return File.Exists(Path.Combine(Store.Folder, s)); }
    /// Stickitty 自己的整個資料夾裡，哪些檔案還有這段字
    static string Holding(string w) { return string.Join(",", Directory.GetFiles(Store.Home, "*", SearchOption.AllDirectories).Where(f => File.ReadAllText(f).Contains(w)).Select(Path.GetFileName)); }
    static Note Thrown(double days, string t) { return new Note { Text = t, Gone = DateTime.UtcNow.AddDays(-days) }; }
    static void Leave(Note n, string id, string f) { n.Id = id; File.WriteAllText(Path.Combine(Store.Folder, f), n.Json()); }
    static async Task Clean() {
        var s = Sheet.Fresh(); await Wait(100); var n = s.Note; string w = "找不到我" + new Random().Next(100000, 999999); Type(w); await Wait(700); Ok("寫的字只在自己那個檔案裡", Holding(w) == n.Id + ".json", Holding(w));
        s.Discard(); Toast.Hide_(); Ok("最近刪除的還留著", Holding(w) == n.Id + ".json", Holding(w)); Store.Erase(n); Store.Flush(); await Wait(500); Ok("永久刪除後哪裡都找不到那段字", Holding(w) == "", Holding(w));
        Ok("每小時看一次", Store.Hourly.IsEnabled && Store.Hourly.Interval == TimeSpan.FromHours(1)); var old = Thrown(30.1, "過期的"); var fresh = Thrown(29.9, "還沒過期的"); Store.Add(old); Store.Add(fresh); bool put = There(old.Id + ".json"); Store.Hourly.Interval = TimeSpan.FromMilliseconds(100); await Wait(500); Store.Hourly.Interval = TimeSpan.FromHours(1);
        Ok("一直開著也會清掉滿 30 天的", put && !There(old.Id + ".json") && !Store.Notes.Contains(old)); Ok("沒滿 30 天的不動", There(fresh.Id + ".json") && Store.Notes.Contains(fresh)); Store.Erase(fresh);
        var late = Thrown(30.1, "選單開著時過期"); Store.Add(late); App.TrayMenu(); Ok("打開選單前也會清", !Store.Notes.Contains(late)); Sheet.Rescue(late); await Wait(); Ok("剛好過期時按救回來，還是救得回來", There(late.Id + ".json") && late.Gone == null); Sheet.All.First(x => x.Note == late).Discard(); Toast.Hide_(); Store.Erase(late);
        Leave(Thrown(31, "重開前就過期"), "t-old", "t-old.json"); Leave(Thrown(2, "剛刪的"), "t-new", "t-new.json"); Leave(Thrown(2, "寫到一半"), "t-new", "t-new.json.tmp"); Leave(Thrown(2, "只剩這份"), "t-only", "t-only.json.tmp"); File.WriteAllText(Path.Combine(Store.Folder, "t-bad.json.tmp"), "{\"id\":\"t-bad");
    }
    /// 做很多事，看會不會有哪裡一直變大：便簽的資料夾、暫存資料夾、使用者的程式資料
    static string Size() {
        long n = 0, b = 0; foreach (string d in new[] { Store.Home, Path.GetTempPath(), Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData) }.Distinct()) if (Directory.Exists(d)) try { foreach (string f in Directory.GetFiles(d, "*", SearchOption.AllDirectories)) { n++; b += new FileInfo(f).Length; } } catch { }
        return n + " " + b;
    }
    static async Task Heavy() {
        Clear(); var marks = new List<string>();
        for (int r = 0; r < 4; r++) {
            var a = new Note(); Store.Add(a); var s = Sheet.Show_(a); await Wait(50);
            for (int i = 0; i < 1500; i++) { a.Text += i % 40 == 39 ? "\n" : "貓"; Store.Save(a); if (i % 100 == 0) await Wait(); }
            foreach (var c in Cat.All) { s.Wear(c); s.Fade(.5); } s.Discard(); Toast.Hide_(); Store.Erase(a);
            for (int i = 0; i < 60; i++) { var n = new Note { Text = "第 " + i + " 張\n☐做這個" }; Store.Add(n); var t = Sheet.Show_(n); t.Fold(); t.Fold(); t.Discard(); Toast.Hide_(); App.TrayMenu(); Prefs.Set("panel", i % 2 == 0 ? "1" : ""); Store.Erase(n); if (i % 10 == 0) await Wait(); }
            Prefs.Set("panel", ""); await Wait(600); marks.Add(Size());
        }
        Say("每輪存檔約 1620 次、開關便簽 61 張之後（檔案數 位元組）：" + string.Join("；", marks)); var x = marks[0].Split(' ').Select(long.Parse).ToArray(); var y = marks[3].Split(' ').Select(long.Parse).ToArray(); Ok("檔案數沒有變多", y[0] <= x[0]); Ok("大小沒有一直長", y[1] <= x[1] + 256);
    }
    static void Cleaned() {
        Ok("重開時清掉滿 30 天的", !There("t-old.json")); Ok("沒滿的還在，內容是原本那份", Store.Bin.Any(x => x.Id == "t-new" && x.Text == "剛刪的")); Ok("只剩一份的救回來", There("t-only.json") && Store.Bin.Any(x => x.Id == "t-only"));
        var l = Directory.GetFiles(Store.Folder).Select(Path.GetFileName).Where(x => !x.EndsWith(".json")).ToList(); Ok("沒有留下寫到一半的檔案", l.Count == 0, string.Join(",", l)); foreach (var x in Store.Bin.Where(x => x.Id.StartsWith("t-"))) Store.Erase(x);
    }
    static async Task Tongues() {
        Ok("還有幾件", Left(2, 1) == T("left", 2) && Left(0, 3) == T("allDone") && Left(0, 0) == "" && T("left", 2).Contains("2"));
        Ok("照系統猜語言", string.Join("", new[] { "zh-TW", "zh-Hant-HK", "zh-CN", "zh-Hans-HK", "ja-JP", "en-US", "fr-FR" }.Select(Guess)) == "0011322"); string was = Prefs.Get("lang", ""); var s = Sheet.All[0];
        foreach (var x in new[] { new { C = "en", W = "New Note" }, new { C = "ja", W = "新しいふせん" }, new { C = "zh-Hans", W = "新建便签" }, new { C = "zh-Hant", W = "新增便簽" } }) { Prefs.Set("lang", x.C); Words.Refresh(); s.Speak(); await Wait(); Ok("換成 " + x.C, T("new") == x.W && ((System.Windows.Controls.Canvas)s.Content).Children.OfType<Tool>().Any(t => (string)t.ToolTip == T("fold"))); }
        Prefs.Set("lang", was); Words.Refresh(); s.Speak();
    }
    static async Task Two() {
        Cleaned();
        await Wait(200); Ok("兩張都回來", Sheet.All.Count == 2, Sheet.All.Count + ""); var a = Sheet.All[0]; var b = Sheet.All[1]; Same("內容", a.Page.Text, "這週！～\n☑回信給阿姨\n☐買咖啡豆\n普通的字\n☐貼一\n☑貼二"); Ok("貓、紙、虛線、透明度、層級", a.Note.CatId == "siamese" && a.Note.Fur && a.Note.Lines && a.Opacity == .6 && !a.Topmost);
        Ok("位置和大小", a.Left == 200 && a.Top == 150 && a.Width == 336 && a.Height == 296, Box(a) + ""); Ok("收起來的還是收著", b.Note.Folded && b.Left == 520 && b.Width == Shape.HeadW + 36, Box(b) + ""); Same("收起來的內容", b.Note.Text, "第二張\n第二行"); Ok("最近刪除還在", Store.Bin.Count == 1); b.Fold(); Ok("打開還是原來的大小", b.Width == 286 && b.Height == 254, Box(b) + "");
    }
    static async Task Show() {
        foreach (string l in Codes) {
            Prefs.Set("lang", l); Words.Refresh(); Clear(); Prefs.Set("panel", ""); var m = new Note { CatId = "orange", Lines = true, Text = T("hello"), X = 40, Y = 40, W = 262, H = 222 }; Store.Add(m); Sheet.Show_(m); await Wait(500); Shot(l + "-note", Sheet.All[0]);
            var g = Options.Menu(Sheet.All[0]); g.Open(new Point(300, 60)); await Wait(100); Shot(l + "-menu", g); g.Away(); Prefs.Set("panel", "1"); var k = new Note { Text = T("hello") }; Store.Add(k); Sheet.Show_(k).Discard(); Toast.Hide_(); g = App.TrayMenu(); g.Open(new Point(500, 500), true); await Wait(100); Shot(l + "-panel", g); g.Away(); Settings.Open(); await Wait(100); var w = Application.Current.Windows.OfType<Settings>().First(); Shot(l + "-settings", w); w.Away(); await Wait();
        }
        Prefs.Set("lang", "zh-Hant"); Words.Refresh(); Prefs.Set("panel", "");
        Clear(); const string list = "這週\n☑訂回家的車票\n☐回信給阿姨\n☐把底片拿去沖\n☐買咖啡豆"; int i = 0;
        foreach (var x in new[] { new { C = "white", L = "card", R = false, T = "週四聚餐\n牆上的畫換一張\n問問看週末誰有空\n想一下要帶什麼點心" }, new { C = "orange", L = "card", R = true, T = list }, new { C = "black", L = "fur", R = true, T = list }, new { C = "grey", L = "fur", R = false, T = list }, new { C = "calico", L = "card", R = true, T = "" }, new { C = "siamese", L = "fur", R = true, T = "一整段比較長的字會自己換行，虛線要對得上每一行，Mixed English 也一樣高。\n☐待辦太長的時候也要換行，而且第二行要對齊上面的字\n☑做完的也一樣，長的時候每一行都要畫掉才對喔" } }) {
            var m = new Note { CatId = x.C, Look = x.L, Lines = x.R, Text = x.T, X = 40 + i % 3 * 270, Y = 40 + i / 3 * 240 }; Store.Add(m); Sheet.Show_(m); i++; }
        await Wait(700); Sheet.All[1].Hover(true); await Wait(400); for (i = 0; i < 6; i++) Shot("n" + (i + 1), Sheet.All[i]); Sheet.All[1].Hover(false); foreach (int k in new[] { 1, 2, 5 }) Sheet.All[k].Fold(); await Wait(900); foreach (int k in new[] { 1, 2, 5 }) Shot("f" + k, Sheet.All[k], 3);
        var f = Options.Menu(Sheet.All[0]); f.Open(new Point(300, 60)); await Wait(200); Shot("menu-note", f); f.Away(); Sheet.All[3].Fade(.55); f = Options.Menu(Sheet.All[3]); f.Open(new Point(300, 60)); await Wait(200); Shot("menu-note2", f); f.Away(); Sheet.All[3].Discard(); await Wait(150); Shot("toast", Toast.Now); f = App.TrayMenu(); f.Open(new Point(500, 500), true); await Wait(200); Shot("menu-tray", f); f.Away(); Prefs.Set("panel", "1"); f = App.TrayMenu(); f.Open(new Point(500, 500), true); await Wait(200); ((System.Windows.Controls.Primitives.ButtonBase)f.Kids[4]).RaiseEvent(new RoutedEventArgs(System.Windows.Controls.Primitives.ButtonBase.ClickEvent)); await Wait(100); Shot("panel-tray", f); f.Away(); Settings.Open(); await Wait(200); Shot("settings", Application.Current.Windows.OfType<Settings>().First()); Bubble.Show_("週四聚餐・還有 4 件", Sheet.All[1]); await Wait(150); Shot("bubble", Application.Current.Windows.OfType<Flyout>().Last());
    }
}
