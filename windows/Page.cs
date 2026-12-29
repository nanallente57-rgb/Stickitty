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
    public const double Left_ = 13, Top_ = 5;
    public Cat Cat = Cat.All[0]; public bool Fur, Ruled; public string Face = ""; public double Big = Rules.Normal;
    /// 一行多高、待辦內縮多少、圓圈多大，都跟著字的大小。Base：字的底離一行的上緣多遠，系統照字型的比例擺
    public double Row { get { return Rules.Row(Big); } } public double Indent { get { return Big + 9; } } public double Ring { get { return Big + 1; } } public double Base { get { return Row * FontFamily.Baseline / FontFamily.LineSpacing; } }
    public Action Changed = () => { }, Leave = () => { }; public Action<bool> Ticked = b => { }; public Action<int> Grow = n => { };
    public string Text { get; private set; } public readonly Under Under;
    public bool Composing { get; private set; }
    /// 每個字的樣子（粗、斜、刪除線、螢光筆、底線），和 Text 一樣長；接下來打的字用 pen
    public int[] Looks { get; private set; } int pen;
    class State { public string Text; public int[] Looks; public List<Pic> Pics; public int At, Length; }
    readonly Stack<State> undo = new Stack<State>(), redo = new Stack<State>(); State still; bool own, typing; DateTime last;
    /// 圖片：內容、畫面上的圖、放圖的那一層（跟著字捲動）、每一行的下緣（從文字的左上角算）
    public List<Pic> Pics { get; private set; } = new List<Pic>(); public readonly List<Photo> Photos = new List<Photo>(); public readonly Canvas Over = new Canvas { ClipToBounds = true }; readonly Canvas shelf = new Canvas(); readonly TranslateTransform shift = new TranslateTransform(); List<double> lows = new List<double>(); string owner = "";
    /// 拖著圖時會落在第幾行下面、拉大小之前的樣子、佔滿之前多寬
    public int? Aim { get; private set; } List<Pic> before; readonly Dictionary<string, double> small = new Dictionary<string, double>(); public Action Grew = () => { };
    /// 在空白的地方點一下多出來的幾行：還沒寫字就不算數，bare 是點之前的樣子
    int loose; State bare; double? hit;
    bool Dark { get { return Fur && Cat.Black; } }
    public Brush Ink { get { return Dark ? Shape.Grey(1, .92) : Shape.Grey(.16, 1); } } public Brush Soft { get { return Dark ? Shape.Grey(1, .45) : Shape.Grey(.16, .42); } }

    public Page(string text, int[] looks, List<Pic> pics = null, string id = "") {
        owner = id; Pics = pics ?? Pics; Over.Children.Add(shelf); shelf.RenderTransform = shift; Under = new Under(this); Background = Brushes.Transparent; BorderThickness = new Thickness(0); Padding = new Thickness(Left_, Top_, Left_, Top_); FocusVisualStyle = null; IsUndoEnabled = false; AcceptsTab = false; IsDocumentEnabled = false;
        VerticalScrollBarVisibility = ScrollBarVisibility.Hidden; HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled; FontFamily = Words.Font; FontSize = 14; SpellCheck.SetIsEnabled(this, false); ContextMenu = null; ToolTip = null;
        Document = new FlowDocument { PagePadding = new Thickness(0), FontFamily = Words.Font, FontSize = 14, TextAlignment = TextAlignment.Left, IsOptimalParagraphEnabled = false, IsHyphenationEnabled = false }; Document.PagePadding = new Thickness(0); Loaded += delegate { Document.PagePadding = new Thickness(0, 0, 0, Document.PagePadding.Bottom); };
        System.Windows.Automation.AutomationProperties.SetName(this, T("content")); Text = ""; Looks = new int[0]; Write(text, looks, text.Length, 0); still = Now();
        CommandManager.AddPreviewExecutedHandler(this, Command); CommandManager.AddPreviewCanExecuteHandler(this, (s, e) => { if (e.Command == ApplicationCommands.Undo || e.Command == ApplicationCommands.Redo) { e.CanExecute = true; e.Handled = true; } });
        DataObject.AddPastingHandler(this, (s, e) => { e.CancelCommand(); Paste_(); });
        // 組字中先不動版面，選好字才整理
        TextCompositionManager.AddPreviewTextInputStartHandler(this, (s, e) => { Composing = e.TextComposition.CompositionText != ""; }); TextCompositionManager.AddPreviewTextInputUpdateHandler(this, (s, e) => { Composing = e.TextComposition.CompositionText != ""; Under.Later(); });
        PreviewTextInput += (s, e) => {
            Composing = false; if (!(e.TextComposition is FrameworkTextComposition)) { e.Handled = true; if (e.Text != "" && !char.IsControl(e.Text[0])) Typed(e.Text); return; }   // 系統會晚一點才把字放進去，打很快再按 Enter 順序會亂，所以自己放；輸入法選好的字還是系統放
            Dispatcher.BeginInvoke(DispatcherPriority.Input, new Action(Settle));
        };
        TextChanged += delegate { Settle(); }; SelectionChanged += delegate { if (!own && !Composing) { var n = Now(); if (n.Text == still.Text && (n.At != still.At || n.Length != still.Length)) { still = n; typing = false; Pick(); if (loose > 0 && n.At < n.Text.Length - loose) Dispatcher.BeginInvoke(DispatcherPriority.Input, new Action(Tidy)); } if (n.Length == 0) Pens.Hide(); else Pens.Refresh(); } };
        LostKeyboardFocus += delegate { Composing = false; Settle(); Tidy(); Under.Later(); Pens.Hide(); }; AddHandler(ScrollViewer.ScrollChangedEvent, new ScrollChangedEventHandler((s, e) => { if (e.VerticalChange != 0) Pens.Hide(); shift.Y = Top_ - VerticalOffset; Under.Later(); })); shift.X = Left_; shift.Y = Top_; SizeChanged += (s, e) => { Under.Later(); if (e.WidthChanged) Relay(); };
        Over.MouseWheel += (s, e) => { ScrollToVerticalOffset(VerticalOffset - e.Delta * .4); e.Handled = true; }; foreach (var x in new UIElement[] { this, Over }) { x.AllowDrop = true; x.PreviewDragEnter += Bring; x.PreviewDragOver += Bring; x.PreviewDragLeave += delegate { PointAt(null); }; x.PreviewDrop += Bring; }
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
    State Now() { int a = At; return new State { Text = Read(), Looks = Looks, Pics = Pics, At = a, Length = Math.Max(0, Index(Selection.End) - a) }; }
    public void Select(int at, int len) { Selection.Select(Pointer(at), Pointer(at + len)); }
    /// 換成這段文字；前後沒變的行原封不動
    void Write(string text, int[] looks, int at, int len) {
        own = true; BeginChange();
        try {
            looks = Plain(text, looks); var want = text.Split('\n'); var have = Lines.ToList(); var was = have.Select(p => MarkOf(p) + Of(p)).ToArray(); int[] x = Starts(was), y = Starts(want); int a = 0, b = 0;
            Func<int, int, bool> same = (i, j) => was[i] == want[j] && Enumerable.Range(0, want[j].Length).All(n => x[i] + n < Looks.Length && Looks[x[i] + n] == looks[y[j] + n]);
            while (a < have.Count && a < want.Length && same(a, a)) a++; while (b < have.Count - a && b < want.Length - a && same(have.Count - 1 - b, want.Length - 1 - b)) b++;
            Block after = b > 0 ? have[have.Count - b] : null; for (int i = a; i < have.Count - b; i++) Document.Blocks.Remove(have[i]);
            for (int i = a; i < want.Length - b; i++) { string s = want[i]; int m = s != "" && Rules.IsMark(s[0]) ? 1 : 0; var p = new Paragraph { Tag = m > 0 ? s.Substring(0, 1) : null }; Fill(p, s.Substring(m), looks, y[i] + m); if (after == null) Document.Blocks.Add(p); else Document.Blocks.InsertBefore(after, p); }
            Looks = looks; Style_(); Select(at, len);
        } finally { EndChange(); own = false; }
        Text = Read(); Pick(); Arrange(); Under.Later();
    }
    static int[] Starts(string[] l) { var o = new int[l.Length]; for (int i = 1; i < l.Length; i++) o[i] = o[i - 1] + l[i - 1].Length + 1; return o; }
    /// 換行和圓圈沒有樣子
    static int[] Plain(string t, int[] l) { var o = new int[t.Length]; for (int i = 0; i < o.Length && i < l.Length; i++) if (t[i] != '\n' && !((i == 0 || t[i - 1] == '\n') && Rules.IsMark(t[i]))) o[i] = l[i]; return o; }
    /// 一行字照粗、斜、刪除線切成幾段；螢光筆和底線不用切，由 Under 畫
    static void Fill(Paragraph p, string s, int[] l, int at) { p.Inlines.Clear(); for (int i = 0; i < s.Length;) { int e = i + 1, k = l[at + i] & Rules.Plain; while (e < s.Length && (l[at + e] & Rules.Plain) == k) e++; p.Inlines.Add(new Run(s.Substring(i, e - i)) { Tag = k }); i = e; } }
    static int Tag_(Run r) { return r.Tag is int ? (int)r.Tag : 0; }
    static bool Fits(Paragraph p, int[] l, int at) { foreach (var r in p.Inlines.OfType<Run>()) { int k = Tag_(r); foreach (char c in r.Text) if (at >= l.Length || (l[at++] & Rules.Plain) != k) return false; } return true; }
    /// 系統放進來的字，粗、斜可能和該有的不一樣：等輸入法放手再換好
    void Mend() {
        Func<bool> bad = () => { int i = 0; foreach (var p in Lines) { if (!Fits(p, Looks, i + MarkOf(p).Length)) return true; i += MarkOf(p).Length + Of(p).Length + 1; } return false; };
        if (bad()) Dispatcher.BeginInvoke(DispatcherPriority.Input, new Action(() => {
            if (own || Composing || Read() != Text || !bad()) return; int a = At, n = Length_, i = 0; own = true; BeginChange();
            try { foreach (var p in Lines.ToList()) { string s = Of(p); int m = MarkOf(p).Length; if (!Fits(p, Looks, i + m)) Fill(p, s, Looks, i + m); i += m + s.Length + 1; } Style_(); Select(a, n); } finally { EndChange(); own = false; } Under.Later();
        }));
    }
    /// 標題大一點；待辦內縮；做完的變淡、畫掉；粗、斜各自照每一段
    void Style_() {
        int title = Rules.TitleLength(Read()), n = 0; var gap = Gaps();
        foreach (var p in Lines) {
            string m = MarkOf(p); double low = n < gap.Length - 1 ? gap[n] : 0; bool big = n++ == 0 && title > 0, done = m == "☑";
            Put(p, Block.MarginProperty, new Thickness(m == "" ? 0 : Indent, 0, 0, 0)); Put(p, Block.PaddingProperty, new Thickness(0, 0, 0, low)); Put(p, Block.LineHeightProperty, Row); Put(p, Block.LineStackingStrategyProperty, LineStackingStrategy.BlockLineHeight); Put(p, Paragraph.TextIndentProperty, 0.0);
            Put(p, TextElement.FontSizeProperty, big ? Rules.Title(Big) : Big); Put(p, TextElement.FontWeightProperty, big ? FontWeights.SemiBold : FontWeights.Normal); Put(p, TextElement.ForegroundProperty, done ? Soft : Ink);
            foreach (var r in p.Inlines.OfType<Run>()) {
                int k = Tag_(r); Put(r, TextElement.FontWeightProperty, (k & Rules.Bold) != 0 ? big ? FontWeights.Black : FontWeights.Bold : big ? FontWeights.SemiBold : FontWeights.Normal); Put(r, TextElement.FontStyleProperty, (k & Rules.Slant) != 0 ? FontStyles.Italic : FontStyles.Normal);
                bool cut = done || (k & Rules.Struck) != 0; if ((r.TextDecorations != null && r.TextDecorations.Count > 0) != cut) r.TextDecorations = cut ? TextDecorations.Strikethrough : null;
            }
        }
    }
    static void Put(DependencyObject o, DependencyProperty p, object v) { if (!Equals(o.ReadLocalValue(p), v)) o.SetValue(p, v); }
    /// 換了語言：字型和唸出來的名字
    public void Speak() { FontFamily = Document.FontFamily = Faces.Of(Face); System.Windows.Automation.AutomationProperties.SetName(this, T("content")); foreach (var v in Photos) v.Speak(); Under.Later(); }
    /// 換貓、換紙、換字之後重新上色
    public void Dress() {
        var c = Cat.CollarColor; CaretBrush = Cat.Collar; SelectionBrush = Cat.Collar; SelectionOpacity = Dark ? .5 : .3; Foreground = Ink; own = true; var f = Faces.Of(Face); if (!Equals(FontFamily, f)) FontFamily = Document.FontFamily = f; FontSize = Document.FontSize = Big; foreach (var p in Lines) p.ClearValue(TextElement.ForegroundProperty); Style_(); own = false; foreach (var v in Photos) v.Hover(v.IsMouseOver); Relay(); Under.Later();
    }

    // ── 改動 ──

    void Keep(State s) { if (loose > 0) { loose = 0; undo.Push(bare); } undo.Push(s); redo.Clear(); }
    void Follow(State s, int at, int len, string with) { if (Pics.Any(p => p.Line != null)) Pics = Pics.Select(p => p.Line == null ? p : p.With(x => x.Line = Rules.Follow(p.Line.Value, s.Text, at, len, with))).ToList(); }
    public void Apply(Change c) {
        if (Composing) return; var was = Now(); string t = was.Text.Substring(0, c.At) + c.With + was.Text.Substring(c.At + c.Length); if (t == was.Text) { Select(c.Caret, c.Select); return; }
        Keep(was); Follow(was, c.At, c.Length, c.With); Write(t, With(was, c), c.Caret, c.Select); still = Now(); typing = false; Changed(); CaretIntoView();
    }
    int[] With(State s, Change c) { return s.Looks.Take(c.At).Concat(Rules.Carry(s.Text.Substring(c.At, c.Length), s.Looks.Skip(c.At).Take(c.Length).ToList(), c.With, pen)).Concat(s.Looks.Skip(c.At + c.Length)).ToArray(); }
    /// 打進來的字：連著打的算同一次復原
    void Typed(string s) {
        var was = Now(); var c = Rules.Edit(was.Text, was.At, was.Length, s); string t = was.Text.Substring(0, c.At) + c.With + was.Text.Substring(c.At + c.Length); if (!typing || (DateTime.UtcNow - last).TotalSeconds > 1.2) Keep(was); typing = true; last = DateTime.UtcNow; redo.Clear(); Follow(was, c.At, c.Length, c.With);
        Write(t, With(was, c), c.Caret, c.Select); still = Now(); Changed(); CaretIntoView();
    }
    void CaretIntoView() { Dispatcher.BeginInvoke(DispatcherPriority.Loaded, new Action(() => { var r = CaretPosition.GetCharacterRect(LogicalDirection.Forward); if (r.Bottom > ActualHeight - 6) ScrollToVerticalOffset(VerticalOffset + r.Bottom - ActualHeight + Top_ + 4); else if (r.Top < 0) ScrollToVerticalOffset(VerticalOffset + r.Top - 4); })); }
    /// 系統自己改完字之後：記到復原裡、整理樣子
    void Settle() {
        if (own) return; if (Composing) { Under.Later(); return; }
        if (!Lines.Any()) { Write("", new int[0], 0, 0); }
        string t = Read(); if (t == still.Text) { Text = t; Under.Later(); return; }
        if (!typing || (DateTime.UtcNow - last).TotalSeconds > 1.2) Keep(still); typing = true; last = DateTime.UtcNow; redo.Clear();
        // 哪一段是新的：游標後面沒變的不算，前面沒變的也不算
        string o = still.Text; int e = 0, b = 0, most = Math.Min(o.Length, t.Length), tail = Math.Min(most, t.Length - At); while (e < tail && o[o.Length - 1 - e] == t[t.Length - 1 - e]) e++; while (b < most - e && o[b] == t[b]) b++;
        Looks = Plain(t, still.Looks.Take(b).Concat(Enumerable.Repeat(pen, t.Length - b - e)).Concat(still.Looks.Skip(o.Length - e)).ToArray());
        Follow(still, b, o.Length - b - e, t.Substring(b, t.Length - b - e)); own = true; Style_(); own = false; still = Now(); Text = t; Pick(); Mend(); Arrange(); Under.Later(); Changed();
    }
    public void Undo_() { Swap(undo, redo); } public void Redo_() { Swap(redo, undo); }
    void Swap(Stack<State> from, Stack<State> to) { if (Composing) return; if (loose > 0) { Tidy(); if (from == undo) return; } if (from.Count == 0) return; to.Push(Now()); var s = from.Pop(); Pics = s.Pics.Where(p => global::Pics.There(p.File)).ToList(); Write(s.Text, s.Looks, s.At, s.Length); still = Now(); typing = false; Changed(); CaretIntoView(); }
    void ClearAcross() { if (Composing) return; int a = At, n = Length_; if (n > 0 && Read().Substring(a, n).Contains("\n")) Apply(Rules.Edit(Read(), a, n, "")); }
    public void ToggleList() { Focus(); Apply(Rules.List(Read(), At, Length_)); }
    public void Tick(int i) { var c = Rules.Tick(Read(), i); if (c == null) return; int a = At, n = Length_; var k = c.Value; Apply(new Change(k.At, k.Length, k.With, a, n)); Ticked(k.With == "☑"); }
    void Paste_() { IDataObject d = null; try { d = Clipboard.GetDataObject(); } catch { } if (d != null) { var l = global::Pics.Read(d); if (l.Count > 0) { Add(l); return; } } string s = null; try { if (Clipboard.ContainsText()) s = Clipboard.GetText(); } catch { } if (!string.IsNullOrEmpty(s)) Insert(s); }
    public void Insert(string s) { Apply(Rules.Edit(Read(), At, Length_, s)); }
    bool Copy_() { int n = Length_; if (n == 0) return false; try { Clipboard.SetDataObject(Rules.ForCopy(Read().Substring(At, n)).Replace("\n", "\r\n"), true); return true; } catch { return false; } }

    // ── 粗、斜、刪除線、螢光筆、底線 ──

    /// 接下來打的字照前一個字的樣子；在行首就照後面那個字
    void Pick() {
        string t = Text; int a = At, i = Length_ > 0 || a == 0 || t[a - 1] == '\n' || Rules.IsMark(t[a - 1]) && a - 1 == Rules.LineStart(t, a - 1) ? a : a - 1; pen = i < Looks.Length ? Looks[i] : 0;
    }
    IEnumerable<int> Chosen() { int a = At, n = Length_; string t = Text; return Enumerable.Range(a, n).Where(i => t[i] != '\n' && !(Rules.IsMark(t[i]) && i == Rules.LineStart(t, i))); }
    /// 選到的字共同的樣子；沒選字就是接下來要打的樣子
    public int Worn { get {
        if (Length_ == 0) return pen; int? all = null; foreach (int i in Chosen()) { int k = Looks[i]; if (all == null) all = k; else { int a = all.Value; all = a & k & Rules.Plain | (Rules.MarkOf(a) == Rules.MarkOf(k) ? a & 28 : 0) | (Rules.UnderOf(a) == Rules.UnderOf(k) ? a & 224 : 0); } } return all ?? 0;
    } }
    /// 哪一枝筆：bold、slant、strike，或 mark、under 加上第幾種顏色。已經是這樣就拿掉；沒選字的話，從下一個字開始
    public void Wear(string w, int n = 0) {
        if (Composing) return; int now = Worn; Func<int, int> f;
        if (w == "bold") f = k => (now & Rules.Bold) == 0 ? k | Rules.Bold : k & ~Rules.Bold; else if (w == "slant") f = k => (now & Rules.Slant) == 0 ? k | Rules.Slant : k & ~Rules.Slant; else if (w == "strike") f = k => (now & Rules.Struck) == 0 ? k | Rules.Struck : k & ~Rules.Struck;
        else { Prefs.Set(w, n + ""); if (w == "mark") f = k => Rules.Marked(k, Rules.MarkOf(now) == n ? 0 : n); else f = k => Rules.Undered(k, Rules.UnderOf(now) == n ? 0 : n); }
        if (Length_ == 0) { pen = f(pen); return; }
        var was = Now(); var l = (int[])Looks.Clone(); foreach (int i in Chosen()) l[i] = f(l[i]); if (l.SequenceEqual(Looks)) return; Keep(was); Write(was.Text, l, was.At, was.Length); still = Now(); typing = false; Changed(); Pens.Refresh();
    }
    /// 快速鍵用上次的顏色；已經有別的顏色就拿掉
    public void Toggle(string w) { int k = Worn, n = w == "mark" ? Rules.MarkOf(k) : Rules.UnderOf(k); if (n == 0 && !int.TryParse(Prefs.Get(w, "1"), out n)) n = 1; Wear(w, Math.Min(4, Math.Max(1, n))); }

    void Command(object o, ExecutedRoutedEventArgs e) {
        var c = e.Command; if (c == ApplicationCommands.Copy) Copy_(); else if (c == ApplicationCommands.Cut) { if (Copy_()) Insert(""); } else if (c == ApplicationCommands.Paste) Paste_(); else if (c == ApplicationCommands.Undo) Undo_(); else if (c == ApplicationCommands.Redo) Redo_();
        else { var r = c as RoutedCommand; if (r == null || r.OwnerType != typeof(EditingCommands) || !(r.Name.StartsWith("Toggle") || r.Name.StartsWith("Align") || r.Name.Contains("FontSize") || r.Name.Contains("Indentation"))) return; }   // 系統自己的粗體、置中這類一律不要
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
        else if (k == Key.B && ctrl) Wear("bold"); else if (k == Key.I && ctrl) Wear("slant"); else if (k == Key.U && ctrl) Toggle("under"); else if (k == Key.H && both) Toggle("mark"); else if (k == Key.X && both) Wear("strike");
        else if ((k == Key.OemPlus || k == Key.Add) && (ctrl || both)) Grow(1); else if ((k == Key.OemMinus || k == Key.Subtract) && ctrl) Grow(-1); else if ((k == Key.D0 || k == Key.NumPad0) && ctrl) Grow(0);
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
    /// 這幾個字在畫面上佔的地方，一行一塊
    public List<Rect> Boxes(int at, int len) {
        var l = new List<Rect>(); TextPointer s = Pointer(at), end = Pointer(at + len);
        for (int i = 0; i < 500 && s != null && s.CompareTo(end) < 0; i++) {
            var next = s.GetLineStartPosition(1); var e = next == null || next.CompareTo(end) > 0 || next.CompareTo(s) <= 0 ? end : next; Rect a = s.GetCharacterRect(LogicalDirection.Forward), b = e.GetCharacterRect(LogicalDirection.Backward);
            if (!a.IsEmpty && !b.IsEmpty && b.Right > a.Left) l.Add(new Rect(a.Left, a.Top, b.Right - a.Left, a.Height)); if (e == end) break; s = e;
        }
        return l;
    }
    int RingAt(Point p) { foreach (var r in Rings()) { var b = r.Value; b.Inflate(5, 5.5); if (b.Contains(p)) return r.Key; } return -1; }
    /// 用滑鼠選好字，筆就在旁邊
    protected override void OnPreviewMouseLeftButtonUp(MouseButtonEventArgs e) { base.OnPreviewMouseLeftButtonUp(e); double? y = hit; hit = null; Dispatcher.BeginInvoke(DispatcherPriority.Input, new Action(() => { if (Composing || !IsKeyboardFocusWithin) return; if (Length_ > 0) Pens.Show(this); else if (y != null) Reach(y.Value); })); }
    protected override void OnPreviewMouseLeftButtonDown(MouseButtonEventArgs e) { Pens.Hide(); var p = e.GetPosition(this); int i = RingAt(p); hit = null; if (i >= 0) { Tick(i); e.Handled = true; return; } if (e.ClickCount == 1) hit = p.Y + VerticalOffset - Top_; Tidy(); base.OnPreviewMouseLeftButtonDown(e); }
    protected override void OnPreviewMouseMove(MouseEventArgs e) { Cursor = e.LeftButton == MouseButtonState.Released && RingAt(e.GetPosition(this)) >= 0 ? Cursors.Hand : Cursors.IBeam; base.OnPreviewMouseMove(e); }

    // ── 點哪一行就寫哪一行 ──

    /// 點在最後一行下面：補幾行空的，游標就在點的那一行。空白、又沒有虛線的便簽從第一行寫起
    public void Reach(double y) {
        string s = Read(); if (Composing || s == "" && !Ruled) return; int n = (int)Math.Ceiling((y - End) / Row); if (n <= 0) return;
        bare = Now(); loose = n; Write(s + new string('\n', n), Looks, s.Length + n, 0); still = Now(); typing = false; CaretIntoView();
    }
    /// 補出來的空行沒用到，就當作沒點過
    public void Tidy() {
        if (loose == 0 || Composing) return; int n = Read().Length - loose, a = Math.Min(At, n), e = Math.Min(At + Length_, n); loose = 0; Write(bare.Text, bare.Looks, a, e - a); still = Now(); typing = false;
    }

    // ── 圖片：放在哪一行、佔幾行。位置從文字的左上角算 ──

    /// 文字有多寬
    public double Wide { get { return Math.Max(Rules.PicLeast, ActualWidth - Left_ * 2); } }
    /// 便簽比圖窄的時候，圖跟著縮
    Size_ SizeOf(Pic p) { double k = Math.Min(1, Wide / Math.Max(1, p.W)); return new Size_(p.W * k, p.H * k); }
    List<Pic> Pinned(int n, int last) { return Pics.Where(p => p.Line != null && Math.Min(p.Line.Value, last) == n).ToList(); }
    /// 每一行下面要留多高
    double[] Gaps() { int c = Lines.Count(), rows; var o = new double[c]; if (Pics.Count > 0 && ActualWidth > 0) for (int n = 0; n < c; n++) { var l = Pinned(n, c - 1); if (l.Count > 0) { Rules.Flow(l.Select(SizeOf).ToList(), Wide, Row, out rows); o[n] = rows * Row; } } return o; }
    /// 每一行文字的下緣（不含圖）
    List<double> Lows() { return Lines.Select(p => { bool none = Of(p) == ""; var r = (none ? p.ContentStart : p.ContentEnd).GetCharacterRect(none ? LogicalDirection.Forward : LogicalDirection.Backward); return (Math.Floor((r.Top + r.Height / 2 + VerticalOffset - Top_) / Row) + 1) * Row; }).ToList(); }
    /// 最後一行（含下面的圖）的下緣
    public double End { get { UpdateLayout(); return Lows().Last() + Gaps().Last(); } }
    bool relaying;
    /// 等版面好了，再重新留位子
    public void Relay() { if (relaying || Pics.Count == 0) return; relaying = true; Dispatcher.BeginInvoke(DispatcherPriority.Render, new Action(() => { relaying = false; own = true; Style_(); own = false; Arrange(); })); }
    void Arrange() {
        foreach (var v in Photos.Where(v => !Pics.Any(p => p.File == v.Pic.File)).ToList()) { Photos.Remove(v); shelf.Children.Remove(v); } double spare = 0;
        if (Pics.Count > 0) {
            if (ActualWidth < 30 || !IsVisible) return; UpdateLayout(); lows = Lows(); int last = lows.Count - 1, rows; double low = 0;
            for (int n = 0; n <= last; n++) { var g = Pinned(n, last); if (g.Count == 0) continue; var z = g.Select(SizeOf).ToList(); var at = Rules.Flow(z, Wide, Row, out rows); for (int k = 0; k < g.Count; k++) Put(g[k], new Rect(at[k].X, lows[n] + at[k].Y, z[k].W, z[k].H)); low = Math.Max(low, lows[n] + rows * Row); }
            foreach (var p in Pics.Where(p => p.Line == null)) { var z = SizeOf(p); var r = new Rect(Math.Min(Math.Max(0, p.X), Wide - z.W), Math.Max(0, p.Y), z.W, z.H); Put(p, r); low = Math.Max(low, r.Bottom + 4); }
            spare = Math.Max(0, low - lows[last]);
        }
        if (Document.PagePadding.Bottom != spare) { own = true; Document.PagePadding = new Thickness(0, 0, 0, spare); own = false; UpdateLayout(); }   // 最後一行下面的圖、拿下釘子的圖，用紙的下緣留位子，才捲得到
    }
    void Put(Pic p, Rect r) { var v = Photos.FirstOrDefault(x => x.Pic.File == p.File); if (v == null) { v = new Photo(this, p); Photos.Add(v); shelf.Children.Add(v); } v.Pic = p; v.Put(r); }

    /// 圖有變動：可以復原
    void Set(List<Pic> now, List<Pic> was = null) {
        was = was ?? Pics; if (now.Count == was.Count && now.Zip(was, (a, b) => a.Same(b)).All(x => x)) { Pics = now; Again(); return; }
        foreach (var p in was) if (!now.Any(q => q.File == p.File)) global::Pics.Touch(p.File); Pics = was; Keep(Now()); Pics = now; Again(); still = Now(); typing = false; Changed();
    }
    void Again() { own = true; Style_(); own = false; Arrange(); Under.Later(); }
    void Edit(Photo v, Action<Pic> f) { Set(Pics.Select(p => p.File == v.Pic.File ? p.With(f) : p).ToList()); }
    /// 放幾張圖進來：釘在 line 那一行下面，沒說就是游標這一行
    public bool Add(List<Func<System.Windows.Media.Imaging.BitmapSource>> s, int? line = null) {
        int n = line ?? Read().Take(At + Length_).Count(c => c == '\n'); var l = Pics.ToList();
        foreach (var x in s) { Pic k = null; try { k = global::Pics.Keep(x(), owner); } catch { } if (k == null) continue; double w = Math.Max(Rules.PicLeast, Math.Min(s.Count > 1 ? (Wide - Rules.PicGap) / 2 : Wide, Math.Min(k.W / 2, 180 * k.W / k.H))); l.Add(k.With(p => { p.H = w * k.H / k.W; p.W = w; p.Line = n; })); }
        if (l.Count == Pics.Count) { System.Media.SystemSounds.Beep.Play(); return false; } string now = l.Last().File; Set(l); Grew(); Show_(Photos.FirstOrDefault(v => v.Pic.File == now)); return true;   // 讀不懂的圖（例如少了 HEIC 的解碼器）就嗶一聲
    }
    void Show_(Photo v) { if (v == null) return; UpdateLayout(); double top = v.Box.Top + Top_ - 14, low = v.Box.Bottom + Top_ + 8; if (low > VerticalOffset + ActualHeight) ScrollToVerticalOffset(low - ActualHeight); else if (top < VerticalOffset) ScrollToVerticalOffset(Math.Max(0, top)); }
    public void Remove(Photo v) { Set(Pics.Where(p => p.File != v.Pic.File).ToList()); }
    /// 拿下釘子：留在原地，下面的字補上來。再點一下釘回最近的一行
    public void Pin(Photo v) { var r = v.Box; Edit(v, p => { if (p.Line == null) { p.Line = Near(r.Top); p.X = p.Y = 0; } else { p.Line = null; p.W = r.Width; p.H = r.Height; p.X = r.X; p.Y = r.Y; } }); }
    int Near(double y) { int o = 0; for (int i = 1; i < lows.Count; i++) if (Math.Abs(lows[i] - y) < Math.Abs(lows[o] - y)) o = i; return o; }
    public void Resize(Photo v, double w) { before = before ?? Pics; Pics = Pics.Select(p => p.File == v.Pic.File ? p.With(q => { q.H = q.H * w / q.W; q.W = w; }) : p).ToList(); Again(); }
    /// 拉完了：從原本的大小算一步，才能一次復原
    public void Resized(Photo v) { var was = before; before = null; if (was != null) Set(Pics, was); }
    /// 按兩下：佔滿寬度；已經滿了就回到剛剛的大小
    public void Widen(Photo v) { string f = v.Pic.File; double w; if (v.Pic.W >= Wide - 1) { if (!small.TryGetValue(f, out w)) w = Wide / 2; } else { small[f] = v.Pic.W; w = Wide; } Edit(v, p => { p.H = p.H * w / p.W; p.W = w; if (p.Line == null) p.X = Math.Min(p.X, Wide - w); }); }
    public double Lands { get { return Top_ - VerticalOffset + (Aim < lows.Count ? lows[Aim.Value] : 0) + 1; } }
    void PointAt(int? n) { if (Aim != n) { Aim = n; Under.InvalidateVisual(); } }
    /// 拖著走。釘著的圖會換到別行，畫一條線告訴你放開會在哪一行下面
    public void Carry(Photo v, Point p) {
        var z = v.Box; double low = Math.Max(lows.LastOrDefault(), VerticalOffset + ActualHeight - Top_) - z.Height * .4; Canvas.SetLeft(v, Math.Min(Math.Max(0, p.X), Wide - z.Width)); Canvas.SetTop(v, Math.Min(Math.Max(0, p.Y), Math.Max(0, low))); PointAt(v.Pic.Line == null ? (int?)null : Near(v.Box.Top)); if (v.Pic.Line != null) v.Opacity = .8;
    }
    public void Land(Photo v) {
        var r = v.Box; v.Opacity = 1; int? n = Aim; PointAt(null); if (n == null) { Edit(v, p => { p.W = r.Width; p.H = r.Height; p.X = r.X; p.Y = r.Y; }); return; }
        var l = Pics.ToList(); int i = l.FindIndex(p => p.File == v.Pic.File); if (i < 0) return; var q = l[i].With(p => p.Line = n); l.RemoveAt(i); int at = l.FindIndex(p => p.Line == n && Photos.Any(x => x.Pic.File == p.File && x.Box.X + x.Box.Width / 2 > r.X + r.Width / 2)); l.Insert(at < 0 ? l.Count : at, q); Set(l);   // 同一行有好幾張，照左右排
    }
    /// 從別的地方拖圖進來
    void Bring(object o, DragEventArgs e) {
        e.Handled = true; bool ok = !Composing && global::Pics.Any(e.Data); e.Effects = ok ? e.AllowedEffects & DragDropEffects.Copy : DragDropEffects.None; if (!ok) return; if (lows.Count != Lines.Count()) lows = Lows();
        int n = Near(e.GetPosition(this).Y + VerticalOffset - Top_); if (e.RoutedEvent != PreviewDropEvent) { PointAt(n); return; } PointAt(null); var l = global::Pics.Read(e.Data); if (l.Count > 0) Add(l, n);
    }
    /// 全部拷貝。有圖的話文字和圖一起；只有一張圖就只拷貝那張
    public bool CopyAll() {
        try {
            if (Text.All(char.IsWhiteSpace) && Pics.Count == 1) { Clipboard.SetImage(global::Pics.Image(Pics[0].File, 0)); return true; } var d = new DataObject(); string t = loose > 0 ? bare.Text : Text; d.SetText(Rules.ForCopy(t).Replace("\n", "\r\n"), TextDataFormat.UnicodeText);
            if (Pics.Count > 0) { int last = t.Count(c => c == '\n'); d.SetText(global::Pics.Rich(t, n => Pinned(n, last), Pics.Where(p => p.Line == null)), TextDataFormat.Rtf); } Clipboard.SetDataObject(d, true); return true;
        } catch { return false; }   // 別的程式正佔著剪貼簿
    }
}

/// 字後面的那一層：螢光筆、底線、虛線、圓圈、捲動的位置、拖著的圖會落在哪裡
class Under : FrameworkElement {
    readonly Page page; bool waiting; public bool Bar;
    public Under(Page p) { page = p; IsHitTestVisible = false; ClipToBounds = true; }
    public void Later() { if (waiting) return; waiting = true; Dispatcher.BeginInvoke(DispatcherPriority.Loaded, new Action(() => { waiting = false; InvalidateVisual(); })); }
    protected override void OnRender(DrawingContext dc) {
        bool dark = page.Fur && page.Cat.Black; double w = ActualWidth, h = ActualHeight, off = page.VerticalOffset;
        double row = page.Row, big = page.Big, k15 = page.Ring / 15, low = page.Base; Strokes(dc, dark, h, big);
        if (page.Ruled) {
            var pen = new Pen(dark ? Shape.Grey(1, .2) : Shape.Grey(.1, page.Fur ? .2 : .17), 1) { DashStyle = new DashStyle(new[] { 3.5, 3.5 }, 0), DashCap = PenLineCap.Flat }; pen.Freeze();
            for (double y = Page.Top_ + low + row - 1.5 - Rules.Base(big) - off % row; y < h; y += row) dc.DrawLine(pen, new Point(Page.Left_ - 1, y), new Point(w - Page.Left_ + 1, y));
        }
        foreach (var r in page.Rings()) {
            var b = r.Value; if (b.Bottom < 0 || b.Top > h) continue; var c = new Point(b.X + b.Width / 2, b.Y + b.Height / 2);
            if (r.Key < page.Text.Length && page.Text[r.Key] == Rules.Done) {
                var k = page.Cat.CollarColor; k.A = (byte)(dark ? 204 : 153); dc.DrawEllipse(new SolidColorBrush(k), null, c, b.Width / 2, b.Width / 2);
                var g = new StreamGeometry(); using (var o = g.Open()) { o.BeginFigure(new Point(b.X + 4.3 * k15, c.Y + .2 * k15), false, false); o.LineTo(new Point(b.X + 6.7 * k15, c.Y + 2.7 * k15), true, true); o.LineTo(new Point(b.Right - 4.1 * k15, c.Y - 2.6 * k15), true, true); } dc.DrawGeometry(null, Shape.Line(Brushes.White, 1.7 * k15), g);
            } else dc.DrawEllipse(null, new Pen(dark ? Shape.Grey(1, .5) : Shape.Grey(.16, .36), 1.4 * k15), c, b.Width / 2 - .7, b.Width / 2 - .7);
        }
        if (page.Text == "" && !page.Composing) { var t = new FormattedText(T("write"), System.Globalization.CultureInfo.CurrentUICulture, FlowDirection.LeftToRight, new Typeface(page.FontFamily, FontStyles.Normal, FontWeights.Normal, FontStretches.Normal), big, dark ? Shape.Grey(1, .3) : Shape.Grey(.16, .3), VisualTreeHelper.GetDpi(this).PixelsPerDip); dc.DrawText(t, new Point(Page.Left_ + 1, Page.Top_ + low - t.Baseline)); }
        if (page.Aim != null) { double y = page.Lands; dc.DrawLine(Shape.Line(page.Cat.Collar, 2.5), new Point(Page.Left_, y), new Point(w - Page.Left_, y)); }
        double all = page.ExtentHeight, see = page.ViewportHeight; if (Bar && all > see + 1 && see > 0) { double t = Math.Max(22, (h - 12) * see / all), y = 6 + (h - 12 - t) * off / Math.Max(1, all - see); dc.DrawRoundedRectangle(dark ? Shape.Grey(1, .35) : Shape.Grey(0, .22), null, new Rect(w - 8, y, 4, t), 2, 2); }
    }
    /// 螢光筆和底線畫在字的後面，像筆塗上去的
    void Strokes(DrawingContext dc, bool dark, double h, double big) {
        var l = page.Looks; int head = Rules.TitleLength(page.Text); double up = page.FontFamily.Baseline / page.FontFamily.LineSpacing; if (page.Composing || page.Text.Length != l.Length) return;   // 組字的時候字和樣子暫時對不上，選好字馬上補
        foreach (bool mark in new[] { true, false }) for (int i = 0; i < l.Length;) {
            int n = mark ? Rules.MarkOf(l[i]) : Rules.UnderOf(l[i]), e = i + 1; while (e < l.Length && (mark ? Rules.MarkOf(l[e]) : Rules.UnderOf(l[e])) == n) e++;
            if (n > 0) foreach (var b in page.Boxes(i, e - i)) {
                if (b.Bottom < 0 || b.Top > h) continue; double y = b.Top + b.Height * up, z = i < head ? Rules.Title(big) : big;   // y：這幾個字的底，從字自己的外框算，每種字體才會一樣準
                if (mark) { var c = Pens.Marks[n - 1]; c.A = (byte)(dark ? 128 : 184); dc.DrawRoundedRectangle(new SolidColorBrush(c), null, new Rect(b.X - 1.5, y - z * .98, b.Width + 3, z * 1.22), 3.5, 3.5); }
                else dc.DrawLine(Shape.Line(new SolidColorBrush(Pens.Unders[n - 1]), big / 7), new Point(b.X + 1, y + z * .32), new Point(Math.Max(b.X + 1, b.Right - 1), y + z * .32));
            }
            i = e;
        }
    }
}
