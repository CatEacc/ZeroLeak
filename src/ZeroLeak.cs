using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Web.Script.Serialization;
using System.Windows.Forms;

[assembly: AssemblyVersion("1.1.4.0")]
[assembly: AssemblyFileVersion("1.1.4.0")]

namespace ZeroLeak
{
    public class Profile
    {
        public string id { get; set; }
        public string name { get; set; }
        public string proxy { get; set; }
        public string browser { get; set; }
        public string notes { get; set; }
        public string lastIp { get; set; }
        public string lastIsp { get; set; }
        public string lastCountry { get; set; }
        public string lastTimezone { get; set; }
        public string lastLang { get; set; }
        public string lastStatus { get; set; }
        public string lastChecked { get; set; }
    }

    public class CheckItem
    {
        public string key { get; set; }
        public string label { get; set; }
        public string status { get; set; } // pass, warn, fail
        public string value { get; set; }
        public string detail { get; set; }
    }

    public class InspectResult
    {
        public bool ok { get; set; }
        public string overall { get; set; } // pass, warn, fail
        public string exitIp { get; set; }
        public string isp { get; set; }
        public string country { get; set; }
        public string countryCode { get; set; }
        public string city { get; set; }
        public string timezone { get; set; }
        public bool timezoneVerified { get; set; }
        public string lang { get; set; }
        public bool isResidential { get; set; }
        public string checkedAt { get; set; }
        public List<CheckItem> items { get; set; }
    }

    internal class ObsidianTrayRenderer : ToolStripProfessionalRenderer
    {
        protected override void OnRenderToolStripBackground(ToolStripRenderEventArgs e)
        {
            using (SolidBrush b = new SolidBrush(Color.FromArgb(14, 14, 18)))
            {
                e.Graphics.FillRectangle(b, e.AffectedBounds);
            }
        }

        protected override void OnRenderToolStripBorder(ToolStripRenderEventArgs e)
        {
            using (Pen p = new Pen(Color.FromArgb(46, 46, 54)))
            {
                Rectangle r = new Rectangle(0, 0, e.AffectedBounds.Width - 1, e.AffectedBounds.Height - 1);
                e.Graphics.DrawRectangle(p, r);
            }
        }

        protected override void OnRenderMenuItemBackground(ToolStripItemRenderEventArgs e)
        {
            Rectangle r = new Rectangle(4, 2, e.Item.Width - 8, e.Item.Height - 4);
            if (e.Item.Selected && e.Item.Enabled)
            {
                using (SolidBrush b = new SolidBrush(Color.FromArgb(34, 34, 42)))
                {
                    e.Graphics.FillRectangle(b, r);
                }
            }
        }

        protected override void OnRenderItemText(ToolStripItemTextRenderEventArgs e)
        {
            e.TextColor = e.Item.Enabled ? Color.FromArgb(244, 244, 245) : Color.FromArgb(113, 113, 122);
            base.OnRenderItemText(e);
        }

        protected override void OnRenderSeparator(ToolStripSeparatorRenderEventArgs e)
        {
            using (Pen p = new Pen(Color.FromArgb(36, 36, 44)))
            {
                int y = e.Item.Height / 2;
                e.Graphics.DrawLine(p, 10, y, e.Item.Width - 10, y);
            }
        }
    }

    internal static class Program
    {
        private const string AppVersion = "v1.1.4";
        private static readonly Regex SafeIdRe = new Regex("^[a-zA-Z0-9_-]{1,40}$", RegexOptions.Compiled);
        private static readonly Regex SafeProxyRe = new Regex("^(http|https|socks5|socks5h)://(\\[[0-9a-fA-F:]+\\]|[a-zA-Z0-9.-]+):([0-9]{1,5})$", RegexOptions.Compiled);
        private static readonly Regex SafeLangRe = new Regex("^[a-zA-Z]{2,3}(-[a-zA-Z0-9]{2,8})?$", RegexOptions.Compiled);
        private static readonly Regex SafeTzRe = new Regex("^[a-zA-Z0-9_/+.-]{1,64}$", RegexOptions.Compiled);
        private static readonly JavaScriptSerializer Json = new JavaScriptSerializer();
        private static readonly object StoreLock = new object();

        private static string _dataDir;
        private static string _profilesPath;
        private static string _token;
        private static int _port;
        private static HttpListener _listener;
        private static volatile bool _stopping = false;
        private static byte[] _uiBytes;
        private static NotifyIcon _tray;

        [DllImport("user32.dll")]
        private static extern bool SetProcessDPIAware();

        [STAThread]
        public static void Main(string[] args)
        {
            try { SetProcessDPIAware(); } catch { }

            bool cliServerOnly = false;
            bool silentMode = false;
            for (int i = 0; i < args.Length; i++)
            {
                if (args[i] == "--headless") cliServerOnly = true;
                if (args[i] == "--silent") silentMode = true;
            }

            _dataDir = GetDataDir();
            bool createdNew;
            using (Mutex mutex = new Mutex(true, "Local\\CatEacc_ZeroLeak_SingleInstance", out createdNew))
            {
                if (!createdNew)
                {
                    // Existing instance already running; open its URL if saved
                    string urlFile = Path.Combine(_dataDir, "active_url.txt");
                    if (File.Exists(urlFile))
                    {
                        try
                        {
                            string existingUrl = File.ReadAllText(urlFile, Encoding.UTF8).Trim();
                            if (existingUrl.StartsWith("http://127.0.0.1:"))
                            {
                                OpenUiWindow(existingUrl);
                                return;
                            }
                        }
                        catch { }
                    }
                    return;
                }

                Directory.CreateDirectory(_dataDir);
                Directory.CreateDirectory(Path.Combine(_dataDir, "profiles"));
                _profilesPath = Path.Combine(_dataDir, "profiles.json");
                EnsureDefaultProfiles();

                _uiBytes = LoadEmbeddedUi();
                _token = GenerateToken(24);
                _port = FindFreePort();

                _listener = new HttpListener();
                _listener.Prefixes.Add(string.Format("http://127.0.0.1:{0}/", _port));
                _listener.Start();

                string appUrl = string.Format("http://127.0.0.1:{0}/#token={1}", _port, _token);
                File.WriteAllText(Path.Combine(_dataDir, "active_url.txt"), appUrl, Encoding.UTF8);

                Thread srvThread = new Thread(ServeLoop);
                srvThread.IsBackground = true;
                srvThread.Start();

                if (cliServerOnly)
                {
                    Console.WriteLine("ZEROLEAK_URL=" + appUrl);
                    Console.Out.Flush();
                    Thread.Sleep(Timeout.Infinite);
                    return;
                }

                Application.EnableVisualStyles();
                Application.SetCompatibleTextRenderingDefault(false);

                ContextMenuStrip menu = new ContextMenuStrip();
                menu.Renderer = new ObsidianTrayRenderer();
                menu.ShowImageMargin = false;
                menu.Font = new Font("Segoe UI", 9.5f);

                ToolStripMenuItem openItem = new ToolStripMenuItem("打开 ZeroLeak 控制台");
                openItem.Click += delegate { OpenUiWindow(appUrl); };
                ToolStripMenuItem dirItem = new ToolStripMenuItem("打开隔离数据目录");
                dirItem.Click += delegate { Process.Start("explorer.exe", _dataDir); };
                ToolStripMenuItem exitItem = new ToolStripMenuItem("退出 ZeroLeak");
                exitItem.Click += delegate
                {
                    _stopping = true;
                    try { _listener.Stop(); } catch { }
                    if (_tray != null) _tray.Visible = false;
                    Application.Exit();
                };

                menu.Items.Add(openItem);
                menu.Items.Add(dirItem);
                menu.Items.Add(new ToolStripSeparator());
                menu.Items.Add(exitItem);

                _tray = new NotifyIcon();
                _tray.Icon = LoadAppIcon();
                _tray.Text = "ZeroLeak " + AppVersion + " · 零泄露 AI 沙箱";
                _tray.ContextMenuStrip = menu;
                _tray.Visible = true;
                _tray.DoubleClick += delegate { OpenUiWindow(appUrl); };

                if (!silentMode)
                {
                    OpenUiWindow(appUrl);
                }

                Application.Run();
            }
        }

