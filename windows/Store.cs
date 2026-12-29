using System;
using static Words;
using System.Collections;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using System.Web.Script.Serialization;
using System.Windows;
using System.Windows.Threading;

/// 一張便簽，一個 JSON 檔。格式見 shared/note-format.md，和 Mac 版互通
class Note {
    public string Id = Guid.NewGuid().ToString(), Text = "", CatId = "white", Look = "card"; public bool Lines, Top = true, Folded;
    public double Alpha = 1, X, Y, W = 250, H = 218; public DateTime Made = DateTime.UtcNow, Changed = DateTime.UtcNow; public DateTime? Gone;
    public List<Run_> Styles = new List<Run_>(); public string Font = ""; public double Size = Rules.Normal; public List<Pic> Pictures = new List<Pic>(); public Seat Line;   // 粗、斜、刪除線、螢光筆、底線；整張的字體和大小；圖片（圖檔放在同一個資料夾）；和哪幾隻靠在一起
    public bool Fur { get { return Look == "fur"; } } public Cat Cat { get { return Cat.Of(CatId); } }
    /// 清單、提示裡叫什麼：第一行字；只有圖就叫圖片
    public string Name { get { string t; int a, b; Rules.Sum(Text, out t, out a, out b); return t != "" ? t : Pictures.Count == 0 ? T("blank") : T("picture"); } }
    public bool Empty { get { return Pictures.Count == 0 && Text.All(c => char.IsWhiteSpace(c) || Rules.IsMark(c)); } }
    static string When(DateTime d) { return d.ToUniversalTime().ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", CultureInfo.InvariantCulture); }
    public string Json() {
        var d = new Dictionary<string, object> { { "id", Id }, { "text", Text }, { "cat", CatId }, { "look", Look }, { "lines", Lines }, { "alpha", Alpha }, { "top", Top }, { "folded", Folded }, { "x", X }, { "y", Y }, { "w", W }, { "h", H }, { "made", When(Made) }, { "changed", When(Changed) } };
        d["styles"] = Styles.Select(r => new Dictionary<string, object> { { "at", r.At }, { "len", r.Len }, { "as", r.Look } }).ToArray(); d["font"] = Font; d["size"] = Size; if (Line != null) d["line"] = new Dictionary<string, object> { { "id", Line.Id }, { "col", Line.At.C }, { "row", Line.At.R }, { "x", Line.X }, { "y", Line.Y } };
        d["pictures"] = Pictures.Select(p => { var o = new Dictionary<string, object> { { "file", p.File }, { "w", p.W }, { "h", p.H }, { "x", p.X }, { "y", p.Y } }; if (p.Line != null) o["under"] = p.Line.Value; return o; }).ToArray();
        if (Gone != null) d["gone"] = When(Gone.Value); return new JavaScriptSerializer { MaxJsonLength = int.MaxValue }.Serialize(d);
    }
    public static Note From(string s) {
        var d = (Dictionary<string, object>)new JavaScriptSerializer { MaxJsonLength = int.MaxValue }.DeserializeObject(s); var n = new Note { Id = (string)d["id"], Text = ((string)d["text"]).Replace("\r\n", "\n") };
        Func<string, object, object> get = (k, v) => { object o; return d.TryGetValue(k, out o) && o != null ? o : v; }; Func<string, double, double> num = (k, v) => { try { return Convert.ToDouble(get(k, v), CultureInfo.InvariantCulture); } catch { return v; } };
        Func<string, bool, bool> yes = (k, v) => { var o = get(k, v); return o is bool ? (bool)o : v; }; Func<string, DateTime, DateTime> when = (k, v) => { DateTime t; return DateTime.TryParse(get(k, "") as string, CultureInfo.InvariantCulture, DateTimeStyles.AdjustToUniversal | DateTimeStyles.AssumeUniversal, out t) ? t : v; };
        n.CatId = Cat.Of(get("cat", "") as string).Id; n.Look = get("look", "card") as string == "fur" ? "fur" : "card"; n.Lines = yes("lines", false); n.Top = yes("top", true); n.Folded = yes("folded", false); n.Alpha = Math.Min(1, Math.Max(LongCat.Least, num("alpha", 1)));
        n.X = num("x", 0); n.Y = num("y", 0); n.W = num("w", 250); n.H = num("h", 218); n.Made = when("made", n.Made); n.Changed = when("changed", n.Changed); if (d.ContainsKey("gone") && d["gone"] != null) n.Gone = when("gone", DateTime.UtcNow);
        n.Font = get("font", "") as string ?? ""; n.Size = Math.Min(60, Math.Max(8, num("size", Rules.Normal)));
        try { n.Styles = ((IEnumerable)get("styles", new object[0])).Cast<Dictionary<string, object>>().Select(x => new Run_(Convert.ToInt32(x["at"]), Convert.ToInt32(x["len"]), (string)x["as"])).ToList(); } catch { }
        Func<object, double> real = v => Convert.ToDouble(v, CultureInfo.InvariantCulture); Func<object, int> near = v => Math.Min(9999, Math.Max(-9999, Convert.ToInt32(v)));
        try { n.Pictures = ((IEnumerable)get("pictures", new object[0])).Cast<Dictionary<string, object>>().Select(x => new Pic { File = (string)x["file"], W = real(x["w"]), H = real(x["h"]), X = real(x["x"]), Y = real(x["y"]), Line = x.ContainsKey("under") && x["under"] != null ? Convert.ToInt32(x["under"]) : (int?)null }).Where(p => p.File.StartsWith(n.Id + ".", StringComparison.Ordinal) && p.File.IndexOfAny(new[] { '/', '\\', ':' }) < 0 && p.W >= 1 && p.H >= 1 && p.W < 9999 && p.H < 9999).ToList(); } catch { }
        // 1.1 還沒公開時的試用版只有一排、一列：seat 是第幾個
        try { var x = get("line", null) as Dictionary<string, object>; if (x != null) n.Line = new Seat { Id = (string)x["id"], At = x.ContainsKey("seat") ? (string)x["way"] == "row" ? new Cell(near(x["seat"]), 0) : new Cell(0, near(x["seat"])) : new Cell(near(x["col"]), near(x["row"])), X = real(x["x"]), Y = real(x["y"]) }; } catch { }
        return n;
    }
}

/// 便簽上的一張圖。Line 有數字＝釘在那一行（0 起算）下面，自己佔幾行；null＝拿下釘子，放在 X、Y，不佔行
class Pic {
    public string File; public double W, H, X, Y; public int? Line; public Pic With(Action<Pic> f) { var p = (Pic)MemberwiseClone(); f(p); return p; }
    public bool Same(Pic o) { return File == o.File && W == o.W && H == o.H && X == o.X && Y == o.Y && Line == o.Line; }
}
/// 靠在一起的一群：Id 是哪一群，At 是第幾格，X、Y 是這一格的左上角
class Seat { public string Id; public Cell At; public double X, Y; }

static class Store {
    public static readonly string Home = App.Elsewhere ?? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Stickitty"), Folder = Path.Combine(Home, "Notes");
    public static readonly List<Note> Notes = new List<Note>();
    public static List<Note> Shown { get { return Notes.Where(n => n.Gone == null).OrderBy(n => n.Made).ToList(); } }
    public static List<Note> Bin { get { return Notes.Where(n => n.Gone != null).OrderByDescending(n => n.Gone).ToList(); } }
    static readonly HashSet<string> waiting = new HashSet<string>(); static DispatcherTimer timer; static bool told;
    static string At(Note n) { return Path.Combine(Folder, n.Id + ".json"); }

