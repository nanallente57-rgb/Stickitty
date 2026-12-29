using System; using System.Collections.Generic; using System.IO; using System.Linq; using System.Text; using System.Web.Script.Serialization;
static class T { static Cell Cell_(string z) { var w = z.Split(','); return new Cell(int.Parse(w[0]), int.Parse(w[1])); } static string Say(IEnumerable<Cell> l) { return string.Join(" ", l.Select(z => z.C + "," + z.R)); }
  static int Main(string[] a) {
    Console.OutputEncoding = new UTF8Encoding(false); var l = new JavaScriptSerializer().Deserialize<List<Dictionary<string, string>>>(File.ReadAllText(a[0])); int bad = 0;
    foreach (var c in l) {
        string raw = c["text"], want = c["want"], got = "?", title; var p = raw.Split('|'); string s = string.Concat(p); int at = p[0].Length, len = p.Length > 2 ? p[1].Length : 0, x, y;
        Func<Change, string> put = h => { string t = s.Substring(0, h.At) + h.With + s.Substring(h.At + h.Length); return t.Substring(0, h.Caret) + "|" + (h.Select > 0 ? t.Substring(h.Caret, h.Select) + "|" : "") + t.Substring(h.Caret + h.Select); };
        switch (c["do"]) {
            case "enter": got = put(Rules.Enter(s, at, len)); break; case "plain": got = put(Rules.Enter(s, at, len, true)); break; case "type": got = put(Rules.Edit(s, at, len, c["arg"])); break;
            case "back": got = put(len > 0 ? Rules.Edit(s, at, len, "") : Rules.Edit(s, at - 1, 1, "")); break; case "del": got = put(Rules.Edit(s, at, len > 0 ? len : 1, "")); break;
            case "list": got = put(Rules.List(s, at, len)); break; case "tick": var k = Rules.Tick(s, at); got = k == null ? raw : put(k.Value); break;
            case "looks": got = string.Join(";", Rules.Runs(Rules.Looks(raw.Split(';').Select(z => { var w = z.Split(new[] { ' ' }, 3); return new Run_(int.Parse(w[0]), int.Parse(w[1]), w[2]); }), int.Parse(c["arg"]))).Select(r => r.At + " " + r.Len + " " + r.Look)); break;
            case "size": var v = raw.Split(' '); double q = Rules.Size(double.Parse(v[0]), int.Parse(v[1])); got = q + " " + Rules.Row(q) + " " + Rules.Base(q) + " " + Rules.Title(q); break;
            case "snap": Func<string, Group> g = z => { var w = z.Split(' '); return new Group { X = double.Parse(w[0]), Y = double.Parse(w[1]), Cells = w.Skip(2).Select(Cell_).ToList() }; }; var o = Rules.Snap(g(raw), c["arg"].Split(';').Select(g).ToList()); got = o == null ? "-" : o.Group + " " + o.At.C + "," + o.At.R + (o.Push ? " > " + Say(o.Cells) : ""); break;
            case "drop": var rest = Rules.Without(raw.Split(' ').Select(Cell_).ToList(), int.Parse(c["arg"])); got = string.Join(" / ", Rules.Parts(rest).Select(b => Say(b.Select(i => rest[i])))); break;
            case "again": got = Say(Rules.Again(c["arg"].Split(' '), raw.Split(' ').Select(z => { var w = z.Split('@'); return new KeyValuePair<string, Cell>(w[0], Cell_(w[1])); }).ToList())); break;
            case "rows": var v2 = raw.Split(' '); got = Say(Rules.Rows(int.Parse(v2[0]), v2[1], int.Parse(v2[2]), v2.Length > 3)); break;
            case "flow": var f = raw.Split(' ').Select(double.Parse).ToArray(); int rows; var at2 = Rules.Flow(Enumerable.Range(1, f.Length / 2 - 1).Select(i => new Size_(f[i * 2], f[i * 2 + 1])).ToList(), f[0], f[1], out rows); got = rows + string.Concat(at2.Select(z => " " + (int)z.X + "," + (int)z.Y)); break;
            case "follow": var h2 = c["arg"].Split('@'); got = string.Join(" ", h2[1].Split(' ').Select(z => Rules.Follow(int.Parse(z), s, at, len, h2[0]))); break;
            case "sum": Rules.Sum(raw, out title, out x, out y); got = title + "/" + x + "/" + y; break; case "title": got = Rules.TitleLength(raw).ToString(); break; case "copy": got = Rules.ForCopy(raw); break;
        }
        if (got != want) { bad++; Console.WriteLine("✗ " + c["name"] + "\n  要 " + want.Replace("\n", "⏎") + "\n  得 " + got.Replace("\n", "⏎")); }
    }
    Console.WriteLine(l.Count - bad + "/" + l.Count + " 通過"); return bad;
} }
