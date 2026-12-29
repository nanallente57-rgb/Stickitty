using System.IO;
using System.Linq;
using System.Resources;

/// 把這裡的字體裝成 WPF 認得的資源檔：Pack.exe <字體資料夾> <輸出>。編譯時用，不在 App 裡
static class Pack {
    static void Main(string[] a) { using (var w = new ResourceWriter(a[1])) foreach (string f in Directory.GetFiles(a[0], "*.ttf").OrderBy(x => x, System.StringComparer.Ordinal)) w.AddResource("fonts/" + Path.GetFileName(f).ToLowerInvariant(), new MemoryStream(File.ReadAllBytes(f))); }
}
