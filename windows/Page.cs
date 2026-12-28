using System;
using static Words;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Threading;

/// 寫字的地方。一段＝一行，待辦的圓圈記在 Paragraph.Tag（"☐"、"☑"），由 Under 畫在字的後面。
/// 平常打字和輸入法交給系統；換行、跨行刪除、貼上、打勾都先問 Rules，再把結果擺回來。
class Page : RichTextBox {
    public const double Row = 26, Indent = 23, Ring = 15, Left_ = 13, Top_ = 5;
    public Cat Cat = Cat.All[0]; public bool Fur, Ruled;
    public Action Changed = () => { }, Leave = () => { }; public Action<bool> Ticked = b => { };
    public string Text { get; private set; } public readonly Under Under;
    public bool Composing { get; private set; }
    class State { public string Text; public int At, Length; }
    readonly Stack<State> undo = new Stack<State>(), redo = new Stack<State>(); State still; bool own, typing; DateTime last;
    bool Dark { get { return Fur && Cat.Black; } }
    public Brush Ink { get { return Dark ? Shape.Grey(1, .92) : Shape.Grey(.16, 1); } } public Brush Soft { get { return Dark ? Shape.Grey(1, .45) : Shape.Grey(.16, .42); } }

    public Page(string text) {
        Under = new Under(this); Background = Brushes.Transparent; BorderThickness = new Thickness(0); Padding = new Thickness(Left_, Top_, Left_, Top_); FocusVisualStyle = null; AllowDrop = false; IsUndoEnabled = false; AcceptsTab = false; IsDocumentEnabled = false;
        VerticalScrollBarVisibility = ScrollBarVisibility.Hidden; HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled; FontFamily = Words.Font; FontSize = 14; SpellCheck.SetIsEnabled(this, false); ContextMenu = null; ToolTip = null;
        Document = new FlowDocument { PagePadding = new Thickness(0), FontFamily = Words.Font, FontSize = 14, TextAlignment = TextAlignment.Left, IsOptimalParagraphEnabled = false, IsHyphenationEnabled = false }; Document.PagePadding = new Thickness(0); Loaded += delegate { Document.PagePadding = new Thickness(0); };
        System.Windows.Automation.AutomationProperties.SetName(this, T("content")); Text = ""; Write(text, text.Length, 0); still = Now();
        CommandManager.AddPreviewExecutedHandler(this, Command); CommandManager.AddPreviewCanExecuteHandler(this, (s, e) => { if (e.Command == ApplicationCommands.Undo || e.Command == ApplicationCommands.Redo) { e.CanExecute = true; e.Handled = true; } });
        DataObject.AddPastingHandler(this, (s, e) => { e.CancelCommand(); Paste_(); });
        // 組字中先不動版面，選好字才整理
        TextCompositionManager.AddPreviewTextInputStartHandler(this, (s, e) => { Composing = e.TextComposition.CompositionText != ""; }); TextCompositionManager.AddPreviewTextInputUpdateHandler(this, (s, e) => { Composing = e.TextComposition.CompositionText != ""; Under.Later(); });
        PreviewTextInput += (s, e) => {
            Composing = false; if (!(e.TextComposition is FrameworkTextComposition)) { e.Handled = true; if (e.Text != "" && !char.IsControl(e.Text[0])) Typed(e.Text); return; }   // 系統會晚一點才把字放進去，打很快再按 Enter 順序會亂，所以自己放；輸入法選好的字還是系統放
            Dispatcher.BeginInvoke(DispatcherPriority.Input, new Action(Settle));
        };
        TextChanged += delegate { Settle(); }; SelectionChanged += delegate { if (!own && !Composing) { var n = Now(); if (n.Text == still.Text && (n.At != still.At || n.Length != still.Length)) { still = n; typing = false; } } };
        LostKeyboardFocus += delegate { Composing = false; Settle(); Under.Later(); }; AddHandler(ScrollViewer.ScrollChangedEvent, new ScrollChangedEventHandler((s, e) => Under.Later())); SizeChanged += delegate { Under.Later(); };
    }

    // ── 文字和畫面互換 ──

