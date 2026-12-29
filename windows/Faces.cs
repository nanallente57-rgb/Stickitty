using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Windows;
using System.Windows.Input;
using System.Windows.Media;

/// 便簽的字體。名字會存進檔案，和 Mac 版同一組，各自找最像的字體
static class Faces {
    static readonly string[] all = { "", "round", "note", "pencil", "doll" }; static readonly Dictionary<string, FontFamily> kept = new Dictionary<string, FontFamily>();
    // 附在程式裡的字體。粉圓、芫荽的簡體不全，快樂體的正體不全，所以各給各的語言用，免得一句話裡混兩種字
    const string Huninn = "./fonts/#Huninn", Iansui = "./fonts/#Iansui", KuaiLe = "./fonts/#ZCOOL KuaiLe"; static readonly Uri inside = new Uri("pack://application:,,,/");
    /// 依語言（正體、簡體、英文、日文）排好順序：Windows 自己有的先用，沒有的字往後找。一個都沒有就是空的
    static string[] Names(string id) {
        switch (id + Words.Now) {
            case "round0": return new[] { Huninn }; case "pencil0": return new[] { Iansui }; case "doll1": return new[] { KuaiLe };
            case "round2": return Mixed("Arial Rounded MT Bold", Huninn); case "note2": return Mixed("Segoe Print", Iansui); case "pencil2": return Mixed("Ink Free", Iansui); case "doll2": return Mixed("Comic Sans MS", Huninn);
            case "round3": return new[] { "HGMaruGothicMPRO", Huninn }; case "pencil3": return new[] { "UD Digi Kyokasho NK-R", Iansui };
        }
        return new string[0];
    }
    /// 介面是英文，便簽裡還是可能寫中文：接上風格相近的。只裝了簡體輸入法的人，中文就維持原本的字
    static string[] Mixed(string latin, string chinese) { return Simple ? new[] { latin } : new[] { latin, chinese }; }
    static bool Simple { get { var l = (InputLanguageManager.Current.AvailableInputLanguages ?? new CultureInfo[0]).Cast<CultureInfo>().Select(c => c.Name).Where(n => n.StartsWith("zh")).ToList(); return l.Count > 0 && l.All(n => Words.Guess(n) == 1); } }
    static bool Have(string n) { GlyphTypeface g; return new Typeface(new FontFamily(inside, n), FontStyles.Normal, FontWeights.Normal, FontStretches.Normal).TryGetGlyphTypeface(out g) && g.FamilyNames.Values.Contains(n.Substring(n.IndexOf('#') + 1)); }
    static FontFamily Find(string id) {
        FontFamily f; if (kept.TryGetValue(id, out f)) return f;
        var l = Names(id).Where(Have).ToList(); if (l.Count > 0) f = new FontFamily(inside, string.Join(", ", l) + ", " + Words.Font.Source);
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