        private static string GetDataDir()
        {
            return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "ZeroLeak");
        }

        private static Icon LoadAppIcon()
        {
            try
            {
                Icon assoc = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
                if (assoc != null) return assoc;
            }
            catch { }
            return BuildObsidianIcon();
        }

        private static Icon BuildObsidianIcon()
        {
            using (Bitmap bmp = new Bitmap(32, 32))
            using (Graphics g = Graphics.FromImage(bmp))
            {
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.Clear(Color.FromArgb(9, 9, 11));
                using (Pen border = new Pen(Color.FromArgb(161, 161, 170), 1.6f))
                {
                    g.DrawRectangle(border, 2, 2, 27, 27);
                }
                using (Pen shield = new Pen(Color.FromArgb(244, 244, 245), 2.0f))
                {
                    Point[] pts = new Point[] {
                        new Point(16, 6),
                        new Point(24, 10),
                        new Point(22, 21),
                        new Point(16, 26),
                        new Point(10, 21),
                        new Point(8, 10)
                    };
                    g.DrawPolygon(shield, pts);
                }
                using (SolidBrush dot = new SolidBrush(Color.FromArgb(74, 222, 128)))
                {
                    g.FillEllipse(dot, 13, 13, 6, 6);
                }
                return Icon.FromHandle(bmp.GetHicon());
            }
        }