    IEnumerable<Paragraph> Lines { get { return Document.Blocks.OfType<Paragraph>(); } }
    static string Of(Paragraph p) { return new TextRange(p.ContentStart, p.ContentEnd).Text.Replace("\r", "").Replace("\n", ""); }
    static string MarkOf(Paragraph p) { return p.Tag as string ?? ""; }
    string Read() { return string.Join("\n", Lines.Select(p => MarkOf(p) + Of(p))); }
    int Index(TextPointer t) {
        int n = 0; foreach (var p in Lines) { if (t.CompareTo(p.ContentStart) < 0) return n + MarkOf(p).Length; if (t.CompareTo(p.ContentEnd) <= 0) return n + MarkOf(p).Length + new TextRange(p.ContentStart, t).Text.Length; n += MarkOf(p).Length + Of(p).Length + 1; }
        return Math.Max(0, n - 1);
    }
    TextPointer Pointer(int i) {
        Paragraph last = null; foreach (var p in Lines) { last = p; int m = MarkOf(p).Length, n = Of(p).Length; if (i <= m + n) return Inside(p, Math.Max(0, i - m)); i -= m + n + 1; }
        return last == null ? Document.ContentEnd : last.ContentEnd;
    }
    static TextPointer Inside(Paragraph p, int n) {
        if (n == 0) return p.ContentStart;
        for (var t = p.ContentStart; t != null && t.CompareTo(p.ContentEnd) < 0; t = t.GetNextContextPosition(LogicalDirection.Forward)) if (t.GetPointerContext(LogicalDirection.Forward) == TextPointerContext.Text) { int c = t.GetTextRunLength(LogicalDirection.Forward); if (n <= c) return t.GetPositionAtOffset(n); n -= c; }
        return p.ContentEnd;
    }
    public int At { get { return Index(Selection.Start); } } public int Length_ { get { return Math.Max(0, Index(Selection.End) - At); } }
    State Now() { int a = At; return new State { Text = Read(), At = a, Length = Math.Max(0, Index(Selection.End) - a) }; }
    public void Select(int at, int len) { Selection.Select(Pointer(at), Pointer(at + len)); }
    /// 換成這段文字；前後沒變的行原封不動
    void Write(string text, int at, int len) {
        own = true; BeginChange();
        try {
            var want = text.Split('\n'); var have = Lines.ToList(); int a = 0, b = 0; Func<Paragraph, string, bool> same = (p, s) => MarkOf(p) + Of(p) == s;
            while (a < have.Count && a < want.Length && same(have[a], want[a])) a++; while (b < have.Count - a && b < want.Length - a && same(have[have.Count - 1 - b], want[want.Length - 1 - b])) b++;
            Block after = b > 0 ? have[have.Count - b] : null; for (int i = a; i < have.Count - b; i++) Document.Blocks.Remove(have[i]);
            for (int i = a; i < want.Length - b; i++) { string s = want[i], m = s != "" && Rules.IsMark(s[0]) ? s.Substring(0, 1) : null; var p = new Paragraph { Tag = m }; if (s.Length > (m == null ? 0 : 1)) p.Inlines.Add(new Run(m == null ? s : s.Substring(1))); if (after == null) Document.Blocks.Add(p); else Document.Blocks.InsertBefore(after, p); }
            Style_(); Select(at, len);
        } finally { EndChange(); own = false; }
        Text = Read(); Under.Later();
    }
    /// 標題大一點；待辦內縮；做完的變淡、畫掉
    void Style_() {
        int title = Rules.TitleLength(Read()), n = 0;
        foreach (var p in Lines) {
            string m = MarkOf(p); bool big = n++ == 0 && title > 0, done = m == "☑";
            Put(p, Block.MarginProperty, new Thickness(m == "" ? 0 : Indent, 0, 0, 0)); Put(p, Block.PaddingProperty, new Thickness(0)); Put(p, Block.LineHeightProperty, Row); Put(p, Block.LineStackingStrategyProperty, LineStackingStrategy.BlockLineHeight); Put(p, Paragraph.TextIndentProperty, 0.0);
            Put(p, TextElement.FontSizeProperty, big ? 16.0 : 14.0); Put(p, TextElement.FontWeightProperty, big ? FontWeights.SemiBold : FontWeights.Normal); Put(p, TextElement.ForegroundProperty, done ? Soft : Ink);
            foreach (var r in p.Inlines.OfType<Run>()) { var want = done ? TextDecorations.Strikethrough : null; if ((r.TextDecorations != null && r.TextDecorations.Count > 0) != done) r.TextDecorations = want; }
        }
    }
    static void Put(DependencyObject o, DependencyProperty p, object v) { if (!Equals(o.ReadLocalValue(p), v)) o.SetValue(p, v); }
    /// 換了語言：字型和唸出來的名字
    public void Speak() { FontFamily = Document.FontFamily = Words.Font; System.Windows.Automation.AutomationProperties.SetName(this, T("content")); Under.Later(); }
    /// 換貓、換紙之後重新上色
    public void Dress() {
        var c = Cat.CollarColor; CaretBrush = Cat.Collar; SelectionBrush = Cat.Collar; SelectionOpacity = Dark ? .5 : .3; Foreground = Ink; own = true; foreach (var p in Lines) p.ClearValue(TextElement.ForegroundProperty); Style_(); own = false; Under.Later();
    }

