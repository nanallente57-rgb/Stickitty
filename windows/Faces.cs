using System.Collections.Generic;
using System.Linq;
using System.Windows;
using System.Windows.Media;

/// 便簽的字體。名字會存進檔案，和 Mac 版同一組，各自找最像的字體
static class Faces {
    static readonly string[] all = { "", "round", "note", "pencil", "doll" }; static readonly Dictionary<string, FontFamily> kept = new Dictionary<string, FontFamily>();
    /// 依語言（正體、簡體、英文、日文）挑 Windows 自己有的；前面的沒有就用後面的
    static string[] Names(string id) {
        switch (id + Words.Now) {
            case "round2": return new[] { "Arial Rounded MT Bold" }; case "round3": return new[] { "HGMaruGothicMPRO" };
            case "note2": return new[] { "Segoe Print" }; case "pencil2": return new[] { "Ink Free" }; case "pencil3": return new[] { "UD Digi Kyokasho NK-R" }; case "doll2": return new[] { "Comic Sans MS" };
        }
        return new string[0];
    }
    static FontFamily Find(string id) {
        FontFamily f; if (kept.TryGetValue(id, out f)) return f;
        foreach (string n in Names(id)) { GlyphTypeface g; if (new Typeface(new FontFamily(n), FontStyles.Normal, FontWeights.Normal, FontStretches.Normal).TryGetGlyphTypeface(out g) && g.FamilyNames.Values.Contains(n)) { f = new FontFamily(n + ", " + Words.Font.Source); break; } }
        kept[id] = f; return f;
    }
    /// 這台電腦沒有的就用原本的字，檔案裡還是記著選了哪一種
    public static FontFamily Of(string id) { return id == "" ? Words.Font : Find(id) ?? Words.Font; }
    /// 現在選得到的
    public static List<string> Here { get { return all.Where(x => x == "" || Find(x) != null).ToList(); } }
    public static string Name(string id) { return Words.T("font." + (id == "" ? "plain" : id)); }
    public static string Known(string id) { return all.Contains(id) ? id : ""; }
    /// 換了語言，重新挑
    public static void Forget() { kept.Clear(); }
}
