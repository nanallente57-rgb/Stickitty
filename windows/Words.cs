using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Web.Script.Serialization;
using System.Windows.Media;

/// 介面的四種語言。文字都在 shared/words.json，Mac 版讀同一份
static class Words {
    public static readonly string[] Codes = { "zh-Hant", "zh-Hans", "en", "ja" }, Names = { "Traditional Chinese", "Simplified Chinese", "English", "Japanese" };   // 順序和文字表一樣；語言的選擇一律用英文
    static readonly Dictionary<string, string[]> all; public static int Now { get; private set; } static FontFamily font;
    static Words() {
        string s; using (var r = new StreamReader(typeof(Words).Assembly.GetManifestResourceStream("words.json"))) s = r.ReadToEnd();
        all = ((Dictionary<string, object>)new JavaScriptSerializer().DeserializeObject(s)).ToDictionary(p => p.Key, p => ((object[])p.Value).Cast<string>().ToArray()); Now = 2;
    }
    /// 設定裡選的，或照系統的語言猜；四種以外的用英文
    public static void Refresh() { int i = Array.IndexOf(Codes, Prefs.Get("lang", "")); Now = i >= 0 ? i : Guess(CultureInfo.CurrentUICulture.Name); font = null; Faces.Forget(); }
    public static int Guess(string s) { s = s.ToLowerInvariant(); if (s.StartsWith("zh")) return !s.Contains("hans") && (s.Contains("hant") || s.EndsWith("-tw") || s.EndsWith("-hk") || s.EndsWith("-mo")) ? 0 : 1; return s.StartsWith("ja") ? 3 : 2; }
    /// 同一個漢字，各地的寫法不同，所以字型跟著語言
    public static FontFamily Font { get { return font ?? (font = new FontFamily("Segoe UI, " + new[] { "Microsoft JhengHei UI, Microsoft JhengHei, Yu Gothic UI, Microsoft YaHei UI", "Microsoft YaHei UI, Microsoft YaHei, Microsoft JhengHei UI, Yu Gothic UI", "Microsoft JhengHei UI, Microsoft YaHei UI, Yu Gothic UI", "Yu Gothic UI, Meiryo UI, Microsoft JhengHei UI, Microsoft YaHei UI" }[Now] + ", PMingLiU")); } }
    /// 還有幾件沒做
    public static string Left(int left, int done) { return left > 0 ? T("left", left) : done > 0 ? T("allDone") : ""; }
    /// 查文字表；{0} 換成後面給的
    public static string T(string id, object a = null) { string s = all[id][Now]; return a == null ? s : s.Replace("{0}", a.ToString()); }
}