    // ── 改動 ──

    void Keep(State s) { undo.Push(s); redo.Clear(); }
    public void Apply(Change c) {
        if (Composing) return; var was = Now(); string t = was.Text.Substring(0, c.At) + c.With + was.Text.Substring(c.At + c.Length); if (t == was.Text) { Select(c.Caret, c.Select); return; }
        Keep(was); Write(t, c.Caret, c.Select); still = Now(); typing = false; Changed(); CaretIntoView();
    }
    /// 打進來的字：連著打的算同一次復原
    void Typed(string s) {
        var was = Now(); var c = Rules.Edit(was.Text, was.At, was.Length, s); string t = was.Text.Substring(0, c.At) + c.With + was.Text.Substring(c.At + c.Length); if (!typing || (DateTime.UtcNow - last).TotalSeconds > 1.2) Keep(was); typing = true; last = DateTime.UtcNow; redo.Clear();
        Write(t, c.Caret, c.Select); still = Now(); Changed(); CaretIntoView();
    }
    void CaretIntoView() { Dispatcher.BeginInvoke(DispatcherPriority.Loaded, new Action(() => { var r = CaretPosition.GetCharacterRect(LogicalDirection.Forward); if (r.Bottom > ActualHeight - 6) ScrollToVerticalOffset(VerticalOffset + r.Bottom - ActualHeight + Top_ + 4); else if (r.Top < 0) ScrollToVerticalOffset(VerticalOffset + r.Top - 4); })); }
    /// 系統自己改完字之後：記到復原裡、整理樣子
    void Settle() {
        if (own) return; if (Composing) { Under.Later(); return; }
        if (!Lines.Any()) { Write("", 0, 0); }
        string t = Read(); if (t == still.Text) { Text = t; Under.Later(); return; }
        if (!typing || (DateTime.UtcNow - last).TotalSeconds > 1.2) Keep(still); typing = true; last = DateTime.UtcNow; redo.Clear();
        own = true; Style_(); own = false; still = Now(); Text = t; Under.Later(); Changed();
    }
    public void Undo_() { Swap(undo, redo); } public void Redo_() { Swap(redo, undo); }
    void Swap(Stack<State> from, Stack<State> to) { if (Composing || from.Count == 0) return; to.Push(Now()); var s = from.Pop(); Write(s.Text, s.At, s.Length); still = Now(); typing = false; Changed(); CaretIntoView(); }
    void ClearAcross() { if (Composing) return; int a = At, n = Length_; if (n > 0 && Read().Substring(a, n).Contains("\n")) Apply(Rules.Edit(Read(), a, n, "")); }
    public void ToggleList() { Focus(); Apply(Rules.List(Read(), At, Length_)); }
    public void Tick(int i) { var c = Rules.Tick(Read(), i); if (c == null) return; int a = At, n = Length_; var k = c.Value; Apply(new Change(k.At, k.Length, k.With, a, n)); Ticked(k.With == "☑"); }
    void Paste_() { string s = null; try { if (Clipboard.ContainsText()) s = Clipboard.GetText(); } catch { } if (!string.IsNullOrEmpty(s)) Insert(s); }
    public void Insert(string s) { Apply(Rules.Edit(Read(), At, Length_, s)); }
    bool Copy_() { int n = Length_; if (n == 0) return false; try { Clipboard.SetDataObject(Rules.ForCopy(Read().Substring(At, n)).Replace("\n", "\r\n"), true); return true; } catch { return false; } }

