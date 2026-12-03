// BrilloiMac: atajos de teclado para el brillo del iMac11,1 bajo Windows 11 (Boot Camp).
// Mueve el control "Brillo" del Panel de control de Boot Camp (AppleControlPanel.exe), que es
// quien habla con MacHALDriver. No toca drivers ni hardware directamente.
//   Fn+F7 / Fn+F8 del teclado HP (HID consumer 0x70/0x6F), y tambien Ctrl+F1 = bajar, Ctrl+F2 = subir
// Debe ejecutarse elevado (el panel corre como administrador). Compilar con csc.exe de .NET 4.
using System;
using System.Diagnostics;
using System.Drawing;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

static class Native
{
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool RegisterHotKey(IntPtr h, int id, uint mod, uint vk);
    [DllImport("user32.dll")] public static extern bool UnregisterHotKey(IntPtr h, int id);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumChildWindows(IntPtr p, EnumProc f, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern int GetDlgCtrlID(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr GetParent(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr GetWindow(IntPtr h, uint cmd);
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] public static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr SendMessage(IntPtr h, int m, IntPtr w, IntPtr l);

    // Raw Input (teclas de brillo del teclado: HID Consumer Page 0x0C, usos 0x6F subir / 0x70 bajar)
    [StructLayout(LayoutKind.Sequential)]
    public struct RAWINPUTDEVICE { public ushort UsagePage; public ushort Usage; public uint Flags; public IntPtr Target; }
    [DllImport("user32.dll", SetLastError = true)] public static extern bool RegisterRawInputDevices(RAWINPUTDEVICE[] d, uint n, uint size);
    [DllImport("user32.dll")] public static extern uint GetRawInputData(IntPtr h, uint cmd, byte[] data, ref uint size, uint hdr);
    [DllImport("user32.dll")] public static extern uint GetRawInputDeviceInfo(IntPtr dev, uint cmd, byte[] data, ref uint size);
    [DllImport("powrprof.dll")] public static extern uint PowerGetActiveScheme(IntPtr root, out IntPtr scheme);
    [DllImport("powrprof.dll")] public static extern uint PowerReadACValueIndex(IntPtr root, ref Guid scheme, ref Guid sub, ref Guid setting, out uint v);
    [DllImport("powrprof.dll")] public static extern uint PowerWriteACValueIndex(IntPtr root, ref Guid scheme, ref Guid sub, ref Guid setting, uint v);
    [DllImport("powrprof.dll")] public static extern uint PowerWriteDCValueIndex(IntPtr root, ref Guid scheme, ref Guid sub, ref Guid setting, uint v);
    [DllImport("powrprof.dll")] public static extern uint PowerSetActiveScheme(IntPtr root, ref Guid scheme);
    [DllImport("kernel32.dll")] public static extern IntPtr LocalFree(IntPtr p);
    [DllImport("hid.dll")]  public static extern int HidP_GetUsages(int type, ushort page, ushort link, [Out] ushort[] usages, ref uint len, byte[] preparsed, byte[] report, uint reportLen);
}

class Osd : Form
{
    int pct; System.Windows.Forms.Timer t = new System.Windows.Forms.Timer();
    public Osd()
    {
        FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; TopMost = true;
        StartPosition = FormStartPosition.Manual; BackColor = Color.FromArgb(32, 32, 32); Opacity = 0.9;
        Size = new Size(320, 70); DoubleBuffered = true;
        t.Interval = 1300; t.Tick += delegate { t.Stop(); Hide(); };
    }
    protected override bool ShowWithoutActivation { get { return true; } }
    protected override CreateParams CreateParams
    { get { CreateParams c = base.CreateParams; c.ExStyle |= 0x08000000 | 0x80 | 0x20; return c; } } // NOACTIVATE|TOOLWINDOW|TRANSPARENT
    public void ShowPct(int p)
    {
        pct = p; Rectangle wa = Screen.PrimaryScreen.WorkingArea;
        Location = new Point(wa.Left + (wa.Width - Width) / 2, wa.Bottom - Height - 120);
        Invalidate(); if (!Visible) Show(); t.Stop(); t.Start();
    }
    protected override void OnPaint(PaintEventArgs e)
    {
        Graphics g = e.Graphics;
        using (Font f = new Font("Segoe UI", 12f)) g.DrawString("Brillo  " + pct + " %", f, Brushes.White, 14, 8);
        g.FillRectangle(Brushes.DimGray, 14, 42, Width - 28, 12);
        g.FillRectangle(Brushes.White, 14, 42, (Width - 28) * pct / 100, 12);
    }
}

class Program : Form
{
    const int WM_HOTKEY = 0x0312, WM_HSCROLL = 0x114, WM_VSCROLL = 0x115;
    const int TBM_GETPOS = 0x400, TBM_GETRANGEMIN = 0x401, TBM_GETRANGEMAX = 0x402, TBM_SETPOS = 0x405;
    const int PSM_SETCURSEL = 0x400 + 101, PSM_GETCURRENTPAGEHWND = 0x400 + 118;
    const uint MOD_CONTROL = 0x2, MOD_NOREPEAT = 0x4000, VK_F1 = 0x70, VK_F2 = 0x71;
    const string PanelExe = @"C:\Windows\System32\AppleControlPanel.exe";

    NotifyIcon icon = new NotifyIcon();
    Osd osd = new Osd();
    IntPtr panel = IntPtr.Zero;
    bool weStartedPanel = false;

    Program()
    {
        ShowInTaskbar = false; WindowState = FormWindowState.Minimized; FormBorderStyle = FormBorderStyle.FixedToolWindow;
        icon.Icon = SystemIcons.Information; icon.Text = "Brillo iMac: Fn+F7/Fn+F8 o Ctrl+F1/Ctrl+F2"; icon.Visible = true;
        ContextMenu m = new ContextMenu();
        m.MenuItems.Add("Bajar brillo (Ctrl+F1)", delegate { Step(-1); });
        m.MenuItems.Add("Subir brillo (Ctrl+F2)", delegate { Step(+1); });
        m.MenuItems.Add("-");
        m.MenuItems.Add("Salir", delegate { Close(); });
        icon.ContextMenu = m;
    }
    protected override void OnShown(EventArgs e) { base.OnShown(e); Hide(); }
    protected override void OnHandleCreated(EventArgs e)
    {
        base.OnHandleCreated(e);
        Native.RegisterHotKey(Handle, 1, MOD_CONTROL, VK_F1);
        Native.RegisterHotKey(Handle, 2, MOD_CONTROL, VK_F2);
        Native.RAWINPUTDEVICE[] d = new Native.RAWINPUTDEVICE[1];
        d[0].UsagePage = 0x0C; d[0].Usage = 0x01; d[0].Flags = 0x100; d[0].Target = Handle; // RIDEV_INPUTSINK
        if (!Native.RegisterRawInputDevices(d, 1, (uint)Marshal.SizeOf(typeof(Native.RAWINPUTDEVICE))))
            Log("RegisterRawInputDevices fallo, error " + Marshal.GetLastWin32Error());
        else Log("Inicio: escuchando teclas de brillo (HID consumer) y Ctrl+F1/Ctrl+F2");
        System.Windows.Forms.Timer t0 = new System.Windows.Forms.Timer(); t0.Interval = 1500;
        t0.Tick += delegate { t0.Stop(); t0.Dispose(); lastWin = ReadWin(); if (lastWin >= 0) { Log("Inicio: sincronizar con Windows " + lastWin + " %"); Apply(0, lastWin, false); } };
        t0.Start();
    }

    // ---- registro de diagnostico (teclas.log junto al exe, maximo ~300 lineas por sesion)
    int logLines = 0;
    void Log(string s)
    {
        if (logLines++ > 300) return;
        try { System.IO.File.AppendAllText(System.IO.Path.Combine(Application.StartupPath, "teclas.log"), DateTime.Now.ToString("HH:mm:ss.fff") + " " + s + Environment.NewLine); } catch { }
    }

    void OnRawInput(IntPtr hRaw)
    {
        uint hdr = (uint)(8 + 2 * IntPtr.Size), size = 0;
        Native.GetRawInputData(hRaw, 0x10000003, null, ref size, hdr);
        if (size == 0) return;
        byte[] buf = new byte[size];
        if (Native.GetRawInputData(hRaw, 0x10000003, buf, ref size, hdr) != size) return;
        if (BitConverter.ToUInt32(buf, 0) != 2) return; // RIM_TYPEHID
        IntPtr dev = IntPtr.Size == 8 ? (IntPtr)BitConverter.ToInt64(buf, 8) : (IntPtr)BitConverter.ToInt32(buf, 8);
        int off = (int)hdr;
        int repSize = BitConverter.ToInt32(buf, off), count = BitConverter.ToInt32(buf, off + 4);
        byte[] pre = null; uint ps = 0;
        Native.GetRawInputDeviceInfo(dev, 0x20000005, null, ref ps);
        if (ps > 0) { pre = new byte[ps]; Native.GetRawInputDeviceInfo(dev, 0x20000005, pre, ref ps); }
        for (int r = 0; r < count; r++)
        {
            byte[] rep = new byte[repSize]; Array.Copy(buf, off + 8 + r * repSize, rep, 0, repSize);
            ushort[] us = new ushort[32]; uint n = 32; bool ok = false;
            if (pre != null) ok = Native.HidP_GetUsages(0, 0x0C, 0, us, ref n, pre, rep, (uint)repSize) == 0x00110000;
            StringBuilder sb = new StringBuilder();
            foreach (byte b in rep) sb.Append(b.ToString("X2")).Append(' ');
            bool up = false, down = false;
            if (ok) { for (int i = 0; i < n; i++) { if (us[i] == 0x6F) up = true; if (us[i] == 0x70) down = true; sb.Append(" uso=0x").Append(us[i].ToString("X2")); } }
            else
            {   // respaldo: buscar el uso de 16 bits en el informe crudo
                for (int i = 1; i + 1 < rep.Length; i++)
                { int v = rep[i] | (rep[i + 1] << 8); if (v == 0x6F) up = true; if (v == 0x70) down = true; }
                sb.Append(" (sin HidP)");
            }
            Log("HID " + sb.ToString() + (up ? "  -> SUBIR" : "") + (down ? "  -> BAJAR" : ""));
            if (up) FnKey(+1); else if (down) FnKey(-1);
        }
    }
    protected override void OnFormClosed(FormClosedEventArgs e)
    {
        Native.UnregisterHotKey(Handle, 1); Native.UnregisterHotKey(Handle, 2); icon.Visible = false;
        if (weStartedPanel && Native.IsWindow(panel)) Native.SendMessage(panel, 0x10, IntPtr.Zero, IntPtr.Zero); // WM_CLOSE
        base.OnFormClosed(e);
    }
    protected override void WndProc(ref Message m)
    {
        if (m.Msg == 0x00FF) OnRawInput(m.LParam); // WM_INPUT
        if (m.Msg == WM_HOTKEY) { if (m.WParam.ToInt32() == 1) Step(-1); else if (m.WParam.ToInt32() == 2) Step(+1); }
        base.WndProc(ref m);
    }

    static string Cls(IntPtr h) { StringBuilder s = new StringBuilder(128); Native.GetClassName(h, s, 128); return s.ToString(); }

    IntPtr FindPanelWindow()
    {
        foreach (Process p in Process.GetProcessesByName("AppleControlPanel"))
        {
            IntPtr found = IntPtr.Zero; uint pid = (uint)p.Id;
            Native.EnumWindows(delegate (IntPtr h, IntPtr l)
            {
                uint wp; Native.GetWindowThreadProcessId(h, out wp);
                if (wp == pid && Cls(h) == "#32770" && Native.GetParent(h) == IntPtr.Zero && Native.GetWindow(h, 4) == IntPtr.Zero)
                { found = h; return false; }
                return true;
            }, IntPtr.Zero);
            if (found != IntPtr.Zero) return found;
        }
        return IntPtr.Zero;
    }

    IntPtr EnsurePanel()
    {
        if (panel != IntPtr.Zero && Native.IsWindow(panel)) return panel;
        panel = FindPanelWindow();
        if (panel != IntPtr.Zero) return panel;
        ProcessStartInfo si = new ProcessStartInfo(PanelExe); si.WindowStyle = ProcessWindowStyle.Hidden;
        Process.Start(si); weStartedPanel = true;
        // al iniciar sesion la ventana puede tardar bastante: esperar hasta 30 s
        for (int i = 0; i < 300 && panel == IntPtr.Zero; i++) { Thread.Sleep(100); panel = FindPanelWindow(); }
        if (panel != IntPtr.Zero) { Native.ShowWindow(panel, 0); KeepHidden(); } // SW_HIDE
        Log("Panel de Boot Camp abierto oculto: " + (panel != IntPtr.Zero));
        return panel;
    }

    // el panel puede volver a mostrarse justo despues de crearse: ocultarlo durante 15 s
    System.Windows.Forms.Timer hider;
    void KeepHidden()
    {
        DateTime until = DateTime.Now.AddSeconds(15);
        if (hider != null) hider.Stop();
        hider = new System.Windows.Forms.Timer(); hider.Interval = 100;
        hider.Tick += delegate
        {
            if (Native.IsWindow(panel) && Native.IsWindowVisible(panel)) Native.ShowWindow(panel, 0);
            if (DateTime.Now > until) hider.Stop();
        };
        hider.Start();
    }

    IntPtr FindTrackbar(IntPtr root)
    {
        IntPtr tb = IntPtr.Zero;
        Native.EnumChildWindows(root, delegate (IntPtr h, IntPtr l)
        { if (Cls(h) == "msctls_trackbar32" && Native.GetDlgCtrlID(h) == 1002) { tb = h; return false; } return true; }, IntPtr.Zero);
        return tb;
    }

    // ---- sincronizar con el indicador de brillo de Windows (configuracion de energia VIDEONORMALLEVEL, 0..100)
    static Guid SUB_VIDEO = new Guid("7516b95f-f776-4464-8c53-06167f40cc99");
    static Guid VIDEONORMALLEVEL = new Guid("aded5e82-b909-4619-9949-f5d71dac0bcb");
    int lastWin = -2;
    int ReadWin()
    {
        IntPtr p; if (Native.PowerGetActiveScheme(IntPtr.Zero, out p) != 0) return -1;
        Guid s = (Guid)Marshal.PtrToStructure(p, typeof(Guid)); Native.LocalFree(p);
        uint v; if (Native.PowerReadACValueIndex(IntPtr.Zero, ref s, ref SUB_VIDEO, ref VIDEONORMALLEVEL, out v) != 0) return -1;
        return (int)v;
    }
    void WriteWin(int pct)
    {
        IntPtr p; if (Native.PowerGetActiveScheme(IntPtr.Zero, out p) != 0) return;
        Guid s = (Guid)Marshal.PtrToStructure(p, typeof(Guid)); Native.LocalFree(p);
        Native.PowerWriteACValueIndex(IntPtr.Zero, ref s, ref SUB_VIDEO, ref VIDEONORMALLEVEL, (uint)pct);
        Native.PowerWriteDCValueIndex(IntPtr.Zero, ref s, ref SUB_VIDEO, ref VIDEONORMALLEVEL, (uint)pct);
        Native.PowerSetActiveScheme(IntPtr.Zero, ref s);
        lastWin = pct;
    }
    // Fn+F7/F8: Windows mueve su indicador de 10 en 10 y guarda el valor en VIDEONORMALLEVEL.
    // Se vigila ese valor durante 1,5 s tras cada tecla y el brillo real lo sigue.
    // Solo si Windows no lo cambia en ese tiempo, el programa da el paso (10 %) por su cuenta.
    int pendingDir = 0; DateTime lastKey; System.Windows.Forms.Timer poll;
    void FnKey(int dir)
    {
        if (lastWin == -2) lastWin = ReadWin();
        pendingDir += dir; lastKey = DateTime.Now;
        if (poll == null) { poll = new System.Windows.Forms.Timer(); poll.Interval = 120; poll.Tick += delegate { PollWin(); }; }
        poll.Start();
    }
    void PollWin()
    {
        int w = ReadWin();
        if (w >= 0 && w != lastWin)
        {
            Log("Windows marca " + w + " % (antes " + lastWin + " %) -> seguir");
            lastWin = w; pendingDir = 0; Apply(0, w, false);
        }
        if ((DateTime.Now - lastKey).TotalMilliseconds > 1500)
        {
            poll.Stop();
            if (pendingDir != 0)
            {
                int baseW = lastWin >= 0 ? lastWin : 50;
                int np = Math.Max(0, Math.Min(100, (int)Math.Round(baseW / 10.0) * 10 + pendingDir * 10));
                Log("Windows no cambio su valor -> paso propio a " + np + " %");
                pendingDir = 0; Apply(0, np, false); WriteWin(np);
            }
        }
    }
    void Step(int dir) { Apply(dir, -1, true); }
    void Step(int dir, bool showOsd) { Apply(dir, -1, showOsd); }
    void Apply(int dir, int pct, bool showOsd)
    {
        IntPtr p = EnsurePanel();
        if (p == IntPtr.Zero) { icon.ShowBalloonTip(3000, "Brillo iMac", "No se pudo abrir el Panel de control de Boot Camp.", ToolTipIcon.Warning); return; }
        IntPtr tb = FindTrackbar(p);
        if (tb == IntPtr.Zero)
        {   // la pagina "Brillo" aun no existe: recorrer pestanas para crearla y volver a la actual
            IntPtr cur = Native.SendMessage(p, PSM_GETCURRENTPAGEHWND, IntPtr.Zero, IntPtr.Zero);
            for (int i = 0; i < 6 && tb == IntPtr.Zero; i++) { Native.SendMessage(p, PSM_SETCURSEL, (IntPtr)i, IntPtr.Zero); tb = FindTrackbar(p); }
        }
        if (tb == IntPtr.Zero) { icon.ShowBalloonTip(3000, "Brillo iMac", "No encontre el control de brillo en el Panel de Boot Camp.", ToolTipIcon.Warning); return; }

        int min = Native.SendMessage(tb, TBM_GETRANGEMIN, IntPtr.Zero, IntPtr.Zero).ToInt32();
        int max = Native.SendMessage(tb, TBM_GETRANGEMAX, IntPtr.Zero, IntPtr.Zero).ToInt32();
        int pos = Native.SendMessage(tb, TBM_GETPOS, IntPtr.Zero, IntPtr.Zero).ToInt32();
        if (max <= min) { icon.ShowBalloonTip(3000, "Brillo iMac", "Sin acceso al control (ejecuta como administrador).", ToolTipIcon.Warning); return; }
        int step = Math.Max(1, (max - min) / 16);
        int np = pct >= 0 ? min + (int)Math.Round(pct * (max - min) / 100.0) : Math.Max(min, Math.Min(max, pos + dir * step));
        Native.SendMessage(tb, TBM_SETPOS, (IntPtr)1, (IntPtr)np);
        int msg = (Native.GetWindowLong(tb, -16) & 0x2) != 0 ? WM_VSCROLL : WM_HSCROLL; // TBS_VERT
        IntPtr page = Native.GetParent(tb);
        Native.SendMessage(page, msg, (IntPtr)((np << 16) | 4), tb); // TB_THUMBPOSITION
        Native.SendMessage(page, msg, (IntPtr)8, tb);                // TB_ENDTRACK
        if (showOsd) osd.ShowPct((np - min) * 100 / (max - min)); // con Fn+F7/F8 Windows ya muestra su propio indicador
        Log("Brillo " + pos + " -> " + np + " (rango " + min + ".." + max + ")");
        if (pct < 0) WriteWin((np - min) * 100 / (max - min)); // que Windows muestre el mismo valor
    }

    [STAThread]
    static void Main()
    {
        bool nuevo; using (Mutex mx = new Mutex(true, "BrilloiMac-unico", out nuevo))
        {
            if (!nuevo) return;
            Application.EnableVisualStyles();
            Application.Run(new Program());
        }
    }
}