        private static byte[] LoadEmbeddedUi()
        {
            Assembly asm = Assembly.GetExecutingAssembly();
            using (Stream s = asm.GetManifestResourceStream("index.html"))
            {
                if (s != null)
                {
                    using (MemoryStream ms = new MemoryStream())
                    {
                        s.CopyTo(ms);
                        return ms.ToArray();
                    }
                }
            }
            string diskPath = Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "ui", "index.html");
            if (File.Exists(diskPath)) return File.ReadAllBytes(diskPath);
            return Encoding.UTF8.GetBytes("<html><body style='background:#050507;color:#f4f4f5;font-family:sans-serif;padding:40px'>ZeroLeak UI resource missing.</body></html>");
        }

        private static string GenerateToken(int bytesLen)
        {
            byte[] buf = new byte[bytesLen];
            using (RNGCryptoServiceProvider rng = new RNGCryptoServiceProvider())
            {
                rng.GetBytes(buf);
            }
            StringBuilder sb = new StringBuilder(bytesLen * 2);
            for (int i = 0; i < buf.Length; i++) sb.Append(buf[i].ToString("x2"));
            return sb.ToString();
        }

        private static int FindFreePort()
        {
            TcpListener tl = new TcpListener(IPAddress.Loopback, 0);
            tl.Start();
            int p = ((IPEndPoint)tl.LocalEndpoint).Port;
            tl.Stop();
            return p;
        }

        private static void OpenUiWindow(string url)
        {
            string browser = FindBrowserExe("chrome");
            bool isEdge = false;
            if (string.IsNullOrEmpty(browser))
            {
                browser = FindBrowserExe("brave");
            }
            if (string.IsNullOrEmpty(browser))
            {
                browser = FindBrowserExe("edge");
                isEdge = true;
            }
            if (!string.IsNullOrEmpty(browser))
            {
                string uiProfile = Path.Combine(_dataDir, "_ui_shell");
                Directory.CreateDirectory(uiProfile);
                ProcessStartInfo psi = new ProcessStartInfo();
                psi.FileName = browser;
                string extra = isEdge
                    ? " --inprivate --disable-sync --disable-features=msImplicitSignIn,msEdgeAccountConsistency --no-service-autorun --disable-background-mode"
                    : " --disable-sync";
                psi.Arguments = string.Format("--app=\"{0}\" --user-data-dir=\"{1}\" --window-size=1180,760 --no-first-run --no-default-browser-check{2}", url, uiProfile, extra);
                psi.UseShellExecute = false;
                try { Process.Start(psi); return; } catch { }
            }
            try { Process.Start(url); } catch { }
        }

        private static void ServeLoop()
        {
            while (!_stopping && _listener != null && _listener.IsListening)
            {
                try
                {
                    HttpListenerContext ctx = _listener.GetContext();
                    ThreadPool.QueueUserWorkItem(delegate { HandleRequest(ctx); });
                }
                catch
                {
                    if (_stopping) break;
                }
            }
        }

        private static bool ConstantTimeEquals(string a, string b)
        {
            if (a == null || b == null || a.Length != b.Length) return false;
            int diff = 0;
            for (int i = 0; i < a.Length; i++) diff |= (a[i] ^ b[i]);
            return diff == 0;
        }

        private static void WriteJson(HttpListenerResponse resp, int status, object data)
        {
            byte[] buf = Encoding.UTF8.GetBytes(Json.Serialize(data));
            resp.StatusCode = status;
            resp.ContentType = "application/json; charset=utf-8";
            resp.Headers["Cache-Control"] = "no-store";
            resp.Headers["X-Content-Type-Options"] = "nosniff";
            resp.ContentLength64 = buf.Length;
            using (Stream os = resp.OutputStream)
            {
                os.Write(buf, 0, buf.Length);
            }
        }

        private static string ReadBody(HttpListenerRequest req)
        {
            using (StreamReader sr = new StreamReader(req.InputStream, Encoding.UTF8))
            {
                string body = sr.ReadToEnd();
                if (body.Length > 262144) throw new InvalidOperationException("Payload too large");
                return body;
            }
        }

        private static void HandleRequest(HttpListenerContext ctx)
        {
            HttpListenerRequest req = ctx.Request;
            HttpListenerResponse resp = ctx.Response;
            try
            {
                string expectedHost = string.Format("127.0.0.1:{0}", _port);
                if (!string.Equals(req.UserHostName, expectedHost, StringComparison.OrdinalIgnoreCase))
                {
                    WriteJson(resp, 403, new { ok = false, error = "Invalid Host header" });
                    return;
                }

                string path = req.Url.AbsolutePath;
                if (req.HttpMethod == "GET" && (path == "/" || path == "/index.html"))
                {
                    resp.StatusCode = 200;
                    resp.ContentType = "text/html; charset=utf-8";
                    resp.Headers["Cache-Control"] = "no-store";
                    resp.Headers["X-Frame-Options"] = "DENY";
                    resp.ContentLength64 = _uiBytes.Length;
                    using (Stream os = resp.OutputStream) { os.Write(_uiBytes, 0, _uiBytes.Length); }
                    return;
                }

                string origin = req.Headers["Origin"];
                if (!string.IsNullOrEmpty(origin) && !string.Equals(origin, "http://" + expectedHost, StringComparison.OrdinalIgnoreCase))
                {
                    WriteJson(resp, 403, new { ok = false, error = "Cross-origin blocked" });
                    return;
                }

                string auth = req.Headers["Authorization"];
                if (!ConstantTimeEquals(auth, "Bearer " + _token))
                {
                    WriteJson(resp, 401, new { ok = false, error = "Unauthorized" });
                    return;
                }

                if (req.HttpMethod == "GET" && path == "/api/meta")
                {
                    WriteJson(resp, 200, new
                    {
                        ok = true,
                        version = AppVersion,
                        dataDir = _dataDir,
                        browsers = DetectBrowsers()
                    });
                    return;
                }

                if (req.HttpMethod == "GET" && path == "/api/profiles")
                {
                    WriteJson(resp, 200, new { ok = true, profiles = LoadProfiles() });
                    return;
                }

                if (req.HttpMethod == "POST" && path == "/api/profiles/save")
                {
                    Profile p = Json.Deserialize<Profile>(ReadBody(req));
                    if (p == null) { WriteJson(resp, 400, new { ok = false, error = "Invalid payload" }); return; }
                    if (string.IsNullOrEmpty(p.id)) p.id = "env_" + GenerateToken(4);
                    if (!SafeIdRe.IsMatch(p.id)) { WriteJson(resp, 400, new { ok = false, error = "Invalid profile ID" }); return; }
                    if (string.IsNullOrEmpty(p.name)) p.name = "未命名环境";
                    p.proxy = (p.proxy ?? "").Trim();
                    string chkHost;
                    int chkPort;
                    if (!IsValidProxyUrl(p.proxy, out chkHost, out chkPort)) { WriteJson(resp, 400, new { ok = false, error = "代理格式需为 http:// 或 socks5://host:port（端口 1-65535）" }); return; }
                    if (string.IsNullOrEmpty(p.browser)) p.browser = "auto";

                    // Preserve server-side inspection fields only if proxy & browser are unchanged
                    Profile existing = FindProfile(p.id);
                    bool sameTarget = existing != null
                        && string.Equals(existing.proxy ?? "", p.proxy ?? "", StringComparison.OrdinalIgnoreCase)
                        && string.Equals(existing.browser ?? "auto", p.browser ?? "auto", StringComparison.OrdinalIgnoreCase);
                    if (sameTarget)
                    {
                        p.lastIp = existing.lastIp;
                        p.lastIsp = existing.lastIsp;
                        p.lastCountry = existing.lastCountry;
                        p.lastTimezone = existing.lastTimezone;
                        p.lastLang = existing.lastLang;
                        p.lastStatus = existing.lastStatus;
                        p.lastChecked = existing.lastChecked;
                    }
                    else
                    {
                        p.lastIp = null; p.lastIsp = null; p.lastCountry = null;
                        p.lastTimezone = null; p.lastLang = null; p.lastStatus = "idle"; p.lastChecked = null;
                    }

                    List<Profile> list = SaveProfile(p);
                    WriteJson(resp, 200, new { ok = true, profile = p, profiles = list });
                    return;
                }

                if (req.HttpMethod == "POST" && path == "/api/profiles/delete")
                {
                    Dictionary<string, object> payload = Json.Deserialize<Dictionary<string, object>>(ReadBody(req));
                    string id = payload != null && payload.ContainsKey("id") ? Convert.ToString(payload["id"]) : "";
                    if (!SafeIdRe.IsMatch(id)) { WriteJson(resp, 400, new { ok = false, error = "Invalid ID" }); return; }
                    List<Profile> list = DeleteProfile(id);
                    WriteJson(resp, 200, new { ok = true, profiles = list });
                    return;
                }

                if (req.HttpMethod == "POST" && path == "/api/inspect")
                {
                    Dictionary<string, object> payload = Json.Deserialize<Dictionary<string, object>>(ReadBody(req));
                    string id = payload != null && payload.ContainsKey("id") ? Convert.ToString(payload["id"]) : "";
                    Profile p = FindProfile(id);
                    if (p == null) { WriteJson(resp, 404, new { ok = false, error = "Profile not found" }); return; }
                    string snapProxy = p.proxy;
                    InspectResult res = RunSixPointInspection(p);
                    Profile updated = UpdateProfileInspection(id, snapProxy, res);
                    WriteJson(resp, 200, new { ok = true, result = res, profile = updated ?? p });
                    return;
                }

                if (req.HttpMethod == "POST" && path == "/api/launch/browser")
                {
                    Dictionary<string, object> payload = Json.Deserialize<Dictionary<string, object>>(ReadBody(req));
                    string id = payload != null && payload.ContainsKey("id") ? Convert.ToString(payload["id"]) : "";
                    string targetUrl = payload != null && payload.ContainsKey("url") ? Convert.ToString(payload["url"]) : "https://cateacc.github.io/check.html";
                    Profile p = FindProfile(id);
                    if (p == null) { WriteJson(resp, 404, new { ok = false, error = "Profile not found" }); return; }
                    string err = LaunchIsolatedBrowser(p, targetUrl);
                    if (err != null) { WriteJson(resp, 400, new { ok = false, error = err }); return; }
                    WriteJson(resp, 200, new { ok = true, message = "已启动隔离浏览器 (" + p.name + ")" });
                    return;
                }

                if (req.HttpMethod == "POST" && path == "/api/launch/terminal")
                {
                    Dictionary<string, object> payload = Json.Deserialize<Dictionary<string, object>>(ReadBody(req));
                    string id = payload != null && payload.ContainsKey("id") ? Convert.ToString(payload["id"]) : "";
                    Profile p = FindProfile(id);
                    if (p == null) { WriteJson(resp, 404, new { ok = false, error = "Profile not found" }); return; }
                    string err = LaunchIsolatedTerminal(p);
                    if (err != null) { WriteJson(resp, 400, new { ok = false, error = err }); return; }
                    WriteJson(resp, 200, new { ok = true, message = "已打开隔离 AI CLI 终端 (" + p.name + ")" });
                    return;
                }

                if (req.HttpMethod == "POST" && path == "/api/open-dir")
                {
                    Dictionary<string, object> payload = Json.Deserialize<Dictionary<string, object>>(ReadBody(req));
                    string id = payload != null && payload.ContainsKey("id") ? Convert.ToString(payload["id"]) : "";
                    string target = _dataDir;
                    if (SafeIdRe.IsMatch(id))
                    {
                        target = Path.Combine(_dataDir, "profiles", id);
                        Directory.CreateDirectory(target);
                    }
                    Process.Start("explorer.exe", target);
                    WriteJson(resp, 200, new { ok = true });
                    return;
                }

                if (req.HttpMethod == "POST" && path == "/api/timezone/sync")
                {
                    Dictionary<string, object> payload = Json.Deserialize<Dictionary<string, object>>(ReadBody(req));
                    string iana = payload != null && payload.ContainsKey("iana") ? Convert.ToString(payload["iana"]).Trim() : "";
                    string preset = payload != null && payload.ContainsKey("preset") ? Convert.ToString(payload["preset"]).Trim() : "";
                    string winTz = ResolveWindowsTimeZone(preset == "china" ? "Asia/Shanghai" : iana);
                    if (string.IsNullOrEmpty(winTz))
                    {
                        WriteJson(resp, 400, new { ok = false, error = "暂不支持自动映射该时区 (" + iana + ")，请点「系统时区设置」手动选择" });
                        return;
                    }
                    string tzErr = ApplyWindowsTimeZone(winTz);
                    if (tzErr != null)
                    {
                        WriteJson(resp, 400, new { ok = false, error = tzErr });
                        return;
                    }
                    TimeZoneInfo.ClearCachedData();
                    WriteJson(resp, 200, new
                    {
                        ok = true,
                        windowsTz = winTz,
                        localTz = TimeZoneInfo.Local.DisplayName,
                        message = preset == "china" ? "已恢复北京时间 (China Standard Time)" : ("已同步系统时区为 " + winTz)
                    });
                    return;
                }

                if (req.HttpMethod == "POST" && path == "/api/timezone/settings")
                {
                    try
                    {
                        Process.Start(new ProcessStartInfo("ms-settings:dateandtime") { UseShellExecute = true });
                        WriteJson(resp, 200, new { ok = true, message = "已打开 Windows 日期与时间设置" });
                    }
                    catch (Exception ex)
                    {
                        WriteJson(resp, 500, new { ok = false, error = "无法打开系统设置: " + ex.Message });
                    }
                    return;
                }

                WriteJson(resp, 404, new { ok = false, error = "Not found" });
            }
            catch (Exception ex)
            {
                try { WriteJson(resp, 500, new { ok = false, error = ex.Message }); } catch { }
            }
        }

        private static void EnsureDefaultProfiles()
        {
            if (File.Exists(_profilesPath)) return;
            List<Profile> defaults = new List<Profile>();
            defaults.Add(new Profile
            {
                id = "claude_main",
                name = "Claude 主号 · 住宅家宽",
                proxy = "socks5://127.0.0.1:10808",
                browser = "auto",
                notes = "对应 v2rayN / Clash 本地端口，独立 Cookie 与时区隔离",
                lastStatus = "idle"
            });
            defaults.Add(new Profile
            {
                id = "codex_work",
                name = "ChatGPT / Codex 工作区",
                proxy = "http://127.0.0.1:7897",
                browser = "auto",
                notes = "Clash / Mihomo 默认混合端口 7897",
                lastStatus = "idle"
            });
            WriteProfiles(defaults);
        }

        private static List<Profile> LoadProfilesStrict()
        {
            lock (StoreLock)
            {
                if (!File.Exists(_profilesPath)) return new List<Profile>();
                try
                {
                    List<Profile> list = Json.Deserialize<List<Profile>>(File.ReadAllText(_profilesPath, Encoding.UTF8));
                    if (list == null) throw new InvalidOperationException("profiles.json deserialized to null");
                    return list;
                }
                catch (Exception ex)
                {
                    try
                    {
                        string bak = _profilesPath + ".corrupt." + DateTime.Now.ToString("yyyyMMddHHmmss") + ".bak";
                        if (!File.Exists(bak)) File.Copy(_profilesPath, bak, false);
                    }
                    catch { }
                    throw new InvalidOperationException("profiles.json 解析失败，已中止写入以防覆盖原数据: " + ex.Message, ex);
                }
            }
        }

        private static List<Profile> LoadProfiles()
        {
            try { return LoadProfilesStrict(); }
            catch { return new List<Profile>(); }
        }

        private static Profile UpdateProfileInspection(string id, string expectedProxy, InspectResult res)
        {
            lock (StoreLock)
            {
                List<Profile> list = LoadProfilesStrict();
                for (int i = 0; i < list.Count; i++)
                {
                    if (list[i].id == id)
                    {
                        if (!string.Equals(list[i].proxy ?? "", expectedProxy ?? "", StringComparison.OrdinalIgnoreCase))
                            return list[i];
                        list[i].lastIp = res.exitIp;
                        list[i].lastIsp = res.isp;
                        list[i].lastCountry = res.country;
                        list[i].lastTimezone = res.timezone;
                        list[i].lastLang = res.lang;
                        list[i].lastStatus = res.overall;
                        list[i].lastChecked = res.checkedAt;
                        WriteProfiles(list);
                        return list[i];
                    }
                }
                return null;
            }
        }

        private static void WriteProfiles(List<Profile> list)
        {
            lock (StoreLock)
            {
                string dir = Path.GetDirectoryName(_profilesPath);
                if (!string.IsNullOrEmpty(dir)) Directory.CreateDirectory(dir);
                string tmp = _profilesPath + ".tmp." + Guid.NewGuid().ToString("N").Substring(0, 8);
                string bak = _profilesPath + ".prev.bak";
                string payload = Json.Serialize(list);
                using (FileStream fs = new FileStream(tmp, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                using (StreamWriter sw = new StreamWriter(fs, new UTF8Encoding(false)))
                {
                    sw.Write(payload);
                    sw.Flush();
                    fs.Flush(true);
                }
                try
                {
                    if (File.Exists(_profilesPath))
                    {
                        File.Replace(tmp, _profilesPath, bak, true);
                    }
                    else
                    {
                        File.Move(tmp, _profilesPath);
                    }
                }
                catch
                {
                    try { if (File.Exists(tmp)) File.Delete(tmp); } catch { }
                    throw;
                }
            }
        }

        private static Profile FindProfile(string id)
        {
            if (!SafeIdRe.IsMatch(id ?? "")) return null;
            List<Profile> list = LoadProfiles();
            for (int i = 0; i < list.Count; i++)
            {
                if (list[i].id == id) return list[i];
            }
            return null;
        }

        private static List<Profile> SaveProfile(Profile p)
        {
            lock (StoreLock)
            {
                List<Profile> list = LoadProfilesStrict();
                bool found = false;
                for (int i = 0; i < list.Count; i++)
                {
                    if (list[i].id == p.id)
                    {
                        list[i] = p;
                        found = true;
                        break;
                    }
                }
                if (!found) list.Add(p);
                WriteProfiles(list);
                return list;
            }
        }

        private static List<Profile> DeleteProfile(string id)
        {
            lock (StoreLock)
            {
                List<Profile> list = LoadProfilesStrict();
                list.RemoveAll(delegate(Profile item) { return item.id == id; });
                WriteProfiles(list);
                return list;
            }
        }

        private static Dictionary<string, string> DetectBrowsers()
        {
            Dictionary<string, string> map = new Dictionary<string, string>();
            string[] names = new string[] { "chrome", "edge", "brave" };
            for (int i = 0; i < names.Length; i++)
            {
                string p = FindBrowserExe(names[i]);
                if (!string.IsNullOrEmpty(p)) map[names[i]] = p;
            }
            return map;
        }

        private static string FindBrowserExe(string kind)
        {
            string pf = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFiles);
            string pf86 = Environment.GetFolderPath(Environment.SpecialFolder.ProgramFilesX86);
            string local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
            List<string> candidates = new List<string>();
            if (kind == "chrome" || kind == "auto")
            {
                candidates.Add(Path.Combine(pf, "Google\\Chrome\\Application\\chrome.exe"));
                candidates.Add(Path.Combine(pf86, "Google\\Chrome\\Application\\chrome.exe"));
                candidates.Add(Path.Combine(local, "Google\\Chrome\\Application\\chrome.exe"));
            }
            if (kind == "edge" || kind == "auto")
            {
                candidates.Add(Path.Combine(pf86, "Microsoft\\Edge\\Application\\msedge.exe"));
                candidates.Add(Path.Combine(pf, "Microsoft\\Edge\\Application\\msedge.exe"));
            }
            if (kind == "brave" || kind == "auto")
            {
                candidates.Add(Path.Combine(pf, "BraveSoftware\\Brave-Browser\\Application\\brave.exe"));
                candidates.Add(Path.Combine(local, "BraveSoftware\\Brave-Browser\\Application\\brave.exe"));
            }
            for (int i = 0; i < candidates.Count; i++)
            {
                if (File.Exists(candidates[i])) return candidates[i];
            }
            return null;
        }

        private static string RunCurl(string proxyUrl, string targetUrl, int timeoutSec, bool headOnly, out int exitCode, out long elapsedMs)
        {
            string curlProxy = proxyUrl.StartsWith("socks5://", StringComparison.OrdinalIgnoreCase)
                ? "socks5h://" + proxyUrl.Substring("socks5://".Length)
                : proxyUrl;
            Stopwatch sw = Stopwatch.StartNew();
            string sysCurl = Path.Combine(Environment.SystemDirectory, "curl.exe");
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = File.Exists(sysCurl) ? sysCurl : "curl.exe";
            psi.Arguments = string.Format("-q -sS {0} --max-time {1} --noproxy \"\" --proxy \"{2}\" \"{3}\"",
                headOnly ? "-o NUL -w \"%{http_code}\"" : "",
                timeoutSec, curlProxy, targetUrl);
            psi.UseShellExecute = false;
            psi.EnvironmentVariables["NO_PROXY"] = "";
            psi.EnvironmentVariables["no_proxy"] = "";
            psi.RedirectStandardOutput = true;
            psi.RedirectStandardError = true;
            psi.CreateNoWindow = true;
            psi.StandardOutputEncoding = Encoding.UTF8;
            using (Process proc = Process.Start(psi))
            {
                StringBuilder outSb = new StringBuilder();
                proc.OutputDataReceived += (s, ev) =>
                {
                    if (ev.Data != null)
                    {
                        lock (outSb) { outSb.AppendLine(ev.Data); }
                    }
                };
                proc.ErrorDataReceived += (s, ev) => { };
                proc.BeginOutputReadLine();
                proc.BeginErrorReadLine();
                bool exited = proc.WaitForExit((timeoutSec + 3) * 1000);
                if (exited)
                {
                    proc.WaitForExit();
                }
                else
                {
                    try { proc.Kill(); } catch { }
                    try { if (proc.WaitForExit(2000)) proc.WaitForExit(); } catch { }
                }
                sw.Stop();
                elapsedMs = sw.ElapsedMilliseconds;
                exitCode = exited ? proc.ExitCode : -1;
                lock (outSb)
                {
                    return outSb.ToString().Trim();
                }
            }
        }

        private static string CountryToLang(string cc)
        {
            if (string.IsNullOrEmpty(cc)) return "en-US";
            switch (cc.ToUpperInvariant())
            {
                case "US": return "en-US";
                case "GB": return "en-GB";
                case "CA": return "en-CA";
                case "AU": return "en-AU";
                case "JP": return "ja-JP";
                case "TW": return "zh-TW";
                case "HK": return "zh-HK";
                case "SG": return "en-SG";
                case "KR": return "ko-KR";
                case "DE": return "de-DE";
                case "FR": return "fr-FR";
                case "NL": return "nl-NL";
                default: return "en-US";
            }
        }

        private static bool IsValidProxyUrl(string proxyUrl, out string host, out int port)
        {
            host = "";
            port = 0;
            if (string.IsNullOrEmpty(proxyUrl)) return false;
            Match m = SafeProxyRe.Match(proxyUrl);
            if (!m.Success) return false;
            if (!int.TryParse(m.Groups[3].Value, out port) || port < 1 || port > 65535) return false;
            try
            {
                Uri u = new Uri(proxyUrl);
                host = u.DnsSafeHost;
                return !string.IsNullOrEmpty(host) && u.Port == port;
            }
            catch
            {
                return false;
            }
        }

        private static bool CheckProxyPortAlive(string proxyUrl, out string host, out int port)
        {
            if (!IsValidProxyUrl(proxyUrl, out host, out port))
            {
                if (string.IsNullOrEmpty(host)) host = "127.0.0.1";
                return false;
            }
            try
            {
                IPAddress ipAddr;
                if (IPAddress.TryParse(host, out ipAddr))
                {
                    using (TcpClient tc = new TcpClient(ipAddr.AddressFamily))
                    {
                        IAsyncResult ar = tc.BeginConnect(ipAddr, port, null, null);
                        return ar.AsyncWaitHandle.WaitOne(1500, false) && tc.Connected;
                    }
                }
                IPAddress[] addrs = Dns.GetHostAddresses(host);
                for (int i = 0; i < addrs.Length; i++)
                {
                    try
                    {
                        using (TcpClient tc = new TcpClient(addrs[i].AddressFamily))
                        {
                            IAsyncResult ar = tc.BeginConnect(addrs[i], port, null, null);
                            if (ar.AsyncWaitHandle.WaitOne(1500, false) && tc.Connected) return true;
                        }
                    }
                    catch { }
                }
                return false;
            }
            catch
            {
                return false;
            }
        }

        private static InspectResult RunSixPointInspection(Profile p)
        {
            InspectResult res = new InspectResult();
            res.ok = true;
            res.items = new List<CheckItem>();
            res.checkedAt = DateTime.Now.ToString("HH:mm:ss");
            res.overall = "pass";

            // 1. Proxy Port Alive
            string host;
            int port;
            bool portOk = CheckProxyPortAlive(p.proxy, out host, out port);

            if (!portOk)
            {
                res.overall = "fail";
                res.items.Add(new CheckItem { key = "proxy", label = "代理端口存活", status = "fail", value = p.proxy, detail = "无法连接本地代理端口，已拦截启动以防裸连暴露真实 IP" });
                res.items.Add(new CheckItem { key = "purity", label = "出口 IP 纯净度", status = "fail", value = "未检测", detail = "请先启动 Clash / v2rayN 并确认端口一致" });
                res.items.Add(new CheckItem { key = "tz", label = "时区自动对齐", status = "fail", value = "未对齐", detail = "等待代理连通后自动匹配出口 IANA 时区" });
                res.items.Add(new CheckItem { key = "lang", label = "语言与指纹隔离", status = "warn", value = "待同步", detail = "原生内核隔离模式（不魔改 Canvas/WebGL）" });
                res.items.Add(new CheckItem { key = "webrtc", label = "WebRTC 防漏策略", status = "pass", value = "已锁定", detail = "启动强制注入 disable_non_proxied_udp + 禁 QUIC" });
                res.items.Add(new CheckItem { key = "ai", label = "AI 官网可达性", status = "fail", value = "不可达", detail = "本地代理端口离线" });
                return res;
            }

            string hostLabel = host.Contains(":") ? ("[" + host + "]") : host;
            if (port == 7890)
            {
                res.items.Add(new CheckItem { key = "proxy", label = "代理端口存活", status = "warn", value = hostLabel + ":" + port + " · 常见默认端口", detail = "本地代理通道在线；但 7890 为 Clash/NekoBox 常见默认端口，建议改用冷门高位端口以避开常见代理端口特征" });
            }
            else
            {
                res.items.Add(new CheckItem { key = "proxy", label = "代理端口存活", status = "pass", value = hostLabel + ":" + port, detail = "本地代理通道在线，DNS 通过代理远程解析" });
            }

            // 2 & 6. Run 5 network probes in parallel (ip-api.com, ipapi.is, claude.ai, chatgpt.com, claude.ai/cdn-cgi/trace)
            int code = -1, code2 = -1, c1 = -1, c2 = -1, cTrace = -1;
            long ms = 0, ms2Api = 0, ms1 = 0, ms2 = 0, msTrace = 0;
            string raw = "", raw2 = "", s1 = "", s2 = "", rawTrace = "";

            Thread tIp1 = new Thread((ThreadStart)delegate { try { raw = RunCurl(p.proxy, "http://ip-api.com/json/?fields=status,country,countryCode,city,timezone,offset,isp,org,as,hosting,proxy,query", 8, false, out code, out ms); } catch { code = -1; } });
            Thread tIp2 = new Thread((ThreadStart)delegate { try { raw2 = RunCurl(p.proxy, "https://api.ipapi.is/", 8, false, out code2, out ms2Api); } catch { code2 = -1; } });
            Thread tClaude = new Thread((ThreadStart)delegate { try { s1 = RunCurl(p.proxy, "https://claude.ai/", 6, true, out c1, out ms1); } catch { c1 = -1; } });
            Thread tGpt = new Thread((ThreadStart)delegate { try { s2 = RunCurl(p.proxy, "https://chatgpt.com/", 6, true, out c2, out ms2); } catch { c2 = -1; } });
            Thread tTrace = new Thread((ThreadStart)delegate { try { rawTrace = RunCurl(p.proxy, "https://claude.ai/cdn-cgi/trace", 6, false, out cTrace, out msTrace); } catch { cTrace = -1; } });
            tIp1.IsBackground = true; tIp2.IsBackground = true; tClaude.IsBackground = true; tGpt.IsBackground = true; tTrace.IsBackground = true;
            tIp1.Start(); tIp2.Start(); tClaude.Start(); tGpt.Start(); tTrace.Start();
            tIp1.Join(); tIp2.Join(); tClaude.Join(); tGpt.Join(); tTrace.Join();

            JavaScriptSerializer localJson = new JavaScriptSerializer();
            Dictionary<string, object> ipData = null;
            try { if (code == 0 && raw.StartsWith("{")) ipData = localJson.Deserialize<Dictionary<string, object>>(raw); } catch { }

            Dictionary<string, object> ipapiIs = null;
            try { if (code2 == 0 && raw2.StartsWith("{")) ipapiIs = localJson.Deserialize<Dictionary<string, object>>(raw2); } catch { }

            if (ipData != null && ipData.ContainsKey("status") && Convert.ToString(ipData["status"]) == "success")
            {
                res.exitIp = Convert.ToString(ipData["query"]);
                res.country = Convert.ToString(ipData["country"]);
                res.countryCode = Convert.ToString(ipData["countryCode"]);
                res.city = Convert.ToString(ipData["city"]);
                res.timezone = Convert.ToString(ipData["timezone"]);
                res.isp = Convert.ToString(ipData["isp"]);
                res.lang = CountryToLang(res.countryCode);

                bool hosting = ipData.ContainsKey("hosting") && Convert.ToBoolean(ipData["hosting"]);
                bool isProxy = ipData.ContainsKey("proxy") && Convert.ToBoolean(ipData["proxy"]);
                bool res1 = !hosting && !isProxy;
                string purityLabel = res1 ? "原生住宅/ISP (仅 ip-api 单库)" : "机房/代理段 (仅 ip-api 单库)";
                res.isResidential = res1;

                // Strict dual-DB intersection with ipapi.is (verify no error, risk fields present, and matching exit IP)
                bool ipapiValid = ipapiIs != null
                    && !ipapiIs.ContainsKey("error")
                    && (ipapiIs.ContainsKey("is_datacenter") || ipapiIs.ContainsKey("is_proxy") || ipapiIs.ContainsKey("is_vpn"))
                    && (!ipapiIs.ContainsKey("ip") || string.Equals(Convert.ToString(ipapiIs["ip"]).Trim(), res.exitIp, StringComparison.OrdinalIgnoreCase));
                if (ipapiValid)
                {
                    bool dc2 = ipapiIs.ContainsKey("is_datacenter") && Convert.ToBoolean(ipapiIs["is_datacenter"]);
                    bool proxy2 = ipapiIs.ContainsKey("is_proxy") && Convert.ToBoolean(ipapiIs["is_proxy"]);
                    bool vpn2 = ipapiIs.ContainsKey("is_vpn") && Convert.ToBoolean(ipapiIs["is_vpn"]);
                    bool tor2 = ipapiIs.ContainsKey("is_tor") && Convert.ToBoolean(ipapiIs["is_tor"]);
                    string asnType = "";
                    string compType = "";
                    if (ipapiIs.ContainsKey("asn") && ipapiIs["asn"] is Dictionary<string, object>)
                    {
                        Dictionary<string, object> asnObj = (Dictionary<string, object>)ipapiIs["asn"];
                        if (asnObj.ContainsKey("type")) asnType = Convert.ToString(asnObj["type"]).ToLowerInvariant();
                    }
                    if (ipapiIs.ContainsKey("company") && ipapiIs["company"] is Dictionary<string, object>)
                    {
                        Dictionary<string, object> compObj = (Dictionary<string, object>)ipapiIs["company"];
                        if (compObj.ContainsKey("type")) compType = Convert.ToString(compObj["type"]).ToLowerInvariant();
                    }
                    bool res2 = !dc2 && !proxy2 && !vpn2 && !tor2 && asnType != "hosting" && compType != "hosting";
                    res.isResidential = res1 && res2;
                    if (!res.isResidential)
                    {
                        purityLabel = (proxy2 || vpn2 || tor2 || isProxy) ? "代理/VPN/Tor 标记段" : "机房/IDC 段";
                    }
                    else if (asnType == "isp" && compType == "isp")
                    {
                        purityLabel = "双 ISP 原生家宽";
                    }
                    else
                    {
                        purityLabel = "原生住宅/ISP";
                    }
                }

                string purityStatus = res.isResidential ? "pass" : "warn";
                if (purityStatus == "warn" && res.overall == "pass") res.overall = "warn";
                res.items.Add(new CheckItem
                {
                    key = "purity",
                    label = "出口 IP 纯净度",
                    status = purityStatus,
                    value = res.exitIp + " · " + purityLabel,
                    detail = string.Format("{0} {1} | {2} ({3}ms)", res.country, res.city, res.isp, ms)
                });
                res.timezoneVerified = !string.IsNullOrEmpty(res.timezone);
                TimeZoneInfo.ClearCachedData();
                int localOffSec = (int)TimeZoneInfo.Local.GetUtcOffset(DateTime.UtcNow).TotalSeconds;
                int exitOffSec = localOffSec;
                if (ipData.ContainsKey("offset") && ipData["offset"] != null)
                {
                    try { exitOffSec = Convert.ToInt32(ipData["offset"]); } catch { }
                }
                bool tzMatches = (localOffSec == exitOffSec);
                if (!tzMatches && res.overall == "pass") res.overall = "warn";
                res.items.Add(new CheckItem
                {
                    key = "tz",
                    label = "时区一致性核验",
                    status = tzMatches ? "pass" : "warn",
                    value = tzMatches ? res.timezone : (res.timezone + " (与本机不符)"),
                    detail = tzMatches
                        ? "本机 Windows 时区与出口 IP 时区一致"
                        : "Windows 版 Chrome 不读 TZ 变量，请将系统时区改为出口一致，或改用模式 B (Docker 沙箱)"
                });
                res.items.Add(new CheckItem
                {
                    key = "lang",
                    label = "语言与指纹隔离",
                    status = "pass",
                    value = res.lang + " · 原生内核",
                    detail = "独立 Profile 目录隔离 Cookie，保留真实硬件指纹防伪造检测"
                });
            }
            else
            {
                res.overall = "warn";
                res.timezone = "America/Los_Angeles";
                res.timezoneVerified = false;
                res.lang = "en-US";
                res.items.Add(new CheckItem { key = "purity", label = "出口 IP 纯净度", status = "warn", value = "探测超时", detail = "代理已连通但 IP 体检接口超时，请检查节点联网" });
                res.items.Add(new CheckItem { key = "tz", label = "时区自动对齐", status = "warn", value = res.timezone + " (默认)", detail = "未能读取出口时区，回退美西标准时区" });
                res.items.Add(new CheckItem { key = "lang", label = "语言与指纹隔离", status = "pass", value = "en-US · 原生内核", detail = "独立 Profile 目录隔离" });
            }

            // 5. WebRTC Leak Protection
            res.items.Add(new CheckItem
            {
                key = "webrtc",
                label = "WebRTC 防漏策略",
                status = "pass",
                value = "强制禁用非代理 UDP",
                detail = "启动参数锁定 disable_non_proxied_udp + 禁 QUIC（保留 mDNS 本地 IP 隐藏）"
            });

            // 6. AI Reachability (claude.ai & chatgpt.com) + claude.ai/cdn-cgi/trace real exit IP verification
            string traceIp = "", traceLoc = "";
            if (cTrace == 0 && !string.IsNullOrEmpty(rawTrace))
            {
                Match mip = Regex.Match(rawTrace, @"(?m)^ip=([^\r\n]+)$");
                Match mloc = Regex.Match(rawTrace, @"(?m)^loc=([^\r\n]+)$");
                if (mip.Success) traceIp = mip.Groups[1].Value.Trim();
                if (mloc.Success) traceLoc = mloc.Groups[1].Value.Trim();
            }
            bool claudeOk = (c1 == 0 && (s1 == "200" || s1 == "301" || s1 == "302" || s1 == "403"));
            bool gptOk = (c2 == 0 && (s2 == "200" || s2 == "301" || s2 == "302" || s2 == "403"));
            bool traceDiff = (!string.IsNullOrEmpty(traceIp) && !string.IsNullOrEmpty(res.exitIp) && traceIp != res.exitIp);
            bool traceV6 = traceDiff && traceIp.Contains(":") && !res.exitIp.Contains(":");
            bool traceMismatch = traceDiff && !traceV6;
            bool traceCn = string.Equals(traceLoc, "CN", StringComparison.OrdinalIgnoreCase);

            string aiStatus = (claudeOk && gptOk && !traceMismatch && !traceV6 && !traceCn)
                ? "pass"
                : ((!claudeOk && !gptOk) || traceCn ? "fail" : "warn");
            if (aiStatus == "fail") res.overall = "fail";
            else if (aiStatus == "warn" && res.overall == "pass") res.overall = "warn";

            string aiDetail;
            if (traceCn) aiDetail = "严重：claude.ai 实见出口为中国大陆 (" + traceIp + ")，请检查分流规则！";
            else if (traceV6) aiDetail = string.Format("注意：claude.ai 实见出口为 IPv6 ({0}, {1})，与 IPv4 体检 IP ({2}) 不同；建议在节点服务端设置 IPv4 优先或禁用 IPv6 出站，避免 IPv6 落在机房段", traceIp, traceLoc, res.exitIp);
            else if (traceMismatch) aiDetail = string.Format("警告：claude.ai 实见 IP ({0}, {1}) 与体检 IP ({2}) 不一致，存在分流/负载分裂", traceIp, traceLoc, res.exitIp);
            else if (!string.IsNullOrEmpty(traceIp)) aiDetail = string.Format("claude.ai 实见出口一致：{0} ({1})", traceIp, traceLoc);
            else aiDetail = claudeOk ? "出口链路可直达 AI 服务，无阻断" : "当前节点无法访问 Claude，请检查出口地区或分流规则";

            res.items.Add(new CheckItem
            {
                key = "ai",
                label = "AI 官网可达性",
                status = aiStatus,
                value = string.Format("Claude {0} ({1}ms) · ChatGPT {2} ({3}ms)",
                    claudeOk ? "OK" : "ERR", ms1, gptOk ? "OK" : "ERR", ms2),
                detail = aiDetail
            });

            return res;
        }

        private static bool IsProfileBrowserRunning(string profileDir)
        {
            string lockPath = Path.Combine(profileDir, "lockfile");
            if (!File.Exists(lockPath)) return false;
            try
            {
                using (FileStream fs = new FileStream(lockPath, FileMode.Open, FileAccess.ReadWrite, FileShare.None))
                {
                    return false;
                }
            }
            catch (IOException)
            {
                return true;
            }
            catch (UnauthorizedAccessException)
            {
                return true;
            }
        }

        private static string LaunchIsolatedBrowser(Profile p, string targetUrl)
        {
            string pHost;
            int pPort;
            if (!CheckProxyPortAlive(p.proxy, out pHost, out pPort))
            {
                string pHostLabel = (pHost ?? "").Contains(":") ? ("[" + pHost + "]") : pHost;
                return string.Format("本地代理端口离线 ({0}:{1})，已拦截启动以防裸连暴露真实 IP", pHostLabel, pPort);
            }

            string exe = FindBrowserExe(p.browser);
            if (string.IsNullOrEmpty(exe)) return "未检测到系统 Chrome / Edge / Brave 浏览器";
            string profileDir = Path.Combine(_dataDir, "profiles", p.id);
            Directory.CreateDirectory(profileDir);

            string lang = (!string.IsNullOrEmpty(p.lastLang) && SafeLangRe.IsMatch(p.lastLang)) ? p.lastLang : "en-US";
            string url = "https://cateacc.github.io/check.html";
            Uri parsedUrl;
            if (string.Equals(targetUrl, "about:blank", StringComparison.OrdinalIgnoreCase))
            {
                url = "about:blank";
            }
            else if (!string.IsNullOrEmpty(targetUrl)
                && !Regex.IsMatch(targetUrl, "[\"'\\s]")
                && Uri.TryCreate(targetUrl, UriKind.Absolute, out parsedUrl)
                && (parsedUrl.Scheme == Uri.UriSchemeHttp || parsedUrl.Scheme == Uri.UriSchemeHttps))
            {
                url = parsedUrl.AbsoluteUri;
            }

            string chromeProxy = p.proxy.StartsWith("socks5h://", StringComparison.OrdinalIgnoreCase)
                ? "socks5://" + p.proxy.Substring("socks5h://".Length)
                : p.proxy;
            string activeProxyPath = Path.Combine(profileDir, ".zeroleak_active_proxy");
            bool profileBusy = IsProfileBrowserRunning(profileDir);
            if (profileBusy)
            {
                string activeProxy = "";
                try
                {
                    if (File.Exists(activeProxyPath)) activeProxy = File.ReadAllText(activeProxyPath, Encoding.UTF8).Trim();
                }
                catch { }
                if (string.IsNullOrEmpty(activeProxy) || !string.Equals(activeProxy, chromeProxy, StringComparison.OrdinalIgnoreCase))
                {
                    return "该环境的隔离浏览器仍在运行（或后台驻留），为确保新代理与防漏参数生效，请先关闭该浏览器窗口后再启动";
                }
            }

            bool isEdge = exe.EndsWith("msedge.exe", StringComparison.OrdinalIgnoreCase);
            string edgeGuard = isEdge
                ? " --disable-sync --disable-features=msImplicitSignIn,msEdgeAccountConsistency --no-service-autorun --disable-background-mode"
                : " --disable-sync";
            string cleanHost = string.IsNullOrEmpty(pHost) ? "127.0.0.1" : pHost.Trim('[', ']');
            string resolverRule = string.Format("MAP * ~NOTFOUND , EXCLUDE {0}", cleanHost);
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = exe;
            psi.Arguments = string.Format(
                "--user-data-dir=\"{0}\" --proxy-server=\"{1}\" --host-resolver-rules=\"{2}\" --lang={3} --force-webrtc-ip-handling-policy=disable_non_proxied_udp --disable-quic --no-first-run --no-default-browser-check{4} \"{5}\"",
                profileDir, chromeProxy, resolverRule, lang, edgeGuard, url);
            psi.UseShellExecute = false;
            Process.Start(psi);
            if (!profileBusy)
            {
                try { File.WriteAllText(activeProxyPath, chromeProxy, new UTF8Encoding(false)); } catch { }
            }
            return null;
        }

        private static string LaunchIsolatedTerminal(Profile p)
        {
            string pHost;
            int pPort;
            if (!CheckProxyPortAlive(p.proxy, out pHost, out pPort))
            {
                return string.Format("本地代理端口离线 ({0}:{1})，已拦截启动以防裸连暴露真实 IP", pHost, pPort);
            }

            string tz = (!string.IsNullOrEmpty(p.lastTimezone) && SafeTzRe.IsMatch(p.lastTimezone)) ? p.lastTimezone : "America/Los_Angeles";
            string safeLang = (!string.IsNullOrEmpty(p.lastLang) && SafeLangRe.IsMatch(p.lastLang)) ? p.lastLang : "en-US";
            string lang = safeLang + ".UTF-8";
            string curlProxy = p.proxy.StartsWith("socks5://", StringComparison.OrdinalIgnoreCase)
                ? "socks5h://" + p.proxy.Substring("socks5://".Length)
                : p.proxy;
            string httpProxy = p.proxy.StartsWith("socks5h://", StringComparison.OrdinalIgnoreCase)
                ? "http://" + p.proxy.Substring("socks5h://".Length)
                : (p.proxy.StartsWith("socks5://", StringComparison.OrdinalIgnoreCase)
                    ? "http://" + p.proxy.Substring("socks5://".Length)
                    : p.proxy);

            int hpCode; long hpMs;
            RunCurl(httpProxy, "https://claude.ai/", 4, true, out hpCode, out hpMs);
            if (hpCode != 0)
            {
                return string.Format("当前端口不支持 HTTP 代理 ({0})，Claude Code 仅支持 HTTP 代理，请在 v2rayN (10808) 或 Clash (7897) 使用混合端口", httpProxy);
            }

            string staticBannerCmd =
                "$Host.UI.RawUI.WindowTitle = 'ZeroLeak CLI · ' + $env:ZL_PROFILE_NAME; " +
                "Write-Host '========================================================' -ForegroundColor DarkGray; " +
                "Write-Host '  ZeroLeak Isolated AI CLI Terminal' -ForegroundColor White; " +
                "Write-Host ('  Profile : ' + $env:ZL_PROFILE_NAME) -ForegroundColor Gray; " +
                "Write-Host ('  HTTP(S) : ' + $env:ZL_HTTP_PROXY) -ForegroundColor Gray; " +
                "Write-Host ('  SOCKS   : ' + $env:ZL_PROXY) -ForegroundColor Gray; " +
                "Write-Host ('  Timezone: ' + $env:ZL_TZ) -ForegroundColor Gray; " +
                "Write-Host '  Privacy : DISABLE_TELEMETRY=1 | DO_NOT_TRACK=1 | NONESSENTIAL_TRAFFIC=1' -ForegroundColor DarkCyan; " +
                "Write-Host '  Notice  : Claude Code auto-update disabled; run update manually when needed' -ForegroundColor DarkGray; " +
                "Write-Host '========================================================' -ForegroundColor DarkGray; " +
                "Write-Host 'Ready for: claude / codex / gemini (HTTP_PROXY + NODE_USE_ENV_PROXY=1 isolated)' -ForegroundColor Green";

            string sysPs = Path.Combine(Environment.SystemDirectory, "WindowsPowerShell\\v1.0\\powershell.exe");
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = File.Exists(sysPs) ? sysPs : "powershell.exe";
            psi.Arguments = "-NoExit -Command \"" + staticBannerCmd + "\"";
            psi.UseShellExecute = false;
            psi.EnvironmentVariables["ZL_PROFILE_NAME"] = p.name ?? "";
            psi.EnvironmentVariables["ZL_HTTP_PROXY"] = httpProxy;
            psi.EnvironmentVariables["ZL_PROXY"] = curlProxy;
            psi.EnvironmentVariables["ZL_TZ"] = tz;
            psi.EnvironmentVariables["HTTP_PROXY"] = httpProxy;
            psi.EnvironmentVariables["HTTPS_PROXY"] = httpProxy;
            psi.EnvironmentVariables["ALL_PROXY"] = curlProxy;
            psi.EnvironmentVariables["http_proxy"] = httpProxy;
            psi.EnvironmentVariables["https_proxy"] = httpProxy;
            psi.EnvironmentVariables["all_proxy"] = curlProxy;
            psi.EnvironmentVariables["NODE_USE_ENV_PROXY"] = "1";
            psi.EnvironmentVariables["DISABLE_TELEMETRY"] = "1";
            psi.EnvironmentVariables["DO_NOT_TRACK"] = "1";
            psi.EnvironmentVariables["CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC"] = "1";
            psi.EnvironmentVariables["NO_PROXY"] = "localhost,127.0.0.1";
            psi.EnvironmentVariables["no_proxy"] = "localhost,127.0.0.1";
            psi.EnvironmentVariables["TZ"] = tz;
            psi.EnvironmentVariables["LANG"] = lang;
            Process.Start(psi);
            return null;
        }

        private static string ResolveWindowsTimeZone(string iana)
        {
            if (string.IsNullOrEmpty(iana)) return null;
            Dictionary<string, string> map = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase)
            {
                // US & Canada
                { "America/Los_Angeles", "Pacific Standard Time" },
                { "America/Vancouver", "Pacific Standard Time" },
                { "America/Tijuana", "Pacific Standard Time" },
                { "America/Denver", "Mountain Standard Time" },
                { "America/Phoenix", "US Mountain Standard Time" },
                { "America/Chicago", "Central Standard Time" },
                { "America/Dallas", "Central Standard Time" },
                { "America/Houston", "Central Standard Time" },
                { "America/Winnipeg", "Central Standard Time" },
                { "America/New_York", "Eastern Standard Time" },
                { "America/Toronto", "Eastern Standard Time" },
                { "America/Detroit", "Eastern Standard Time" },
                { "America/Miami", "Eastern Standard Time" },
                { "America/Anchorage", "Alaskan Standard Time" },
                { "Pacific/Honolulu", "Hawaiian Standard Time" },
                // Asia & Oceania
                { "Asia/Shanghai", "China Standard Time" },
                { "Asia/Chongqing", "China Standard Time" },
                { "Asia/Hong_Kong", "China Standard Time" },
                { "Asia/Macau", "China Standard Time" },
                { "Asia/Taipei", "Taipei Standard Time" },
                { "Asia/Tokyo", "Tokyo Standard Time" },
                { "Asia/Seoul", "Korea Standard Time" },
                { "Asia/Singapore", "Singapore Standard Time" },
                { "Asia/Kuala_Lumpur", "Singapore Standard Time" },
                { "Asia/Bangkok", "SE Asia Standard Time" },
                { "Asia/Ho_Chi_Minh", "SE Asia Standard Time" },
                { "Asia/Jakarta", "SE Asia Standard Time" },
                { "Asia/Kolkata", "India Standard Time" },
                { "Asia/Dubai", "Arabian Standard Time" },
                { "Australia/Sydney", "AUS Eastern Standard Time" },
                { "Australia/Melbourne", "AUS Eastern Standard Time" },
                { "Pacific/Auckland", "New Zealand Standard Time" },
                // Europe
                { "Europe/London", "GMT Standard Time" },
                { "Europe/Dublin", "GMT Standard Time" },
                { "Europe/Lisbon", "GMT Standard Time" },
                { "Europe/Paris", "Romance Standard Time" },
                { "Europe/Brussels", "Romance Standard Time" },
                { "Europe/Madrid", "Romance Standard Time" },
                { "Europe/Berlin", "W. Europe Standard Time" },
                { "Europe/Frankfurt", "W. Europe Standard Time" },
                { "Europe/Amsterdam", "W. Europe Standard Time" },
                { "Europe/Zurich", "W. Europe Standard Time" },
                { "Europe/Rome", "W. Europe Standard Time" },
                { "Europe/Stockholm", "W. Europe Standard Time" },
                { "Europe/Warsaw", "Central European Standard Time" },
                { "Europe/Helsinki", "FLE Standard Time" },
                { "Europe/Moscow", "Russian Standard Time" },
                { "Europe/Istanbul", "Turkey Standard Time" },
                { "UTC", "UTC" },
                { "Etc/UTC", "UTC" }
            };
            string winTz;
            return map.TryGetValue(iana, out winTz) ? winTz : null;
        }

        private static string ApplyWindowsTimeZone(string winTzId)
        {
            string tzutil = Path.Combine(Environment.SystemDirectory, "tzutil.exe");
            ProcessStartInfo psi = new ProcessStartInfo();
            psi.FileName = File.Exists(tzutil) ? tzutil : "tzutil.exe";
            psi.Arguments = "/s \"" + winTzId + "\"";
            psi.UseShellExecute = true;
            psi.Verb = "runas";
            psi.WindowStyle = ProcessWindowStyle.Hidden;
            try
            {
                using (Process proc = Process.Start(psi))
                {
                    if (proc == null) return "无法启动 tzutil.exe";
                    if (!proc.WaitForExit(15000)) return "修改时区超时";
                    if (proc.ExitCode != 0) return "tzutil 执行失败 (exit " + proc.ExitCode + ")";
                    return null;
                }
            }
            catch (System.ComponentModel.Win32Exception wex)
            {
                if (wex.NativeErrorCode == 1223) return "已取消 UAC 授权，可点「系统时区设置」手动切换";
                return "修改时区失败: " + wex.Message;
            }
            catch (Exception ex)
            {
                return "修改时区失败: " + ex.Message;
            }
        }
    }
}