    void Command(object o, ExecutedRoutedEventArgs e) {
        var c = e.Command; if (c == ApplicationCommands.Copy) Copy_(); else if (c == ApplicationCommands.Cut) { if (Copy_()) Insert(""); } else if (c == ApplicationCommands.Paste) Paste_(); else if (c == ApplicationCommands.Undo) Undo_(); else if (c == ApplicationCommands.Redo) Redo_();
        else { var r = c as RoutedCommand; if (r == null || r.OwnerType != typeof(EditingCommands) || !(r.Name.StartsWith("Toggle") || r.Name.StartsWith("Align") || r.Name.Contains("FontSize") || r.Name.Contains("Indentation"))) return; }   // 粗體、置中這類一律不要
        e.Handled = true;
    }
    protected override void OnPreviewKeyDown(KeyEventArgs e) {
        // 選了好幾行、用輸入法打字：先照規則刪掉再組字
        if (e.Key == Key.ImeProcessed && (Keyboard.Modifiers & ~ModifierKeys.Shift) == 0) { var i = e.ImeProcessedKey; if (i >= Key.D0 && i <= Key.Z || i >= Key.Oem1 && i <= Key.Oem102) ClearAcross(); }
        if (!Press(e.Key, Keyboard.Modifiers)) base.OnPreviewKeyDown(e); else e.Handled = true;
    }
    /// 我們自己處理的鍵；回 false 就交給系統（輸入法用掉的鍵是 ImeProcessed，不會進來）
    public bool Press(Key k, ModifierKeys m) {
        if (Composing) return false; bool ctrl = m == ModifierKeys.Control, both = m == (ModifierKeys.Control | ModifierKeys.Shift); string s = Read(); int a = At, n = Length_; bool across = n > 0 && s.Substring(a, n).Contains("\n");
        if (k == Key.Enter && (m == 0 || m == ModifierKeys.Shift)) Apply(Rules.Enter(s, a, n, m == ModifierKeys.Shift));
        else if (k == Key.Space && (m == 0 || m == ModifierKeys.Shift)) Typed(" ");
        else if (k == Key.Back && (across || n == 0 && (a == 0 || a == Rules.LineStart(s, a) || a == Rules.LineStart(s, a) + 1 && Rules.IsMark(s[a - 1])))) { if (across) Apply(Rules.Edit(s, a, n, "")); else if (a > 0) Apply(Rules.Edit(s, a - 1, 1, "")); }
        else if (k == Key.Delete && m == 0 && (across || n == 0 && a < s.Length && s[a] == '\n')) Apply(Rules.Edit(s, a, across ? n : 1, ""));
        else if (k == Key.Z && ctrl) Undo_(); else if (k == Key.Y && ctrl || k == Key.Z && both) Redo_(); else if (k == Key.L && both) ToggleList(); else if (k == Key.U && both) Tick(a);
        else if (k == Key.Escape) Leave(); else if (k == Key.Tab) return true; else return false;
        return true;
    }

    // ── 圓圈 ──

