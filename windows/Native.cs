using System;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Interop;
using System.Windows.Media;

/// 需要直接問 Windows 的幾件事
static class Native {
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i); [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, uint mods, uint key); [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow(); [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h); [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out P p); [DllImport("user32.dll")] static extern uint GetMessagePos(); [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int t, uint f); [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out R r);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr h, int a, ref int v, int n); [DllImport("dwmapi.dll")] static extern int DwmExtendFrameIntoClientArea(IntPtr h, ref M m); struct M { public int L, R, T, B; }
    /// 請系統在視窗後面鋪毛玻璃，加上圓角和影子（Windows 11 22H2 起才有）。不行就回 false
    public static bool Glass(Window w, bool dark) {
        try {
            if (Environment.OSVersion.Version.Build < 22621) return false; var h = new WindowInteropHelper(w).Handle; int d = dark ? 1 : 0, round = 2, acrylic = 3; var m = new M { L = -1, R = -1, T = -1, B = -1 };
            DwmSetWindowAttribute(h, 20, ref d, 4); DwmSetWindowAttribute(h, 33, ref round, 4); if (DwmExtendFrameIntoClientArea(h, ref m) != 0 || DwmSetWindowAttribute(h, 38, ref acrylic, 4) != 0) return false;
            HwndSource.FromHwnd(h).CompositionTarget.BackgroundColor = Colors.Transparent; return true;
        } catch { return false; }
    }
    struct P { public int X, Y; } struct R { public int L, T, Rt, B; }
    /// 不出現在 Alt+Tab
    public static void Tool(Window w) { var h = new WindowInteropHelper(w).EnsureHandle(); SetWindowLong(h, -20, GetWindowLong(h, -20) | 0x80); }
    /// 按下去那一刻游標在哪。電腦忙的時候，處理到這裡游標可能已經走了一段，用 Cursor() 就會差那一段
    public static Point Pressed() { uint p = GetMessagePos(); return new Point((short)(p & 0xffff), (short)(p >> 16)); }
    public static Point Cursor() { P p; GetCursorPos(out p); return new Point(p.X, p.Y); }
    public static Rect Box(Window w) { R r; GetWindowRect(new WindowInteropHelper(w).Handle, out r); return new Rect(r.L, r.T, r.Rt - r.L, r.B - r.T); }
    public static void Place(Window w, Rect r) { SetWindowPos(new WindowInteropHelper(w).Handle, IntPtr.Zero, (int)Math.Round(r.X), (int)Math.Round(r.Y), (int)Math.Round(r.Width), (int)Math.Round(r.Height), 0x14); }
    /// 排到另一個視窗的正後面，不搶鍵盤、不動位置
    public static void Behind(Window w, Window front) { SetWindowPos(new WindowInteropHelper(w).Handle, new WindowInteropHelper(front).Handle, 0, 0, 0, 0, 0x13); }
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int k); public static bool Shift { get { return GetAsyncKeyState(0x10) < 0; } }
    public static bool Mine(IntPtr h) { uint p; GetWindowThreadProcessId(h, out p); return p == System.Diagnostics.Process.GetCurrentProcess().Id; }
    public static bool Usable(IntPtr h) { return h != IntPtr.Zero && IsWindowVisible(h) && !Mine(h); }
    /// 整個桌面用一種縮放比例換算（WPF 的 Left、Top 也是這樣算）
    static double scale; public static double Scale { get { if (scale == 0) using (var g = System.Drawing.Graphics.FromHwnd(IntPtr.Zero)) scale = g.DpiX / 96; return scale; } }
    public static Rect Area(Point dip) { var a = System.Windows.Forms.Screen.FromPoint(new System.Drawing.Point((int)(dip.X * Scale), (int)(dip.Y * Scale))).WorkingArea; return new Rect(a.X / Scale, a.Y / Scale, a.Width / Scale, a.Height / Scale); }
    public static bool OnScreen(Rect dip) { foreach (var s in System.Windows.Forms.Screen.AllScreens) { var a = s.WorkingArea; var i = Rect.Intersect(dip, new Rect(a.X / Scale, a.Y / Scale, a.Width / Scale, a.Height / Scale)); if (!i.IsEmpty && i.Width > 24 && i.Height > 16) return true; } return false; }
    public static bool DarkMode { get { try { return (int)Microsoft.Win32.Registry.GetValue(@"HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme", 1) == 0; } catch { return false; } } }
}