    /// 讀不懂的檔案留在原地不動
    public static void Load() {
        Directory.CreateDirectory(Folder); Notes.Clear();
        foreach (string t in Directory.GetFiles(Folder, "*.tmp")) Tidy(t);
        foreach (string f in Directory.GetFiles(Folder, "*.json")) try { var n = Note.From(File.ReadAllText(f)); if (n.Id + ".json" == Path.GetFileName(f)) Notes.Add(n); } catch { }
        Sweep(); Stray(); Hourly.Tick += delegate { Sweep(); Stray(); }; Hourly.Start();
    }
    static bool Image(string f) { return f.EndsWith(".jpg") || f.EndsWith(".png"); }
    /// 沒有便簽在用的圖：便簽已經不在的，或拿掉超過一天的（剛拿掉的還能復原）。讀不懂的便簽，它的圖也不動
    public static void Stray() {
        var used = new HashSet<string>(Notes.SelectMany(n => n.Pictures).Select(p => p.File)); var known = new HashSet<string>(Notes.Select(n => n.Id));
        foreach (string f in Directory.GetFiles(Folder).Where(f => Image(f) && !used.Contains(Path.GetFileName(f)))) try { string id = Path.GetFileNameWithoutExtension(Path.GetFileNameWithoutExtension(f)); if (known.Contains(id) ? File.GetLastWriteTimeUtc(f) < DateTime.UtcNow.AddDays(-1) : !File.Exists(Path.Combine(Folder, id + ".json"))) File.Delete(f); } catch { }
    }
    /// 存一張圖
    public static bool Write(byte[] b, string name) { string f = Path.Combine(Folder, name), t = f + ".tmp"; try { File.WriteAllBytes(t, b); File.Move(t, f); return true; } catch (Exception e) { try { File.Delete(t); } catch { } Trouble(e); return false; } }
    /// 刪掉滿 30 天的，連檔案一起真的刪掉。打開時、之後每小時、打開選單時都會做，所以一直開著也會清
    public static void Sweep() { foreach (var n in Bin) if (n.Gone < DateTime.UtcNow.AddDays(-Rules.DaysInBin)) Erase(n); }
    public static readonly DispatcherTimer Hourly = new DispatcherTimer { Interval = TimeSpan.FromHours(1) };
    /// 上次寫到一半留下來的：便簽還在就丟掉它；只剩它一份而且讀得懂，就拿它當便簽
    static void Tidy(string t) {
        try { string f = t.Substring(0, t.Length - 4); if (f.EndsWith(".json") && !File.Exists(f)) try { Note.From(File.ReadAllText(t)); File.Move(t, f); return; } catch { } File.Delete(t); } catch { }
    }
    public static void Add(Note n) { Notes.Add(n); Save(n); }
    /// 真的刪掉
    public static void Erase(Note n) { Notes.Remove(n); waiting.Remove(n.Id); foreach (string f in new[] { At(n) + ".tmp", At(n) }.Concat(Directory.Exists(Folder) ? Directory.GetFiles(Folder, n.Id + ".*").Where(Image) : new string[0])) try { File.Delete(f); } catch { } }
    /// 停手 0.4 秒才寫檔；結束前一定寫完
    public static void Later(Note n) { waiting.Add(n.Id); if (timer == null) { timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(400) }; timer.Tick += delegate { Flush(); }; } timer.Stop(); timer.Start(); }
    public static void Save(Note n) { waiting.Add(n.Id); Flush(); }
    public static void Flush() {
        if (timer != null) timer.Stop();
        foreach (var n in Notes.Where(x => waiting.Contains(x.Id)).ToList()) try { Put(At(n), n.Json()); waiting.Remove(n.Id); } catch (Exception e) { Trouble(e); }
    }
    /// 先寫到旁邊再換過去，寫到一半斷電也不會壞掉原本的
    public static void Put(string f, string s) { string t = f + ".tmp"; try { File.WriteAllText(t, s, new UTF8Encoding(false)); if (File.Exists(f)) File.Replace(t, f, null); else File.Move(t, f); } catch { try { File.Delete(t); } catch { } throw; } }
    static void Trouble(Exception e) {
        if (told) return; told = true;
        Application.Current.Dispatcher.BeginInvoke(new Action(() => { MessageBox.Show(T("saveBad") + "\n\n" + T("saveSay", e.Message), "Stickitty"); told = false; }));
    }
}