    /// 每個待辦：行首的位置、圓的框（相對於自己的左上角）
    public List<KeyValuePair<int, Rect>> Rings() {
        var l = new List<KeyValuePair<int, Rect>>(); int i = 0;
        foreach (var p in Lines) {
            if (MarkOf(p) != "") { var r = p.ContentStart.GetCharacterRect(LogicalDirection.Forward); if (!r.IsEmpty) l.Add(new KeyValuePair<int, Rect>(i, new Rect(Left_, r.Top + r.Height / 2 - Ring / 2, Ring, Ring))); }
            i += MarkOf(p).Length + Of(p).Length + 1;
        }
        return l;
    }
    int RingAt(Point p) { foreach (var r in Rings()) { var b = r.Value; b.Inflate(5, 5.5); if (b.Contains(p)) return r.Key; } return -1; }
    protected override void OnPreviewMouseLeftButtonDown(MouseButtonEventArgs e) { int i = RingAt(e.GetPosition(this)); if (i >= 0) { Tick(i); e.Handled = true; } else base.OnPreviewMouseLeftButtonDown(e); }
    protected override void OnPreviewMouseMove(MouseEventArgs e) { Cursor = e.LeftButton == MouseButtonState.Released && RingAt(e.GetPosition(this)) >= 0 ? Cursors.Hand : Cursors.IBeam; base.OnPreviewMouseMove(e); }
}

/// 字後面的那一層：虛線、圓圈、捲動的位置
class Under : FrameworkElement {
    readonly Page page; bool waiting; public bool Bar;
    public Under(Page p) { page = p; IsHitTestVisible = false; ClipToBounds = true; }
    public void Later() { if (waiting) return; waiting = true; Dispatcher.BeginInvoke(DispatcherPriority.Loaded, new Action(() => { waiting = false; InvalidateVisual(); })); }
    protected override void OnRender(DrawingContext dc) {
        bool dark = page.Fur && page.Cat.Black; double w = ActualWidth, h = ActualHeight, off = page.VerticalOffset;
        if (page.Ruled) {
            var pen = new Pen(dark ? Shape.Grey(1, .2) : Shape.Grey(.1, page.Fur ? .2 : .17), 1) { DashStyle = new DashStyle(new[] { 3.5, 3.5 }, 0), DashCap = PenLineCap.Flat }; pen.Freeze();
            for (double y = Page.Top_ + Page.Row + 1.5 - off % Page.Row; y < h; y += Page.Row) dc.DrawLine(pen, new Point(Page.Left_ - 1, y), new Point(w - Page.Left_ + 1, y));
        }
        foreach (var r in page.Rings()) {
            var b = r.Value; if (b.Bottom < 0 || b.Top > h) continue; var c = new Point(b.X + b.Width / 2, b.Y + b.Height / 2);
            if (r.Key < page.Text.Length && page.Text[r.Key] == Rules.Done) {
                var k = page.Cat.CollarColor; k.A = (byte)(dark ? 204 : 153); dc.DrawEllipse(new SolidColorBrush(k), null, c, 7.5, 7.5);
                var g = new StreamGeometry(); using (var o = g.Open()) { o.BeginFigure(new Point(b.X + 4.3, c.Y + .2), false, false); o.LineTo(new Point(b.X + 6.7, c.Y + 2.7), true, true); o.LineTo(new Point(b.Right - 4.1, c.Y - 2.6), true, true); } dc.DrawGeometry(null, Shape.Line(Brushes.White, 1.7), g);
            } else dc.DrawEllipse(null, new Pen(dark ? Shape.Grey(1, .5) : Shape.Grey(.16, .36), 1.4), c, 6.8, 6.8);
        }
        if (page.Text == "" && !page.Composing) { var t = new FormattedText(T("write"), System.Globalization.CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, new Typeface(Words.Font, FontStyles.Normal, FontWeights.Normal, FontStretches.Normal), 14, dark ? Shape.Grey(1, .3) : Shape.Grey(.16, .3), VisualTreeHelper.GetDpi(this).PixelsPerDip); dc.DrawText(t, new Point(Page.Left_ + 1, Page.Top_ + Page.Row - t.Height)); }
        double all = page.ExtentHeight, see = page.ViewportHeight; if (Bar && all > see + 1 && see > 0) { double t = Math.Max(22, (h - 12) * see / all), y = 6 + (h - 12 - t) * off / Math.Max(1, all - see); dc.DrawRoundedRectangle(dark ? Shape.Grey(1, .35) : Shape.Grey(0, .22), null, new Rect(w - 8, y, 4, t), 2, 2); }
    }
}
