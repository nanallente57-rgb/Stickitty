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
        var r = p.Rings(); Ok("圓圈對齊那一行", r.Count == 2 && r[0].Key == 3 && Math.Abs(r[1].Value.Top - r[0].Value.Top - p.Row) < .6 && r[0].Value.X == Page.Left_ && Math.Abs(p.Document.Blocks.FirstBlock.ContentStart.GetCharacterRect(System.Windows.Documents.LogicalDirection.Forward).X - Page.Left_) < 1 && Math.Abs(r[0].Value.Top + 7.5 - (Page.Top_ + p.Row * 1.5)) < 5, string.Join(" ", r.Select(x => x.Key + ":" + x.Value)));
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
        // 貓頭按鈕：多一張空白的，依序放在右、下、左；螢幕邊放不下的跳過
        var hid = Sheet.All.Where(x => x != a && x.IsVisible).ToList(); hid.ForEach(x => x.Hide()); a.Top = v.Top + 8 - 18;
        foreach (string want in new[] { "右下左", "下左", "右下" }) {
            a.Left = want == "右下左" ? v.Left + (v.Width - a.Width) / 2 : want == "下左" ? v.Right - a.Width + 18 - 8 : v.Left + 8 - 18; string put = ""; var made = new List<Sheet>(); var f = Box(a); f.Inflate(-18, -18);
            foreach (char _ in want) {
                ((System.Windows.Controls.Canvas)a.Content).Children.OfType<Tool>().First(t => T("another").Equals(t.ToolTip)).RaiseEvent(new MouseButtonEventArgs(Mouse.PrimaryDevice, Environment.TickCount, MouseButton.Left) { RoutedEvent = UIElement.MouseLeftButtonUpEvent }); await Wait(100); var z = Sheet.All.Last(); if (z == a) break; made.Add(z); var q = Box(z); q.Inflate(-18, -18);
                Func<double, double, bool> eq = (m, n) => Math.Abs(m - n) < .1; put += eq(q.Y, f.Y) && eq(q.X, f.Right + 12) ? "右" : eq(q.X, f.X) && eq(q.Y, f.Bottom + 12) ? "下" : eq(q.Y, f.Y) && eq(q.Right, f.X - 12) ? "左" : "(" + q + ")";
            }
            Ok("貓頭按鈕多一張，依序放在" + want, put == want && made.All(z => z.Note.Empty && !z.Note.Folded) && made.Last().Page.IsKeyboardFocusWithin && !a.Note.Folded, put + " " + f + " " + v); made.ForEach(z => z.Discard());
        }
        hid.ForEach(x => x.Show());
        a.Left = 200; a.Top = 150; a.Keep(); a.Write(); await Wait(900);
        a.Wear(Cat.Of("siamese")); a.Paper("fur", true); a.Fade(.6); a.ToggleTop(); Ok("透明度、不浮在上面", a.Opacity == .6 && !a.Topmost); a.Hover(false); var was_ = a.Mood; a.Hover(true); var on_ = a.Mood; a.Hover(false); Ok("滑鼠移上去是這隻貓的表情，移開變回來", was_ == Mood.Plain && on_ == a.Note.Cat.Mood && a.Mood == Mood.Plain && Cat.All.Select(cat_ => cat_.Mood).Distinct().Count() == 6, was_ + " " + on_);
        double got = 0; var pull = new LongCat(1, Cat.Of("orange"), x => got = x); pull.Measure(new Size(150, 31)); pull.Arrange(new Rect(0, 0, 150, 31)); pull.Grab(140); Ok("按著尾巴不拉，長度不變", got == 0 && pull.Value == 1, got + ""); pull.Pull(85); Ok("拉到一半", got == .5, got + ""); pull.Grab(88); pull.Pull(-80); Ok("縮到最短是普通的貓", got == .2 && pull.Value == .2, got + ""); pull.Grab(108); Ok("點遠一點，尾巴過去", got == .7, got + ""); pull.Pull(400); Ok("拉到最長是全部", got == 1, got + "");
        await Tongues();
        a.Width = 300 + 36; a.Height = 260 + 36; a.Keep();
        var b = Sheet.Fresh(); await Wait(100); var c = Sheet.Fresh(); await Wait(100); Ok("新的不會蓋在一起", b.Left != c.Left); Ok("新的跟著上次的紙、換一隻貓", b.Note.Fur && b.Note.Lines && b.Note.CatId != c.Note.CatId); Ok("第三張拿到鍵盤", c.Page.IsKeyboardFocusWithin); Type("要丟的"); await Wait(); Same("打在第三張", c.Page.Text, "要丟的"); Ok("沒打到別張", b.Page.Text == "");
        c.Discard(); Ok("刪掉後在最近刪除", Store.Bin.Count == 1 && Sheet.All.Count == 2 && Toast.Now != null); Sheet.Rescue(Store.Bin[0]); await Wait(); Ok("救得回來", Store.Bin.Count == 0 && Sheet.All.Count == 3 && Sheet.All[2].Page.Text == "要丟的"); Sheet.All[2].Discard();
        var e = Sheet.Fresh(); e.Discard(); Ok("空白的直接丟", Store.Bin.Count == 1); b.Write(); await Wait(); Type("第二張"); await Wait(); Tap(b.Page, Key.Enter); Type("第二行"); await Wait(); b.Left = 520; b.Top = 260; b.Keep(); b.Fold(); Sheet.HideAll(true); Ok("全部隱藏", Sheet.All.All(x => !x.IsVisible)); Sheet.HideAll(false); Ok("全部顯示", Sheet.All.All(x => x.IsVisible));
        await Styles(); await Teams(); await Flicks(); await Pictures(); await Clean(); foreach (int i in new[] { 0, 1 }) Leave(new Note { Text = "一隊 " + i, Folded = true, X = 700, Y = 200, Styles = { new Run_(0, 2, "bold line-blue") }, Font = "doll", Size = 21, Made = DateTime.UtcNow.AddMinutes(1 + i), Line = new Seat { Id = "t-team", At = new Cell(i, 0), X = 700 + 49 * i, Y = 200 } }, "t-line" + i, "t-line" + i + ".json");
        a.Write(); p.Select(3, 0); Type("～"); await Wait();   // 不等存檔就結束
    }
    static string Runs(Sheet s) { return string.Join(";", s.Note.Styles.Select(x => x.At + " " + x.Len + " " + x.Look)); }
    static IEnumerable<System.Windows.Documents.Run> Pieces(Page p) { return p.Document.Blocks.OfType<System.Windows.Documents.Paragraph>().SelectMany(x => x.Inlines.OfType<System.Windows.Documents.Run>()); }
    static async Task Styles() {
        var a = Sheet.Fresh(); var p = a.Page; await Wait(200); const ModifierKeys ctrl = ModifierKeys.Control, both = ModifierKeys.Control | ModifierKeys.Shift; Func<string, Task> type = async t => { Type(t); await Wait(); }; Func<Key, ModifierKeys, Task> key = async (k, m) => { p.Press(k, m); await Wait(); };
        await type("買貓罐頭"); p.Select(1, 1); p.Wear("mark", 1); await Wait(); Same("塗螢光筆", Runs(a), "1 1 mark-yellow"); await key(Key.B, ctrl); Same("Ctrl+B 變粗", Runs(a), "1 1 bold mark-yellow"); Ok("字真的變粗", Pieces(p).Count() == 3 && Pieces(p).ElementAt(1).FontWeight == FontWeights.Black && Pieces(p).First().FontWeight == FontWeights.SemiBold, Pieces(p).Count() + "");
        await key(Key.Z, ctrl); Same("復原粗體", Runs(a), "1 1 mark-yellow"); await key(Key.Z, ctrl); Same("再復原螢光筆，字還在", p.Text + Runs(a), "買貓罐頭"); await key(Key.Y, ctrl); await key(Key.Y, ctrl); Same("重做回來", Runs(a), "1 1 bold mark-yellow");
        p.Select(0, 4); await key(Key.B, ctrl); Same("有粗有不粗，先全部變粗", Runs(a), "0 1 bold;1 1 bold mark-yellow;2 2 bold"); await key(Key.B, ctrl); Same("再按一次全部不粗", Runs(a), "1 1 mark-yellow");
        p.Select(1, 1); p.Wear("mark", 1); await Wait(); Same("同一枝再塗一次就擦掉", Runs(a), ""); p.Wear("mark", 3); p.Wear("under", 2); await Wait(); Same("換顏色、加底線", Runs(a), "1 1 mark-green line-orange"); await key(Key.U, ctrl); Same("Ctrl+U 拿掉底線", Runs(a), "1 1 mark-green");
        p.Select(2, 0); await type("咪"); Same("接著打是同一種樣子", p.Text + Runs(a), "買貓咪罐頭1 2 mark-green"); p.Select(5, 0); await type("！"); Same("別的地方不受影響", Runs(a), "1 2 mark-green");
        await key(Key.L, both); Same("變待辦，樣子跟著字走", p.Text + Runs(a), "☐買貓咪罐頭！2 2 mark-green"); await key(Key.Z, ctrl); Same("復原待辦，樣子也對", p.Text + Runs(a), "買貓咪罐頭！1 2 mark-green");
        p.Select(0, 3); p.Insert(""); await Wait(); Same("刪掉一段", p.Text + Runs(a), "罐頭！"); await key(Key.Z, ctrl); Same("復原刪除，樣子也回來", p.Text + Runs(a), "買貓咪罐頭！1 2 mark-green");
        p.Select(6, 0); await key(Key.I, ctrl); await type("斜"); Same("沒選字：從下一個字開始", Runs(a), "1 2 mark-green;6 1 italic"); Ok("字真的變斜", Pieces(p).Last().FontStyle == FontStyles.Italic); Tap(p, Key.Enter); await type("下一行"); Same("換行就回到平常", Runs(a), "1 2 mark-green;6 1 italic"); await key(Key.H, both); await type("藍"); Same("快速鍵用上次的顏色", Runs(a), "1 2 mark-green;6 1 italic;11 1 mark-green");
        // 系統自己放進來的字（輸入法選好的字走這條）
        p.Wear("bold"); p.CaretPosition.InsertTextInRun("粗"); p.Select(13, 0); await Wait(); Same("系統放進來的字也照樣子", p.Text + Runs(a), "買貓咪罐頭！斜\n下一行藍粗1 2 mark-green;6 1 italic;11 1 mark-green;12 1 bold mark-green"); Ok("那個字真的變粗", Pieces(p).Last().FontWeight == FontWeights.Bold && Pieces(p).Last().Text == "粗", Pieces(p).Last().Text); Ok("換好之後游標還在後面", p.At == 13 && p.Length_ == 0, p.At + "");
        await key(Key.Z, ctrl); Same("復原系統放的字，連著打的一起", p.Text, "買貓咪罐頭！斜\n"); await key(Key.Y, ctrl); Same("重做也對", p.Text + Runs(a), "買貓咪罐頭！斜\n下一行藍粗1 2 mark-green;6 1 italic;11 1 mark-green;12 1 bold mark-green"); Same("存檔照樣讀得回來", Runs(a), string.Join(";", Note.From(a.Note.Json()).Styles.Select(x => x.At + " " + x.Len + " " + x.Look)));
        p.Select(1, 2); await Wait(); var box = p.Boxes(1, 2); Ok("塗的地方對得上字", box.Count == 1 && Math.Abs(box[0].Left - Page.Left_ - 16) < 5 && box[0].Width > 20 && box[0].Width < 44, string.Join(" ", box));
        // 選字後跳出來的筆
        p.RaiseEvent(new MouseButtonEventArgs(Mouse.PrimaryDevice, Environment.TickCount, MouseButton.Left) { RoutedEvent = UIElement.PreviewMouseLeftButtonUpEvent }); await Wait(100); Ok("用滑鼠選好字，筆就出來", Pens.Now != null && Pens.Now.IsOpen && Pens.Nibs.Count == 11); Ok("鍵盤還在便簽", a.IsActive && p.IsKeyboardFocusWithin);
        if (Pens.Now != null) { Ok("現在的樣子有標出來", Pens.Nibs[5].On && !Pens.Nibs[4].On); Pens.Nibs[8].RaiseEvent(new RoutedEventArgs(System.Windows.Controls.Primitives.ButtonBase.ClickEvent)); await Wait(); Ok("點一枝就畫上", Runs(a).StartsWith("1 2 mark-green line-orange") && Pens.Nibs[8].On, Runs(a)); Ok("畫完還選著，筆還在", Pens.Now != null && p.Length_ == 2); p.Select(3, 0); await Wait(); Ok("不選了就收掉", Pens.Now == null); }
        // 大小、字體
        await key(Key.OemPlus, ctrl); Ok("Ctrl+加號放大", a.Note.Size == 16 && p.Row == 29 && Pieces(p).Last().FontSize == 16, a.Note.Size + " " + Pieces(p).Last().FontSize); await key(Key.OemMinus, ctrl); await key(Key.OemMinus, ctrl); Ok("Ctrl+減號縮小", a.Note.Size == 12); await key(Key.D0, ctrl); Ok("Ctrl+0 回到原本", a.Note.Size == 14 && p.Row == 26);
        foreach (string f in Faces.Here) a.Type_(f); await Wait(); Ok("換字體不動樣子", a.Note.Font == Faces.Here.Last() && p.FontFamily == Faces.Of(a.Note.Font) && Runs(a).StartsWith("1 2 mark-green line-orange"), a.Note.Font); Say("   這台電腦、這個語言有的字體：" + string.Join("、", Faces.Here.Select(Faces.Name)));
        // 附在程式裡的字體：每種語言該有的都要有，而且真的有那些字
        string was = Prefs.Get("lang", ""); var want = new[] { new[] { "zh-Hant", "round 貓ㄅ龜，", "pencil 貓ㄅ龜，" }, new[] { "zh-Hans", "doll 猫龟，" }, new[] { "en", "round Cat" }, new[] { "ja", "round 猫ねコ", "pencil 猫ねコ" } };
        foreach (var w in want) {
            Prefs.Set("lang", w[0]); Words.Refresh(); foreach (string x in w.Skip(1)) { var q = x.Split(' '); GlyphTypeface g; bool got = Faces.Here.Contains(q[0]) && new Typeface(Faces.Of(q[0]), FontStyles.Normal, FontWeights.Normal, FontStretches.Normal).TryGetGlyphTypeface(out g) && q[1].All(c => g.CharacterToGlyphMap.ContainsKey(c)); Ok(w[0] + " 有「" + q[0] + "」這種字體", got); }
            if (w[0].StartsWith("zh")) Ok(w[0] + " 只列得出不缺字的", Faces.Here.Count == w.Length, string.Join(" ", Faces.Here));
        }
        Prefs.Set("lang", was); Words.Refresh();
        a.Discard(); Store.Erase(a.Note); Toast.Hide_();
    }
    /// 由上而下、由左而右：是哪幾隻、在哪一格
    static string Say(Team q) { return q == null ? "-" : string.Join(" ", Rules.Order(q.Cells).Select(i => q.Cats[i].Note.Text.Last() + "@" + q.Cells[i].C + "," + q.Cells[i].R)); }
    static bool At(Sheet s, double x, double y) { return Math.Abs(s.Where.X - x) < 1.1 && Math.Abs(s.Where.Y - y) < 1.1; }
    static async Task Drag(Sheet s, double x, double y, bool alone = false) { var a = s.Where; var c = new Carry(s, alone); for (int i = 1; i <= 8; i++) { c.To((x - a.X) * i / 8, (y - a.Y) * i / 8); await Wait(5); } await Wait(100); c.Done(); await Wait(600); }
    static string Places() { return string.Join(" ", Sheet.All.Select(s => Math.Round(s.Where.X) + "," + Math.Round(s.Where.Y) + (s.Note.Folded ? "收" : "開"))); }
    static string Form() { var q = Team.All.FirstOrDefault(); return Team.All.Count + (q == null ? "" : " " + string.Join(" ", Rules.Order(q.Cells).Select(i => q.Cells[i].C + "," + q.Cells[i].R))); }
    static async Task Teams() {
        var v = Native.Area(new Point()); double ox = v.Left + 60, oy = v.Top + 60, dx = Rules.Across, dy = Rules.Down; var had = Sheet.All.Select(s => new { s, p = s.Where, f = s.Note.Folded }).ToList(); var c = new List<Sheet>();
        for (int i = 0; i < 4; i++) { var n = new Note { CatId = Cat.All[i].Id, Text = "隊 " + i, Folded = true, X = ox + i * 150, Y = oy, Made = DateTime.UtcNow.AddSeconds(i) }; Store.Add(n); c.Add(Sheet.Show_(n)); } await Wait(100);
        await Drag(c[1], ox + dx + 9, oy - 7); Ok("拖到旁邊就吸過去", Say(c[0].Team) == "0@0,0 1@1,0" && At(c[1], ox + dx, oy), Say(c[0].Team) + " " + c[1].Where); await Drag(c[2], ox + dx - 8, oy + dy + 8); Ok("一排的下面也能靠，變成 L", Say(c[0].Team) == "0@0,0 1@1,0 2@1,1" && At(c[2], ox + dx, oy + dy), Say(c[0].Team));
        await Drag(c[1], ox + dx + 60, oy + 90); Ok("拖一隻，整群一起走", Say(c[0].Team) == "0@0,0 1@1,0 2@1,1" && At(c[0], ox + 60, oy + 90) && At(c[2], ox + 60 + dx, oy + 90 + dy), c[0].Where + ""); Ok("位置有存", Math.Abs(c[2].Note.X - ox - 60 - dx) < 1.1 && c[2].Note.Line.At.Equals(new Cell(1, 1)));
        await Drag(c[0], ox + 66, oy + 94, true); Ok("按 Shift 拖一點點，還是回到位子上", Say(c[0].Team) == "0@0,0 1@1,0 2@1,1" && At(c[0], ox + 60, oy + 90), Say(c[0].Team)); await Drag(c[0], ox + 400, oy + 250, true); Ok("按 Shift 拖走一隻", c[0].Team == null && c[0].Note.Line == null && Say(c[1].Team) == "1@0,0 2@0,1", Say(c[1].Team) + " " + c[1].Where);
        // 兩隻一組靠到兩隻下面：2×2，或往旁邊一格變成 1-2-1
        c[1].Team.Lay("row"); await Wait(600); var p = c[1].Where; await Drag(c[3], ox + 400 + dx, oy + 250); Ok("兩組各兩隻", Say(c[1].Team) == "1@0,0 2@1,0" && Say(c[0].Team) == "0@0,0 3@1,0", Say(c[1].Team) + "｜" + Say(c[0].Team));
        await Drag(c[0], p.X + 7, p.Y + dy - 6); Ok("整組靠到另一組下面，變成 2×2", Say(c[1].Team) == "1@0,0 2@1,0 0@0,1 3@1,1" && c[0].Team == c[1].Team && At(c[3], p.X + dx, p.Y + dy), Say(c[1].Team)); Ok("只剩一群", Team.All.Count == 1);
        await Drag(c[0], p.X + 350, p.Y + 60, true); await Drag(c[3], p.X + 350 + dx, p.Y + 60, true); await Drag(c[3], p.X + dx * 2 + 5, p.Y + dy + 4); Ok("往旁邊一格就是 1-2-1", Say(c[1].Team) == "1@0,0 2@1,0 0@1,1 3@2,1" && At(c[3], p.X + dx * 2, p.Y + dy), Say(c[1].Team));
        var back = Note.From(c[3].Note.Json()).Line; Ok("位子存檔讀得回來", back.At.Equals(new Cell(2, 1)) && back.Id == c[1].Team.Id && back.X == c[3].Note.Line.X); Func<string, string> old = z => { var q = Note.From("{\"id\":\"a\",\"text\":\"\",\"line\":{\"id\":\"b\"," + z + ",\"x\":1,\"y\":2}}").Line; return q == null ? "-" : q.At.C + "," + q.At.R; }; Same("舊的寫法讀得進來", old("\"seat\":2,\"way\":\"row\"") + " " + old("\"seat\":1,\"way\":\"column\"") + " " + old("\"col\":3,\"row\":-1"), "2,0 0,1 3,-1");
        // 擠進中間：別隻慢慢讓開，近的先動；拉走又合起來
        c[1].Team.Lay("row"); await Wait(700); var l = c[1].Team; Ok("排成一排", Say(l) == "1@0,0 2@1,0 0@2,0 3@3,0", Say(l)); var o = c[1].Where;
        {
            var n = new Note { Text = "隊 4", Folded = true, X = o.X, Y = o.Y + 160 }; Store.Add(n); var e = Sheet.Show_(n); await Wait(100); var k = new Carry(e, false); k.To(dx * .5, -157); await Wait(60); double a = c[2].Where.X - o.X - dx, b = c[3].Where.X - o.X - dx * 3; await Wait(700);
            Ok("擠到中間，後面的往右讓", At(c[1], o.X, o.Y) && At(c[2], o.X + dx * 2, o.Y) && At(c[3], o.X + dx * 4, o.Y) && At(e, o.X + dx, o.Y), string.Join(" ", new[] { c[1], c[2], c[0], c[3], e }.Select(s => s.Where))); Ok("是滑過去的，近的先動", Glide.Still || a < dx - 4 && b <= a, a + " " + b);
            k.To(dx * .5, -60); await Wait(700); Ok("拉開就合回去", At(c[2], o.X + dx, o.Y) && At(c[3], o.X + dx * 3, o.Y) && At(e, o.X + dx * .5, o.Y + 100), e.Where + ""); k.To(dx * .5, -157); k.Done(); await Wait(600); Ok("放開就排進去", Say(l) == "1@0,0 4@1,0 2@2,0 0@3,0 3@4,0", Say(l)); e.Discard(); Store.Erase(n); Toast.Hide_(); await Wait(600); Ok("刪掉一隻，後面的補上", Say(l) == "1@0,0 2@1,0 0@2,0 3@3,0" && At(c[3], o.X + dx * 3, o.Y), Say(l));
        }
        // 靠著的時候打開、收起
        var home = c[2].Where; c[2].Fold(); await Wait(100); Func<Sheet, Rect> area = s => new Rect(s.Where.X, s.Where.Y, s.Width - 36, s.Height - 36); Ok("打開放在旁邊，不蓋到別隻", !c[2].Note.Folded && new[] { c[0], c[1], c[3] }.All(s => !area(s).IntersectsWith(area(c[2]))), area(c[2]) + ""); Ok("位子留著", Say(l) == "1@0,0 2@1,0 0@2,0 3@3,0" && At(c[0], home.X + dx, home.Y));
        c[2].Put(new Point(c[2].Where.X + 90, c[2].Where.Y + 60)); c[2].Keep(); c[2].Fold(); await Wait(600); Ok("搬走再收起來，也回到自己的位子", c[2].Note.Folded && At(c[2], home.X, home.Y) && Math.Abs(c[2].Note.X - home.X) < 1.1, c[2].Where + "");
        l.Lay("column"); await Wait(700); Ok("改成直的", Say(l) == "1@0,0 2@0,1 0@0,2 3@0,3" && At(c[3], l.X, l.Y + dy * 3), Say(l)); var m = Options.Menu(c[0]); m.Open(new Point(300, 60)); await Wait(60); var names = m.Kids.OfType<Row>().Select(System.Windows.Automation.AutomationProperties.GetName).ToList(); m.Away(); Ok("選單有排成一排和離開", names.Contains(T("toRow")) && !names.Contains(T("toColumn")) && names.Contains(T("leaveLine")), string.Join("、", names));
        c[2].Discard(); Toast.Hide_(); await Wait(600); Sheet.Rescue(c[2].Note); c[2] = Sheet.Of(c[2].Note); Ok("救回來的自己一隻", c[2].Team == null && c[2].Note.Line == null && Say(l) == "1@0,0 0@0,1 3@0,2", Say(l)); if (!c[2].Note.Folded) c[2].Fold(); c[2].Put(new Point(c[2].Where.X + 300, c[2].Where.Y)); c[2].Keep();
        c[0].LeaveLine(); await Wait(600); Ok("從選單離開", Say(l) == "1@0,0 3@0,1" && c[0].Team == null, Say(l)); await Drag(c[3], ox + 450, oy + 200, true); Ok("只剩一隻就不算一群", Team.All.Count == 0 && c[1].Team == null && c[1].Note.Line == null, Team.All.Count + "");
        Prefs.Set("lineUp", ""); c[0].Put(new Point(ox, oy)); c[0].Keep(); await Drag(c[1], ox + dx + 3, oy); Ok("設定關掉就不吸", c[1].Team == null && At(c[1], ox + dx + 3, oy)); Prefs.Set("lineUp", "1"); await Drag(c[1], ox + 200, oy + 100);
        // 一鍵收好、放回去
        int many = Sheet.All.Count; Prefs.Set("lineShape", ""); Prefs.Set("lineAt", ""); c[0].Fold(); c[2].Fold(); await Wait(300); string was = Places(); App.Keys.Fire("line"); await Wait(700); Ok("一鍵全部收好，第一次是一列", Form() == "1 " + string.Join(" ", Enumerable.Range(0, many).Select(i => "0," + i)) && Sheet.All.All(s => s.Note.Folded && At(s, s.Team.At(s).X, s.Team.At(s).Y)), Form() + " " + Places()); Func<bool> seen = () => Sheet.All.All(s => v.Contains(new Rect(s.Where.X, s.Where.Y, Shape.HeadW - 1, Shape.HeadH - 1))); Ok("都在螢幕裡", seen(), Places()); Ok("選單變成放回原位", Team.CanPutBack);
        App.Keys.Fire("line"); await Wait(700); Same("再按一次放回去", Places(), was); Ok("也不再是一群", Team.All.Count == 0);
        Team.Tidy(); await Wait(600); c[3].Fold(); await Wait(60); Ok("收好後打開一張，再按是收回去", !Team.CanPutBack); Team.Tidy(); await Wait(600); Ok("又都收好了", c[3].Note.Folded && Team.CanPutBack); Team.Tidy(); await Wait(600); Same("還是放得回最早的樣子", Places(), was);
        Prefs.Set("lineAs", "row"); Team.Tidy(); await Wait(600); Ok("設定選一排", Form() == "1 " + string.Join(" ", Enumerable.Range(0, many).Select(i => i + ",0")), Form()); Team.Tidy(); await Wait(600); Prefs.Set("lineAs", "");
        // 照上次：自己排的樣子記得住
        var at = new[] { new Cell(0, 0), new Cell(1, 0), new Cell(1, 1), new Cell(2, 1) }; Prefs.Set("lineShape", string.Join(";", c.Select((s, i) => s.Note.Id + " " + at[i].C + " " + at[i].R))); Team.Tidy(); await Wait(700); Ok("照上次的樣子，多的接在後面", Team.All.Count == 1 && c[0].Team.Cats.Count == many && c.Select((s, i) => c[0].Team.Cell(s).Equals(at[i])).All(x => x), Form()); Team.Tidy(); await Wait(600);
        for (int i = 0; i < 45; i++) { var n = new Note { Text = "多 " + i, X = 300, Y = 300 }; Store.Add(n); c.Add(Sheet.Show_(n)); } Prefs.Set("lineAs", "column"); Team.Tidy(); await Wait(900); Ok("太多隻就排成好幾列，都在螢幕裡", Team.All.Count == 1 && !Team.All[0].Straight("column") && Sheet.All.Select(s => s.Where + "").Distinct().Count() == Sheet.All.Count && seen(), Form());
        foreach (var s in c) { s.Discard(); Store.Erase(s.Note); } Toast.Hide_(); foreach (var q in Team.All.ToList()) foreach (var s in q.Cats.ToList()) q.Drop(s); await Wait(600); foreach (var x in had) { if (x.s.Note.Folded != x.f) x.s.Fold(); x.s.Put(x.p); x.s.Keep(); } Ok("都拿掉就沒有了", Team.All.Count == 0); foreach (string k in new[] { "lineAt", "lineShape", "lineAs" }) Prefs.Set(k, "");
    }

    // ── 往螢幕邊甩 ──
    static async Task Flicks() {
        var v = Native.Area(new Point()); double ox = Math.Round(v.Left + v.Width / 2 - 200), oy = Math.Round(v.Top + v.Height / 2 - 60), dx = Rules.Across, dy = Rules.Down, w = Shape.HeadW, h = Shape.HeadH; var c = new List<Sheet>();
        for (int i = 0; i < 4; i++) { var n = new Note { CatId = Cat.All[i].Id, Text = "甩 " + i, Folded = true, X = ox + i * 120, Y = oy, Made = DateTime.UtcNow.AddSeconds(i) }; Store.Add(n); c.Add(Sheet.Show_(n)); } await Wait(100); var room = v; room.Inflate(1, 1); Action<Sheet, double, double> set = (s, x, y) => { Glide.Stop(s); s.Put(new Point(x, y)); s.Keep(); };
        Glide.Force = false;   // 伺服器版的 Windows 平常關掉動畫，這裡要看動的過程
        // 用這個速度拖一小段就放開；機器剛好卡住、被當成停下來才放，就從原地再甩一次
        Func<Sheet, double, double, bool, Task> hurl = async (s, x, y, alone) => { for (int i = 0; i < 6; i++) { var k = new Carry(s, alone); double t = Glide.Now; while (Glide.Now - t < .08) { double e = Glide.Now - t; k.To(x * e, y * e); await Wait(6); } if (k.Done()) return; } };
        // pause：放開前停一下（太慢的、停下來的就不該滑走）。回傳滑的時候有沒有跑出螢幕
        Func<Sheet, double, double, bool, int, Task<bool>> flick = async (s, x, y, alone, pause) => {
            if (pause == 0 && Math.Abs(x) + Math.Abs(y) > 1200 && Prefs.Get("lineUp", "1") == "1") await hurl(s, x, y, alone); else { var k = new Carry(s, alone); double t = Glide.Now; while (Glide.Now - t < .08) { double e = Glide.Now - t; k.To(x * e, y * e); await Wait(6); } if (pause > 0) await Wait(pause); k.Done(); }
            bool inside = true; for (int i = 0; i < 60; i++) { await Wait(20); if (!c.All(z => room.Contains(new Rect(z.Where.X, z.Where.Y, w, h)))) inside = false; } return inside;
        };
        await flick(c[0], 500, 0, false, 0); Ok("慢慢拖就停在放開的地方", c[0].Where.X < ox + 70, c[0].Where + ""); set(c[0], ox, oy); await flick(c[0], 2500, 0, false, 120); Ok("拖得快但停一下才放，也不會滑走", c[0].Where.X < ox + 300, c[0].Where + ""); foreach (var s in c) if (s.Team != null) s.LeaveLine(); await Wait(500); for (int i = 0; i < 4; i++) set(c[i], ox + i * 120, oy);
        bool fine = await flick(c[3], 2600, 0, false, 0); double right = v.Right - 4 - w; Ok("往右甩，滑到右邊", At(c[3], right, oy) && Math.Abs(c[3].Note.X - right) < 1.1, c[3].Where + " 要 " + right); Ok("滑的時候沒有衝出螢幕", fine);
        var m = new Carry(c[1], false); m.To(-120 + dx + 4, 3); m.Done(); await Wait(500); Ok("先排好兩隻", c[0].Team != null && c[0].Team == c[1].Team);
        fine = await flick(c[0], -2400, 0, false, 0); Ok("一排甩到左邊，變成貼邊的一列", At(c[1], v.Left + 4, oy - dy / 2) && At(c[0], v.Left + 4, oy + dy / 2) && c[0].Team == c[1].Team && fine, c[0].Where + " " + c[1].Where);
        fine = await flick(c[2], 2600, 60, false, 0); Ok("甩過去那裡有別隻，就靠在一起", c[2].Team != null && c[2].Team == c[3].Team && Math.Abs(c[2].Where.X - c[3].Where.X) < 1.1 && Math.Abs(Math.Abs(c[2].Where.Y - c[3].Where.Y) - dy) < 1.1 && fine, c[2].Where + " " + c[3].Where);
        await flick(c[1], 100, -2400, true, 0); Ok("按 Shift 甩，只有那一隻走", c[1].Team == null && Math.Abs(c[1].Where.Y - v.Top - 4) < 1.1 && c[0].Team == null && At(c[0], v.Left + 4, oy - dy / 2), c[1].Where + " " + c[0].Where); await flick(c[1], 0, 2400, false, 0); Ok("往下甩，停在工作列上面", Math.Abs(c[1].Where.Y - (v.Bottom - 4 - h)) < 1.1, c[1].Where + "");
        fine = await flick(c[2], 0, 2400, false, 0); Ok("一列甩到下面，變成貼邊的一排", c[2].Team != null && c[2].Team == c[3].Team && Math.Abs(c[2].Where.Y - (v.Bottom - 4 - h)) < 1.1 && Math.Abs(c[2].Where.Y - c[3].Where.Y) < 1.1 && Math.Abs(Math.Abs(c[2].Where.X - c[3].Where.X) - dx) < 1.1 && fine, c[2].Where + " " + c[3].Where);
        // 擠的過程：一隻隻來，前面的被往兩邊推，不疊在一起，也不跑出去
        foreach (var s in c) if (s.Team != null) s.LeaveLine(); await Wait(500); double y0 = oy - 60; for (int i = 0; i < 4; i++) set(c[i], ox - 200 + dx * i, y0 + (i > 0 ? 200 : 0)); for (int i = 1; i < 4; i++) { var k = new Carry(c[i], false); k.To(0, -198); k.Done(); } await Wait(700); Ok("先排好四隻", c[0].Team != null && c[0].Team.Cats.Count == 4);
        {
            await hurl(c[1], 2400, 0, false); double near = 9; bool inside = true, half = false; var turn = new List<int>();
            for (int z = 0; z < 130; z++) { await Wait(8); for (int i = 0; i < 4; i++) { var a = c[i].Where; if (!turn.Contains(i) && Math.Abs(a.X - right) < 2) turn.Add(i); for (int j = 0; j < i; j++) { var b = c[j].Where; near = Math.Min(near, Math.Sqrt(Math.Pow((a.X - b.X) / dx, 2) + Math.Pow((a.Y - b.Y) / dy, 2))); } if (!room.Contains(new Rect(a.X, a.Y, w, h))) inside = false; } if (turn.Count > 0 && turn.Count < 4 && c[3].Where.Y > y0 + 10 && c[2].Where.Y < y0 - 10 && Math.Abs(c[0].Where.Y - y0) < 2 && c[0].Where.X < right - 40) half = true; }
            Ok("最前面的先到，後面一隻隻來", string.Join("", turn) == "3210", string.Join("", turn)); Ok("擠到一半：前面兩隻被推到上下兩邊，後面的還在排隊", half); Ok("過程中不疊在一起、不跑出螢幕", near > .7 && inside, near + " " + inside); Ok("最後是一列，正中間還是原本那一排的高度", new[] { 2, 1, 0, 3 }.Select((z, i) => At(c[z], right, y0 + dy * (i - 1.5))).All(z => z), string.Join(" ", c.Select(s => s.Where)));
        }
        // 一直往同一邊甩，滿了就折成兩列
        {
            var many = new List<Sheet>(); for (int i = 0; i < (int)((v.Height - 8) / dy); i++) { var n = new Note { Text = "滿 " + i, Folded = true, X = ox, Y = oy }; Store.Add(n); var s = Sheet.Show_(n); many.Add(s); await hurl(s, 2600, 0, false); } await Wait(1600); var all = c.Concat(many).ToList();
            Ok("滿了就折成兩列，都貼著右邊、都在螢幕裡", c[0].Team != null && c[0].Team.Cats.Count == all.Count && all.All(s => Math.Abs(s.Where.X - right) < 1.1 || Math.Abs(s.Where.X - right + dx) < 1.1) && all.Select(s => Math.Round(s.Where.X) + "," + Math.Round(s.Where.Y)).Distinct().Count() == all.Count && all.All(s => room.Contains(new Rect(s.Where.X, s.Where.Y, w, h))), string.Join(" ", all.Select(s => s.Where)));
            foreach (var s in many) { if (s.Team != null) s.LeaveLine(); s.Discard(); Store.Erase(s.Note); } Toast.Hide_(); foreach (var s in c) if (s.Team != null) s.LeaveLine(); await Wait(600);
        }
        Glide.Force = true; for (int i = 0; i < 2; i++) set(c[i], ox + dx * i, oy); { var k = new Carry(c[1], false); k.To(3, 3); k.Done(); } await hurl(c[0], 2600, 0, false); Ok("系統關掉動畫時，直接到定位", At(c[1], right, oy - dy / 2) && At(c[0], right, oy + dy / 2) || At(c[0], right, oy - dy / 2) && At(c[1], right, oy + dy / 2), c[0].Where + " " + c[1].Where); Glide.Force = false; foreach (var s in c) if (s.Team != null) s.LeaveLine(); await Wait(500);
        Prefs.Set("lineUp", ""); set(c[0], ox, oy); await flick(c[0], 2600, 0, false, 0); Ok("設定關掉就不會滑走", c[0].Where.X < ox + 300, c[0].Where + ""); Prefs.Set("lineUp", "1");
        foreach (var s in c) { s.Discard(); Store.Erase(s.Note); } Toast.Hide_(); foreach (string k in new[] { "lineAt", "lineShape" }) Prefs.Set(k, ""); Glide.Force = null;
    }

    // ── 點哪一行就寫哪一行、圖片 ──

    /// 假的照片：牆上的開關，紅線指著它。turn：像手機那樣，檔案是躺著的，方向寫在 EXIF 裡
    static byte[] Photo_(int w, int h, bool clear = false, bool turn = false) {
        var v = new DrawingVisual(); using (var d = v.RenderOpen()) { if (!clear) d.DrawRectangle(new LinearGradientBrush(Color.FromRgb(196, 178, 152), Color.FromRgb(140, 158, 170), 45), null, new Rect(0, 0, w, h)); d.DrawRoundedRectangle(Brushes.WhiteSmoke, null, new Rect(w * .3, h * .2, w * .26, h * .6), h * .03, h * .03); d.DrawRectangle(Shape.Grey(.37, 1), null, new Rect(w * .4, h * .4, w * .06, h * .2)); d.DrawLine(Shape.Line(Shape.Fill("#FFE8402E"), h * .035), new Point(w * .5, h * .48), new Point(w * .92, h * .15)); }
        var b = new RenderTargetBitmap(w, h, 96, 96, PixelFormats.Pbgra32); b.Render(v); var e = clear ? (BitmapEncoder)new PngBitmapEncoder() : new JpegBitmapEncoder(); e.Frames.Add(BitmapFrame.Create(b)); var m = new MemoryStream(); e.Save(m); var o = m.ToArray().ToList();
        if (turn) o.InsertRange(2, new byte[] { 0xFF, 0xE1, 0, 34, 0x45, 0x78, 0x69, 0x66, 0, 0, 0x49, 0x49, 0x2A, 0, 8, 0, 0, 0, 1, 0, 0x12, 1, 3, 0, 1, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0 }); return o.ToArray();
    }
    static List<Func<BitmapSource>> From(byte[] b) { return new List<Func<BitmapSource>> { () => Pics.Open(b) }; }
    static async Task Pictures() {
        var a = Sheet.Fresh(); var p = a.Page; a.Paper("card", true); await Wait(250); Func<string, Task> type = async t => { Type(t); await Wait(); }; const ModifierKeys ctrl = ModifierKeys.Control, both = ModifierKeys.Control | ModifierKeys.Shift; Func<Key, ModifierKeys, Task> key = async (k, m) => { p.Press(k, m); await Wait(); }; Func<int, Task> go = async n => { p.Tidy(); p.Reach((n + .5) * p.Row); await Wait(); };
        await type("買菜"); await go(3); Ok("點第四行，游標就在第四行", p.Text == "買菜\n\n\n" && p.At == 5, p.Text.Replace("\n", "|") + p.At); Ok("還沒寫字，不會存空行", a.Note.Text == "買菜", a.Note.Text); await go(5); Same("改點第六行", p.Text, "買菜\n\n\n\n\n"); p.Select(1, 0); await Wait(50); Ok("沒寫字就走，空行收掉", p.Text == "買菜" && p.At == 1, p.Text.Replace("\n", "|") + p.At);
        await go(2); await type("煮飯"); p.Select(0, 0); await Wait(50); Same("寫了就留著", p.Text + a.Note.Text, "買菜\n\n煮飯買菜\n\n煮飯"); await key(Key.Z, ctrl); await key(Key.Z, ctrl); Same("空行和字都能復原", p.Text, "買菜"); await key(Key.Z, ctrl); Same("再復原就是原本的字", p.Text, ""); for (int i = 0; i < 3; i++) await key(Key.Z, both); Same("重做回來", p.Text, "買菜\n\n煮飯");
        p.Select(6, 0); await go(5); await key(Key.Z, ctrl); Same("點了空行再復原，只收掉空行", p.Text, "買菜\n\n煮飯"); await go(5); a.Fold(); await Wait(50); Ok("收起來也會收掉空行", p.Text == "買菜\n\n煮飯" && a.Note.Text == p.Text, p.Text.Replace("\n", "|")); a.Fold(); a.Write(); await Wait(50);
        p.Select(0, 2); await key(Key.X, both); Same("Ctrl+Shift+X 畫掉", Runs(a), "0 2 strike"); Func<int, bool> cut = i => Pieces(p).ElementAt(i).TextDecorations.Count == 1; Ok("真的畫掉", cut(0) && !cut(Pieces(p).Count() - 1)); p.Wear("strike"); await Wait(); Same("再按一次拿掉", Runs(a), "");
        // 圖片
        Func<string> lines = () => string.Join(" ", p.Pics.Select(x => x.Line == null ? "x" : x.Line + "")); Func<int, double> top = i => { p.UpdateLayout(); var r = p.Document.Blocks.OfType<System.Windows.Documents.Paragraph>().ElementAt(i).ContentStart.GetCharacterRect(System.Windows.Documents.LogicalDirection.Forward); return Math.Floor((r.Top + r.Height / 2 + p.VerticalOffset - Page.Top_) / p.Row) * p.Row; }; Func<List<string>> files = () => Directory.GetFiles(Store.Folder, a.Note.Id + ".*").Select(Path.GetFileName).Where(x => !x.EndsWith(".json")).OrderBy(x => x).ToList();
        p.Select(2, 0); double y0 = top(2), h0 = a.Height; p.Add(From(Photo_(2400, 1500))); await Wait(50); var v = p.Photos[0]; Ok("圖釘在游標那一行下面", lines() == "0" && p.Photos.Count == 1 && a.Note.Pictures.Count == 1, lines()); double moved = top(2) - y0; Ok("下面的字往下讓整數行", moved > 100 && Math.Abs(moved % p.Row) < .01, moved + ""); Ok("圖在那一行和下一行中間", v.Box.Top >= p.Row && v.Box.Bottom <= top(1) + .5, v.Box + " " + top(1)); Ok("便簽跟著變高，看得到全部", a.Height > h0 && p.ExtentHeight <= p.ViewportHeight + 1, h0 + " → " + a.Height + " " + p.ExtentHeight + "/" + p.ViewportHeight);
        var kept = File.ReadAllBytes(Path.Combine(Store.Folder, a.Note.Id + ".1.jpg")); Ok("存成縮小的 JPEG", files().Count == 1 && Pics.Open(kept).PixelWidth == 1600, string.Join(",", files()));
        p.Select(0, 0); p.Insert("記得\n"); await Wait(); Ok("上面多一行，圖跟著它那一行", lines() == "1" && a.Note.Pictures[0].Line == 1, lines()); await key(Key.Z, ctrl); Ok("復原後也對", p.Text.StartsWith("買菜") && lines() == "0", lines()); await key(Key.Y, ctrl); Ok("重做也對", p.Text.StartsWith("記得\n買菜") && lines() == "1", lines()); await key(Key.Z, ctrl);
        p.Select(2, 0); await key(Key.Enter, 0); Ok("在圖的那行尾巴按 Enter，字接在圖下面", lines() == "0" && top(1) >= v.Box.Bottom - .5, lines() + " " + top(1) + " " + v.Box); await key(Key.Z, ctrl); p.Select(0, 4); await key(Key.Back, 0); Ok("整行刪掉，圖留在接上來的那行", p.Text == "煮飯" && lines() == "0", p.Text + lines()); await key(Key.Z, ctrl); Ok("復原刪掉的行", p.Text == "買菜\n\n煮飯" && lines() == "0", p.Text + lines());
        p.Select(6, 0); double e0 = p.End; Ok("最後一行在圖下面，照樣算得到底", Math.Abs(e0 - top(2) - p.Row) < .5, e0 + " " + top(2)); await go((int)(e0 / p.Row) + 1); Same("圖下面也能點哪行寫哪行", p.Text, "買菜\n\n煮飯\n\n"); p.Tidy();
        // 貓爪、把手、叉叉
        var was = v.Box; p.Resize(v, was.Width - 30); p.Resize(v, was.Width - 60); p.Resized(v); await Wait(); Ok("縮小，比例不變", Math.Abs(v.Box.Width - was.Width + 60) < .01 && Math.Abs(v.Box.Width / v.Box.Height - was.Width / was.Height) < .01, was + " → " + v.Box); await key(Key.Z, ctrl); Ok("一次就復原大小", Math.Abs(v.Box.Width - was.Width) < .01, v.Box + ""); await key(Key.Y, ctrl);
        var mid = v.Box; p.Widen(v); await Wait(); Ok("按兩下和便簽一樣寬", Math.Abs(v.Box.Width - p.Wide) < .5, v.Box.Width + " " + p.Wide); p.Widen(v); await Wait(); Ok("再按兩下變回來", Math.Abs(v.Box.Width - mid.Width) < .5); double y1 = top(2);
        var g = v.Box; p.Pin(v); await Wait(); Ok("拿下圖釘：圖留在原地，字補上來", lines() == "x" && v.Box == g && top(2) == y0 && y1 > y0, g + " " + v.Box + " " + top(2)); p.Carry(v, new Point(g.X + 25, g.Y + 30)); p.Land(v); await Wait(); Ok("可以到處拖", Math.Abs(v.Box.X - g.X - 25) < 1 && Math.Abs(v.Box.Y - g.Y - 30) < 1 && a.Note.Pictures[0].Line == null, v.Box + ""); Ok("拿下的圖比字低，也捲得到", p.ExtentHeight >= v.Box.Bottom, p.ExtentHeight + " " + v.Box);
        p.Pin(v); await Wait(); Ok("再釘住：回到最近的一行，又佔位子", lines() != "x" && top(2) >= y0 && v.Box.X == 0, lines()); p.Carry(v, new Point(0, 400)); Ok("拖的時候標出會落在哪一行", p.Aim == 2, p.Aim + ""); p.Land(v); await Wait(); Ok("釘著也能拖到別行", lines() == "2" && p.Aim == null && p.ExtentHeight >= v.Box.Bottom, lines() + " " + p.ExtentHeight + " " + v.Box);
        p.Add(From(Photo_(300, 300, true)), 2); await Wait(); Ok("透明的存 PNG", files().Contains(a.Note.Id + ".2.png"), string.Join(",", files())); var u = p.Photos.Last(); p.Remove(u); await Wait(); Ok("叉叉拿掉圖", p.Pics.Count == 1 && p.Photos.Count == 1); await key(Key.Z, ctrl); Ok("復原拿掉的圖", p.Pics.Count == 2 && p.Photos.Count == 2);
        var m1 = v.Menu(); m1.Open(new Point(300, 60)); await Wait(50); Ok("圖的右鍵選單", m1.Kids.OfType<Row>().Count() == 4); m1.Away(); a.Write(); await Wait(50); bool beep = p.Add(new List<Func<BitmapSource>> { () => Pics.Open(new byte[] { 1, 2, 3 }) }); Ok("讀不懂的圖不會出錯", !beep && p.Pics.Count == 2);
        bool phone = true; try { p.Add(From(Photo_(800, 500, false, true)), 0); await Wait(); var q = p.Pics.Last(); phone = q.H > q.W; } catch (Exception x) { Say(x.Message); phone = false; } if (Wine) Say("   直拍的照片 " + phone); else Ok("手機直拍的照片是正的", phone, p.Pics.Last().W + "×" + p.Pics.Last().H); Ok("不留 EXIF", !System.Text.Encoding.ASCII.GetString(File.ReadAllBytes(Path.Combine(Store.Folder, p.Pics.Last().File))).Contains("Exif")); await key(Key.Z, ctrl); Ok("復原就拿掉", p.Pics.Count == 2);
        // 拷貝、貼上
        string note = ""; try {
            a.CopyAll(); await Wait(50); Same("拷貝全部：文字", Clipboard.GetText(TextDataFormat.UnicodeText), "買菜\r\n\r\n煮飯"); string rtf = Clipboard.GetText(TextDataFormat.Rtf); Ok("拷貝全部：圖也在", rtf.Contains("\\jpegblip") && rtf.Contains("\\pngblip") && rtf.Contains("\\u-29513?"), rtf.Length + ""); if (!Wine) { var box = new System.Windows.Forms.RichTextBox { Rtf = rtf }; Ok("別的程式讀得懂", box.Text.Contains("買菜") && System.Text.RegularExpressions.Regex.Matches(box.Rtf, "pict").Count >= 2, box.Text); }
            if (Wine) Say("   貼圖片只在真的 Windows 上測"); else {
            Clipboard.SetImage(new FormatConvertedBitmap(Pics.Open(Photo_(400, 300)), PixelFormats.Bgr32, null, 0)); p.Select(6, 0); ApplicationCommands.Paste.Execute(null, p); await Wait(50); Ok("Ctrl+V 貼圖", p.Pics.Count == 3 && lines().EndsWith("2"), lines());
            var two = new DataObject(); two.SetImage(Pics.Open(Photo_(400, 300))); two.SetText("一格\t兩格"); Clipboard.SetDataObject(two, true); ApplicationCommands.Paste.Execute(null, p); await Wait(50); Ok("有文字又有圖（像 Excel）就貼文字", p.Pics.Count == 3 && p.Text.Contains("兩格"), p.Text + " " + p.Pics.Count);
            string f = Path.Combine(Path.GetTempPath(), "stickitty 測試.JPG"); File.WriteAllBytes(f, Photo_(500, 300)); Clipboard.SetFileDropList(new System.Collections.Specialized.StringCollection { f }); ApplicationCommands.Paste.Execute(null, p); await Wait(50); Ok("從檔案總管複製圖檔貼上", p.Pics.Count == 4, p.Pics.Count + ""); File.Delete(f); Clipboard.Clear(); }
        } catch (System.Runtime.InteropServices.COMException x) { note = x.Message; } Ok("剪貼簿能用", note == "", note);
        // 存檔、只有圖、刪掉
        int all = p.Pics.Count; var r1 = Note.From(a.Note.Json()).Pictures; Ok("存檔照樣讀得回來", r1.Count == all && r1.Zip(p.Pics, (x, z) => x.Same(z)).All(x => x)); a.Fold(); Same("收起來叫第一行字", a.Note.Name, "買菜"); a.Fold(); a.Write(); await Wait(50); p.Select(0, p.Text.Length); p.Insert(""); await Wait(); Ok("只有圖也不算空白", !a.Note.Empty && a.Note.Name == T("picture") && p.Pics.Count == all && a.Title == T("picture"), a.Title);
        int held = files().Count; string lost = Path.Combine(Store.Folder, "nobody.1.jpg"), other = Path.Combine(Store.Folder, a.Note.Id + ".9.jpg"); foreach (string x in new[] { lost, other }) File.WriteAllBytes(x, new byte[] { 1 }); Store.Stray(); Ok("沒有便簽的圖清掉，剛拿掉的先留著", !File.Exists(lost) && File.Exists(other) && files().Count == held + 1, string.Join(",", files())); foreach (string x in files()) File.SetLastWriteTimeUtc(Path.Combine(Store.Folder, x), DateTime.UtcNow.AddHours(-25)); Store.Stray(); Ok("拿掉超過一天的也清掉", files().Count == all, string.Join(",", files()));
        a.Discard(); Toast.Hide_(); Ok("丟掉時圖還在，救得回來", files().Count == all); Sheet.Rescue(a.Note); await Wait(50); var b = Sheet.Of(a.Note); Ok("救回來圖也回來", b.Page.Photos.Count == all, b.Page.Photos.Count + ""); b.Discard(); Store.Erase(a.Note); Toast.Hide_(); Ok("永久刪除，圖檔也刪掉", files().Count == 0, string.Join(",", files()));
    }
    [System.Runtime.InteropServices.DllImport("kernel32.dll")] static extern IntPtr GetModuleHandle(string n); [System.Runtime.InteropServices.DllImport("kernel32.dll")] static extern IntPtr GetProcAddress(IntPtr h, string n); static bool Wine { get { return GetProcAddress(GetModuleHandle("ntdll.dll"), "wine_get_version") != IntPtr.Zero; } }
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
        foreach (var x in new[] { new { C = "en", W = "New Note" }, new { C = "ja", W = "新しいふせん" }, new { C = "zh-Hans", W = "新建便签" }, new { C = "zh-Hant", W = "新增便簽" } }) { Prefs.Set("lang", x.C); Words.Refresh(); s.Speak(); await Wait(); Ok("換成 " + x.C, T("new") == x.W && ((System.Windows.Controls.Canvas)s.Content).Children.OfType<Tool>().Any(t => (string)t.ToolTip == T("another"))); }
        Prefs.Set("lang", was); Words.Refresh(); s.Speak();
    }
    static async Task Two() {
        Cleaned();
        await Wait(200); var t0 = Sheet.All.First(x => x.Note.Id == "t-line0"); var t1 = Sheet.All.First(x => x.Note.Id == "t-line1"); Ok("貓頭照原來的格子排回來", Say(t0.Team) == "0@0,0 1@1,0" && At(t0, 700, 200) && At(t1, 749, 200), t0.Where + " " + t1.Where); Ok("樣子、字體、大小都在", Runs(t0) == "0 2 bold line-blue" && t0.Note.Font == "doll" && t0.Page.Big == 21 && t0.Page.Looks[1] == Rules.Hear("bold line-blue"), Runs(t0)); foreach (var x in new[] { t0, t1 }) { x.Discard(); Store.Erase(x.Note); } Toast.Hide_();
        Ok("兩張都回來", Sheet.All.Count == 2, Sheet.All.Count + ""); var a = Sheet.All[0]; var b = Sheet.All[1]; Same("內容", a.Page.Text, "這週！～\n☑回信給阿姨\n☐買咖啡豆\n普通的字\n☐貼一\n☑貼二"); Ok("貓、紙、虛線、透明度、層級", a.Note.CatId == "siamese" && a.Note.Fur && a.Note.Lines && a.Opacity == .6 && !a.Topmost);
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
        var f = Options.Menu(Sheet.All[0]); f.Open(new Point(300, 60)); await Wait(200); Shot("menu-note", f); f.Away(); Sheet.All[3].Fade(.55); f = Options.Menu(Sheet.All[3]); f.Open(new Point(300, 60)); await Wait(200); Shot("menu-note2", f); f.Away(); Sheet.All[3].Discard(); await Wait(150); Shot("toast", Toast.Now); f = App.TrayMenu(); f.Open(new Point(500, 500), true); await Wait(200); Shot("menu-tray", f); f.Away(); Prefs.Set("panel", "1"); f = App.TrayMenu(); f.Open(new Point(500, 500), true); await Wait(200); f.Kids.OfType<Row>().First(x => System.Windows.Automation.AutomationProperties.GetName(x) == T("bin")).RaiseEvent(new RoutedEventArgs(System.Windows.Controls.Primitives.ButtonBase.ClickEvent)); await Wait(100); Shot("panel-tray", f); f.Away(); Settings.Open(); await Wait(200); Shot("settings", Application.Current.Windows.OfType<Settings>().First()); Prefs.Set("panel", ""); f = App.TrayMenu(); f.Open(new Point(500, 500), true); await Wait(100); f.Kids.OfType<Row>().First(x => System.Windows.Automation.AutomationProperties.GetName(x) == T("find")).RaiseEvent(new RoutedEventArgs(System.Windows.Controls.Primitives.ButtonBase.ClickEvent)); await Wait(100); Shot("menu-find", f); f.Away();
        const string pens = "這週要記得\n☐買貓罐頭 3 罐\n☑Call the vet 9:30\n螢光筆、底線、粗體、斜體，太長會換到下一行也要對得上"; const string simple = "这周要记得\n☐买猫罐头 3 罐\n☑Call the vet 9:30\n荧光笔、底线、粗体、斜体，太长会换到下一行也要对得上"; var looks = new[] { new Run_(0, 2, "mark-pink"), new Run_(7, 4, "mark-yellow bold"), new Run_(17, 8, "line-blue"), new Run_(30, 4, "mark-green"), new Run_(35, 3, "mark-blue"), new Run_(39, 2, "line-red"), new Run_(42, 2, "bold"), new Run_(45, 2, "italic"), new Run_(48, 9, "mark-pink line-orange") };
        foreach (var x in new[] { new { F = "z12", S = 12.0, C = "white", L = "card" }, new { F = "z14", S = 14.0, C = "orange", L = "card" }, new { F = "z18", S = 18.0, C = "grey", L = "fur" }, new { F = "z24", S = 24.0, C = "calico", L = "card" }, new { F = "z28", S = 28.0, C = "black", L = "fur" } }) {
            var q = new Note { CatId = x.C, Look = x.L, Lines = true, Text = pens, Size = x.S, Styles = looks.ToList(), X = 300, Y = 60, W = 180 + x.S * 9, H = 150 + x.S * 12 }; Store.Add(q); var z = Sheet.Show_(q); await Wait(300); Shot(x.F, z); if (x.F == "z14") { z.Write(); z.Page.Select(7, 4); await Wait(100); Pens.Show(z.Page); await Wait(200); if (Pens.Now != null) { var g = (FrameworkElement)Pens.Now.Child; var bmp = new RenderTargetBitmap((int)g.ActualWidth * 3 + 60, (int)g.ActualHeight * 3 + 60, 288, 288, PixelFormats.Pbgra32); bmp.Render(g); var e = new PngBitmapEncoder(); e.Frames.Add(BitmapFrame.Create(bmp)); using (var o = File.Create(Path.Combine(Out, "pens.png"))) e.Save(o); } } z.Discard(); Store.Erase(q); Toast.Hide_(); }
        foreach (string lang in Codes) { Prefs.Set("lang", lang); Words.Refresh(); foreach (string id in Faces.Here) { var q = new Note { CatId = "calico", Lines = true, Text = lang == "zh-Hans" ? simple : pens, Size = 16, Font = id, Styles = looks.ToList(), X = 300, Y = 60, W = 260, H = 250 }; Store.Add(q); var z = Sheet.Show_(q); await Wait(200); Shot("font-" + lang + "-" + (id == "" ? "plain" : id), z); z.Discard(); Store.Erase(q); Toast.Hide_(); } } Prefs.Set("lang", "zh-Hant"); Words.Refresh();
        i = 0; foreach (var x in new[] { new { C = "orange", L = "card", P = new[] { 0 } }, new { C = "grey", L = "fur", P = new[] { 1, 1 } }, new { C = "calico", L = "card", P = new[] { -1 } }, new { C = "siamese", L = "card", P = new[] { 0 } } }) {
            var q = new Note { CatId = x.C, Look = x.L, Lines = true, Text = "水龍頭漏水\n先關這個開關\n再叫師傅 02-1234\n☐買新的墊片", X = 300, Y = 60, H = 330 }; Store.Add(q); var z = Sheet.Show_(q); await Wait(200); if (x.P.Length > 1) z.Page.Add(From(Photo_(900, 1100)).Concat(From(Photo_(900, 1200))).ToList(), 1); else z.Page.Add(From(Photo_(1600, 1000, i == 3)), 1); if (x.P[0] < 0) z.Page.Pin(z.Page.Photos[0]); if (i != 1) { z.Hover(true); z.Page.Photos[0].Hover(true); } await Wait(400); Shot("pic-" + ++i, z); z.Discard(); Store.Erase(q); Toast.Hide_(); }
        foreach (bool loose in new[] { false, true }) {   // 七種圖釘：釘著、拿下來
            var q = new Note { CatId = loose ? "calico" : "orange", Look = "card", Text = "七種圖釘", X = 40, Y = 60, W = 590, H = 150 }; Store.Add(q); var z = Sheet.Show_(q); await Wait(200); z.Page.Add(Enumerable.Range(0, 7).SelectMany(_ => From(Photo_(140, 104))).ToList(), 0); await Wait(50);
            if (loose) { foreach (var p in z.Page.Photos.ToList()) z.Page.Pin(p); int k = 0; foreach (var p in z.Page.Photos) { z.Page.Carry(p, new Point(4 + 78 * k++, 44)); z.Page.Land(p); p.Hover(true); } } await Wait(500); Shot("pins-" + (loose ? 1 : 0), z); z.Discard(); Store.Erase(q); Toast.Hide_(); }
        Bubble.Show_("週四聚餐・還有 4 件", Sheet.All[1]); await Wait(150); Shot("bubble", Application.Current.Windows.OfType<Flyout>().Last());
    }
}