/// 設定，存在便簽資料夾旁邊的 settings.json
static class Prefs {
    static Dictionary<string, object> d = new Dictionary<string, object>(); static string File_ { get { return Path.Combine(Store.Home, "settings.json"); } }
    public static void Load() { try { d = (Dictionary<string, object>)new JavaScriptSerializer().DeserializeObject(File.ReadAllText(File_)); } catch { } }
    public static string Get(string k, string v) { object o; return d.TryGetValue(k, out o) && o is string ? (string)o : v; }
    public static void Set(string k, string v) { d[k] = v; try { Directory.CreateDirectory(Store.Home); Store.Put(File_, new JavaScriptSerializer().Serialize(d)); } catch { } }
    /// 面板、設定用哪隻貓的顏色：指定的那隻，或最近一張新便簽的
    public static Cat Face { get { string c = Get("cat", ""), l = Get("lastCat", ""); return Cat.Of(c != "" ? c : l != "" ? l : "orange"); } }
    /// 新便簽的字多大
    public static double Size { get { double z; return double.TryParse(Get("size", ""), NumberStyles.Float, CultureInfo.InvariantCulture, out z) ? Math.Min(60, Math.Max(8, z)) : Rules.Normal; } set { Set("size", value.ToString(CultureInfo.InvariantCulture)); } }
    public static bool Panel { get { return Get("panel", "") == "1"; } }
    /// 新便簽用哪隻貓：指定的，或輪流
    public static string NextCat() {
        string c = Get("cat", ""); if (c != "") return Cat.Of(c).Id; int i = Array.FindIndex(Cat.All, x => x.Id == Get("lastCat", "")); c = i < 0 ? "orange" : Cat.All[(i + 1) % Cat.All.Length].Id; Set("lastCat", c); return c;
    }
}
