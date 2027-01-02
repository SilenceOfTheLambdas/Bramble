// Tells Bramble when Ctrl+Alt+B is pressed, whichever app is in use.
//
// It asks Windows for that one key combination and is told about no other keys.
// Usage: hotkey.exe <process id of Bramble>; it ends when that process does.
// It prints "ready" or "taken" once, then "press" for each press.
//
// While Bramble is after the mouse pointer it also says when to leave it alone.
// Told "watch", it prints "busy" while a mouse button is held or the pointer is on a
// screen that something fills, and "free" otherwise, until told "rest".
//
// It also does what Godot cannot. Told "hide <window>", it keeps that window off the
// taskbar. Told "single", it prints "second" if Bramble is already running, and the
// helper of the first one prints "called". Told "startup ask", "startup on" or
// "startup off", it prints whether Bramble starts with Windows.
//
// For resting on top of windows it only looks at where windows are, not at their titles
// or contents. Told "perches", it prints "perch <window> <left> <right> <top> <in use>
// <window's left> <window's right>" for each stretch of a top edge that can be seen, then
// "perches". Told "follow <window> <from> <to>", it prints "at <window> <left> <right>
// <top>" whenever that window moves, "covered <window>" when another one hides the edge
// between those distances from its left side, and "gone <window>" when it is closed,
// minimised or maximised, until told "unfollow".
//
// Told "videos on", it looks about once a second for a window playing YouTube or Twitch: an
// app that Windows says is playing something, with that name in its title. Titles are only
// compared, and never kept or passed on. It prints "video <window> <left> <top> <right>
// <bottom> <1 if full screen>" when there is one or it moves, and "no-video" when it stops,
// until told "videos off".
//
// Told "music on", it looks for music: Spotify or YouTube Music playing, or a YouTube video
// that calls itself music (see HasMusicClues) and has a steady beat. It listens to that one
// app (see beat.cs) and prints "music <beats a minute, or 0> <ms to the next beat>" every two
// seconds, followed by 1 if the song is a YouTube video, and "no-music" when it stops, until told "music off". Song titles are only
// compared, to tell one song from the next.
//
// While noticing it also prints "pc low", "pc plugged", "pc busy" or "pc disk" (see pc.cs).
//
// Build: helpers\build.ps1
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using Microsoft.Win32;
using Windows.Foundation;
using Windows.Media.Control;

static class Hotkey
{
    const uint Alt = 1, Control = 2, NoRepeat = 0x4000;
    const uint HotkeyMessage = 0x0312;

    [StructLayout(LayoutKind.Sequential)]
    struct Message
    {
        public IntPtr Window;
        public uint Kind;
        public IntPtr W, L;
        public uint Time;
        public int X, Y;
    }

    [DllImport("user32.dll")]
    static extern bool RegisterHotKey(IntPtr window, int id, uint modifiers, uint key);

    [DllImport("user32.dll")]
    static extern int GetMessage(out Message message, IntPtr window, uint first, uint last);

    [DllImport("user32.dll")]
    static extern short GetAsyncKeyState(int key);

    [DllImport("shell32.dll")]
    static extern int SHQueryUserNotificationState(out int state);

    static readonly object Voice = new object();
    static volatile bool watching, asked, videosWanted, musicWanted, noticing;

    [StructLayout(LayoutKind.Sequential)]
    struct LastInput
    {
        public uint Size, Time;
    }

    [DllImport("user32.dll")]
    static extern bool GetLastInputInfo(ref LastInput last);

    [DllImport("kernel32.dll")]
    static extern IntPtr OpenProcess(uint access, bool inherit, uint id);

    [DllImport("kernel32.dll")]
    static extern bool CloseHandle(IntPtr handle);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    static extern bool QueryFullProcessImageName(IntPtr process, int flags, StringBuilder path, ref int size);
    static string program;
    static Mutex single;

    [DllImport("user32.dll")]
    static extern int GetWindowLong(IntPtr window, int index);

    [DllImport("user32.dll")]
    static extern int SetWindowLong(IntPtr window, int index, int value);

    [DllImport("user32.dll")]
    static extern bool ShowWindow(IntPtr window, int how);

    [DllImport("user32.dll")]
    static extern bool IsWindow(IntPtr window);

    [StructLayout(LayoutKind.Sequential)]
    struct Box
    {
        public int Left, Top, Right, Bottom;
    }

    class Seen
    {
        public IntPtr Window;
        public Box At;
    }

    delegate bool Visit(IntPtr window, IntPtr extra);

    [DllImport("user32.dll")]
    static extern bool EnumWindows(Visit visit, IntPtr extra);

    [DllImport("user32.dll")]
    static extern bool EnumChildWindows(IntPtr parent, Visit visit, IntPtr extra);

    [DllImport("user32.dll")]
    static extern bool IsWindowVisible(IntPtr window);

    [DllImport("user32.dll")]
    static extern bool IsIconic(IntPtr window);

    [DllImport("user32.dll")]
    static extern bool IsZoomed(IntPtr window);

    [DllImport("user32.dll")]
    static extern int GetWindowTextLength(IntPtr window);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern int GetClassName(IntPtr window, StringBuilder name, int size);

    [DllImport("user32.dll")]
    static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    static extern bool SetLayeredWindowAttributes(IntPtr window, uint key, byte alpha, uint flags);
    [DllImport("user32.dll")]
    static extern uint GetWindowThreadProcessId(IntPtr window, out uint process);

    [DllImport("user32.dll")]
    static extern int GetSystemMetrics(int what);

    [DllImport("user32.dll")]
    static extern bool SetProcessDpiAwarenessContext(IntPtr context);

    [DllImport("dwmapi.dll")]
    static extern int DwmGetWindowAttribute(IntPtr window, int what, out Box value, int size);

    [DllImport("dwmapi.dll")]
    static extern int DwmGetWindowAttribute(IntPtr window, int what, out int value, int size);

    static uint brambleId;
    static readonly object Followed = new object();
    static IntPtr follow;
    static int followFrom, followTo;

    static void Say(string word)
    {
        lock (Voice)
        {
            Console.Out.Write(word + "\n");
            Console.Out.Flush();
        }
    }

    static void Listen()
    {
        string word;
        while ((word = Console.In.ReadLine()) != null)
        {
            string[] parts = word.Trim().Split(' ');
            switch (parts[0])
            {
                case "watch": asked = true; watching = true; break;
                case "rest": watching = false; break;
                case "screen": WatchScreen(parts[1] == "on"); break;
                case "single": BeTheOnlyOne(); break;
                case "startup": StartUp(parts[1]); break;
                case "perches": ListPerches(); break;
                case "follow":
                    lock (Followed)
                    {
                        follow = new IntPtr(long.Parse(parts[1]));
                        followFrom = int.Parse(parts[2]);
                        followTo = int.Parse(parts[3]);
                    }
                    break;
                case "videos": videosWanted = parts[1] == "on"; break;
                case "music": musicWanted = parts[1] == "on"; break;
                case "notice": noticing = parts[1] == "on"; break;
                case "games": gameList = word.Trim().Substring(6); break;
                case "mark": Mark(parts[1] == "game"); break;
                case "unfollow":
                    lock (Followed) follow = IntPtr.Zero;
                    break;
                case "through":
                    var mark = new IntPtr(long.Parse(parts[1]));
                    Begin(() => LetClicksThrough(mark));
                    break;
                case "hide":
                    var window = new IntPtr(long.Parse(parts[1]));
                    Begin(() => KeepOffTaskbar(window));
                    break;
            }
        }
        watching = false;
    }

    // For scorch marks. Godot's own setting only passes clicks to Bramble's other windows.
    static void LetClicksThrough(IntPtr window)
    {
        const int ExtendedStyle = -20, ClickThrough = 0x20, Layered = 0x80000, ByAlpha = 2;
        while (IsWindow(window))
        {
            int style = GetWindowLong(window, ExtendedStyle);
            if ((style & (ClickThrough | Layered)) != (ClickThrough | Layered))
            {
                SetWindowLong(window, ExtendedStyle, style | ClickThrough | Layered);
                SetLayeredWindowAttributes(window, 0, 255, ByAlpha);
            }
            Thread.Sleep(100);
        }
    }

    // Tool windows have no taskbar button. Godot sets the style again now and then.
    static void KeepOffTaskbar(IntPtr window)
    {
        const int ExtendedStyle = -20, AppWindow = 0x40000, ToolWindow = 0x80, Hide = 0, ShowInactive = 8;
        while (IsWindow(window))
        {
            int style = GetWindowLong(window, ExtendedStyle);
            if ((style & AppWindow) != 0 || (style & ToolWindow) == 0)
            {
                ShowWindow(window, Hide);  // the taskbar only looks when a window appears
                SetWindowLong(window, ExtendedStyle, style & ~AppWindow | ToolWindow);
                ShowWindow(window, ShowInactive);
            }
            Thread.Sleep(100);
        }
    }

    static void BeTheOnlyOne()
    {
        bool first;
        single = new Mutex(false, @"Local\BrambleDragon", out first);
        var called = new EventWaitHandle(false, EventResetMode.AutoReset, @"Local\BrambleDragonCalled");
        if (!first)
        {
            called.Set();
            Say("second");
            return;
        }
        Begin(() => { while (called.WaitOne()) Say("called"); });
    }

    // The same list that Task Manager shows, for this user only.
    static void StartUp(string what)
    {
        using (RegistryKey list = Registry.CurrentUser.CreateSubKey(@"Software\Microsoft\Windows\CurrentVersion\Run"))
        {
            if (what == "off")
                list.DeleteValue("Bramble", false);
            // When asked, too: the folder may have been moved since.
            else if (what == "on" || list.GetValue("Bramble") != null)
                list.SetValue("Bramble", "\"" + program + "\"");
            Say(list.GetValue("Bramble") != null ? "startup-on" : "startup-off");
        }
    }

    static bool IsButtonHeld()
    {
        foreach (int button in new[] { 1, 2, 4, 5, 6 })  // left, right, middle and the side buttons
            if ((GetAsyncKeyState(button) & 0x8000) != 0)
                return true;
        return false;
    }

    static bool IsFullScreen()
    {
        int state;  // 2 to 4: a full-screen app, a full-screen game, or a presentation
        return SHQueryUserNotificationState(out state) == 0 && state >= 2 && state <= 4;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct Spot { public int X, Y; }

    [DllImport("user32.dll")]
    static extern bool GetCursorPos(out Spot at);

    [DllImport("user32.dll")]
    static extern IntPtr MonitorFromPoint(Spot at, int otherwise);

    // Whether the screen under this point is the one given over to something full screen.
    // The pointer is left alone there, but not on your other screens.
    static bool IsTakenOver(Spot pointer)
    {
        int state;
        if (SHQueryUserNotificationState(out state) != 0 || state < 2 || state > 4)
            return false;
        if (state == 4)  // presenting: hands off everywhere
            return true;
        const int Style = -16, ExtendedStyle = -20, Caption = 0xC00000, ClickThrough = 0x20, Topmost = 0x8;
        IntPtr screen = MonitorFromPoint(pointer, 2);
        var info = new Monitor();
        info.Size = Marshal.SizeOf(info);
        if (!GetMonitorInfo(screen, ref info))
            return true;
        long quarter = (long)(info.All.Right - info.All.Left) * (info.All.Bottom - info.All.Top) / 4;
        bool taken = false;
        EnumWindows((window, extra) =>
        {
            uint process;
            GetWindowThreadProcessId(window, out process);
            int extended = GetWindowLong(window, ExtendedStyle);
            Box box;
            if (process == brambleId || !IsOnScreen(window) || (extended & ClickThrough) != 0
                || MonitorFromWindow(window, 2) != screen || !Frame(window, out box))
                return true;
            var kind = new StringBuilder(32);
            GetClassName(window, kind, kind.Capacity);
            if (kind.ToString() == "Progman" || kind.ToString() == "WorkerW")  // the desktop
                return true;
            // A maximised window keeps its title bar; full screen ones do without.
            if (FillsScreen(window, box) && (GetWindowLong(window, Style) & Caption) != Caption)
            {
                taken = true;
                return false;
            }
            // Stop at the first ordinary window of any size. Taskbars and overlays float above.
            return (extended & Topmost) != 0 || (long)(box.Right - box.Left) * (box.Bottom - box.Top) < quarter;
        }, IntPtr.Zero);
        return taken;
    }

    static Timer screenTimer;

    // Says "full" or "clear" while scorch marks are about, so that they stay off full-screen apps.
    static void WatchScreen(bool on)
    {
        if (screenTimer != null)
            screenTimer.Dispose();
        screenTimer = null;
        bool? said = null;
        if (on)
            screenTimer = new Timer(delegate
            {
                bool full = IsFullScreen();
                if (full != said)
                    Say(full ? "full" : "clear");
                said = full;
            }, null, 0, 500);
    }

    // Programs the user has marked, one a line: "+path" is a game and "-path" is not.
    static string gameList, lastPath;

    static void Mark(bool game)
    {
        string file = gameList, path = lastPath;
        if (file == null || path == null)
            return;
        try
        {
            var lines = new List<string>();
            if (System.IO.File.Exists(file))
                foreach (string line in System.IO.File.ReadAllLines(file))
                    if (line.Length > 1 && !line.Substring(1).Equals(path, StringComparison.OrdinalIgnoreCase))
                        lines.Add(line);
            lines.Add((game ? "+" : "-") + path);
            System.IO.File.WriteAllLines(file, lines.ToArray());
            Say("marked");
        }
        catch (System.IO.IOException) { }
        catch (UnauthorizedAccessException) { }
    }

    static bool? Marked(string path)
    {
        string file = gameList;
        try
        {
            if (file != null && System.IO.File.Exists(file))
                foreach (string line in System.IO.File.ReadAllLines(file))
                    if (line.Length > 1 && line.Substring(1).Equals(path, StringComparison.OrdinalIgnoreCase))
                        return line[0] == '+';
        }
        catch (System.IO.IOException) { }
        return null;
    }

    // Marked games, and where games are usually installed. The path goes no further.
    static bool IsGame(uint process, bool exclusive)
    {
        const uint QueryLimited = 0x1000;
        IntPtr handle = OpenProcess(QueryLimited, false, process);
        if (handle == IntPtr.Zero)
            return exclusive;
        var path = new StringBuilder(1024);
        int size = path.Capacity;
        bool known = QueryFullProcessImageName(handle, 0, path, ref size);
        CloseHandle(handle);
        if (!known)
            return exclusive;
        string where = path.ToString().ToLowerInvariant();
        // Opening the tray menu puts the taskbar in use, which nobody means to mark.
        if (!where.EndsWith("\\explorer.exe"))
            lastPath = path.ToString();
        bool? marked = Marked(path.ToString());
        if (marked != null)
            return marked.Value;
        if (Games.IsNeverGuessed(path.ToString()))
            return false;
        if (exclusive)
            return true;
        if (where.Contains("\\epic games\\launcher\\") || where.Contains("\\riot client\\"))
            return false;
        foreach (string folder in new[] { "\\steamapps\\common\\", "\\epic games\\", "\\riot games\\", "\\xboxgames\\", "\\gog galaxy\\games\\" })
            if (where.Contains(folder))
                return true;
        return false;
    }

    // Apps from the Microsoft Store are all shown in a window of one host program. The one
    // that matters is whichever owns what is inside.
    static uint Within(IntPtr window, uint process)
    {
        if (!PathOf(process).EndsWith("\\ApplicationFrameHost.exe", StringComparison.OrdinalIgnoreCase))
            return process;
        uint inside = process;
        EnumChildWindows(window, (child, extra) =>
        {
            uint id;
            GetWindowThreadProcessId(child, out id);
            if (id == process)
                return true;
            inside = id;
            return false;
        }, IntPtr.Zero);
        return inside;
    }

    static string NameOf(uint process)
    {
        string path = PathOf(process);
        return path.Length > 0 ? Games.Name(path) : "";
    }

    static string PathOf(uint process)
    {
        const uint QueryLimited = 0x1000;
        IntPtr handle = OpenProcess(QueryLimited, false, process);
        if (handle == IntPtr.Zero)
            return "";
        var path = new StringBuilder(1024);
        int size = path.Capacity;
        bool known = QueryFullProcessImageName(handle, 0, path, ref size);
        CloseHandle(handle);
        return known ? path.ToString() : "";
    }

    static bool IsRunning(uint id)
    {
        try { return !Process.GetProcessById((int)id).HasExited; }
        catch (ArgumentException) { return false; }
        catch (InvalidOperationException) { return false; }
        catch (System.ComponentModel.Win32Exception) { return true; }  // not ours to look at
    }

    // Once a second while asked: "activity <seconds idle> <a number for the program in use>
    // <1 if a game> <1 if it fills its screen> <x> <y of its middle>". No names or titles.
    // While a game's window can be seen, whether or not it is the one in use, also "game <left>
    // <top> <right> <bottom> <1 if it fills its screen> <its name>", and "no-game" after.
    // "last <name>" says what the program in use is called, for the menu to ask about.
    static void Notice()
    {
        string seen = "0 0 0 0 0";
        uint playing = 0;
        int since = 0;
        IntPtr theGame = IntPtr.Zero;
        string name = "";
        bool shown = false, exclusively = false;
        string named = null;
        while (true)
        {
            Thread.Sleep(noticing ? 1000 : 200);
            if (!noticing)
            {
                if (shown)
                    Say("no-game");
                shown = false;
                named = null;
                continue;
            }
            if (playing != 0 && !IsRunning(playing))
            {
                if (Environment.TickCount - since < 180000)
                    Say("gamequit");  // closed within three minutes of first being seen
                playing = 0;
            }
            var last = new LastInput();
            last.Size = (uint)Marshal.SizeOf(last);
            uint idle = GetLastInputInfo(ref last) ? ((uint)Environment.TickCount - last.Time) / 1000 : 0;
            IntPtr window = GetForegroundWindow();
            uint process = 0;
            if (window != IntPtr.Zero)
                GetWindowThreadProcessId(window, out process);
            if (process != 0)
                process = Within(window, process);
            Box box;
            if (process != 0 && process != brambleId && Frame(window, out box))
            {
                var kind = new StringBuilder(64);
                GetClassName(window, kind, kind.Capacity);
                bool desktop = kind.ToString() == "Progman" || kind.ToString() == "WorkerW";
                int state;  // 3: a full-screen game
                bool exclusive = SHQueryUserNotificationState(out state) == 0 && state == 3;
                bool game = !desktop && IsGame(process, exclusive);
                if (lastPath != null && lastPath != named)
                {
                    named = lastPath;
                    Say("last " + Games.Label(named));
                }
                if (game && process != playing)
                {
                    playing = process;
                    since = Environment.TickCount;
                    name = NameOf(process);
                }
                if (game)
                {
                    theGame = window;
                    exclusively = exclusive;
                }
                else if (process == playing)  // you have said it is not one
                {
                    playing = 0;
                    theGame = IntPtr.Zero;
                }
                bool fills = !desktop && (exclusive || FillsScreen(window, box));
                seen = process + " " + (game ? 1 : 0) + " " + (fills ? 1 : 0) + " " + (box.Left + box.Right) / 2 + " " + (box.Top + box.Bottom) / 2;
            }
            // Before "activity", so that the name is known when the game is first remarked on.
            Box there;
            if (playing != 0 && theGame != IntPtr.Zero && IsWindow(theGame) && IsOnScreen(theGame) && Frame(theGame, out there))
            {
                bool full = exclusively || FillsScreen(theGame, there);
                Say("game " + there.Left + " " + there.Top + " " + there.Right + " " + there.Bottom + " " + (full ? 1 : 0) + " " + name);
                shown = true;
            }
            else if (shown)
            {
                Say("no-game");
                shown = false;
            }
            Say("activity " + idle + " " + seen);
            foreach (string news in Pc.Look())
                Say("pc " + news);
        }
    }

    static void Watch()
    {
        string said = null;
        bool fullScreen = false;
        for (int turn = 0; ; turn++)
        {
            if (!watching)
            {
                said = null;
                turn = -1;
                Thread.Sleep(50);
                continue;
            }
            if (asked)
                said = null;
            asked = false;
            Spot pointer;
            if (turn % 5 == 0)
                fullScreen = GetCursorPos(out pointer) && IsTakenOver(pointer);
            string now = fullScreen || IsButtonHeld() ? "busy" : "free";
            if (now != said)
                Say(now);
            said = now;
            Thread.Sleep(10);
        }
    }

    // The frame as it is drawn, without the invisible border that Windows adds, counted
    // from the top left of all the screens together, as Godot does.
    static bool Frame(IntPtr window, out Box box)
    {
        const int ExtendedFrame = 9, Left = 76, Top = 77;
        if (DwmGetWindowAttribute(window, ExtendedFrame, out box, 16) != 0)
            return false;
        int x = GetSystemMetrics(Left), y = GetSystemMetrics(Top);
        box.Left -= x; box.Right -= x; box.Top -= y; box.Bottom -= y;
        return box.Right > box.Left && box.Bottom > box.Top;
    }

    static bool IsOnScreen(IntPtr window)
    {
        const int Cloaked = 14;
        int cloaked;
        return IsWindowVisible(window) && !IsIconic(window)
            && !(DwmGetWindowAttribute(window, Cloaked, out cloaked, 4) == 0 && cloaked != 0);
    }

    // Every window that hides what is behind it, from front to back, except Bramble's.
    static List<Seen> Windows()
    {
        const int ExtendedStyle = -20, ClickThrough = 0x20;
        var seen = new List<Seen>();
        EnumWindows((window, extra) =>
        {
            uint process;
            GetWindowThreadProcessId(window, out process);
            Box box;
            if (process != brambleId && IsOnScreen(window) && (GetWindowLong(window, ExtendedStyle) & ClickThrough) == 0 && Frame(window, out box))
                seen.Add(new Seen { Window = window, At = box });
            return true;
        }, IntPtr.Zero);
        return seen;
    }

    static bool IsOrdinary(IntPtr window)
    {
        const int ExtendedStyle = -20, ToolWindow = 0x80;
        if (IsZoomed(window) || GetWindowTextLength(window) == 0 || (GetWindowLong(window, ExtendedStyle) & ToolWindow) != 0)
            return false;
        var name = new StringBuilder(64);
        GetClassName(window, name, name.Capacity);
        string kind = name.ToString();
        return kind != "Progman" && kind != "WorkerW" && kind != "Shell_TrayWnd";
    }

    // Whether a window in front reaches the strip along this height, where Bramble lies.
    static bool Hides(Box front, int top)
    {
        return front.Top < top + 15 && front.Bottom > top - 40;
    }

    static void ListPerches()
    {
        List<Seen> seen = Windows();
        IntPtr used = GetForegroundWindow();
        for (int i = 0; i < seen.Count; i++)
        {
            if (!IsOrdinary(seen[i].Window))
                continue;
            Box at = seen[i].At;
            var free = new List<int[]> { new[] { at.Left, at.Right } };
            for (int j = 0; j < i; j++)
            {
                Box front = seen[j].At;
                if (!Hides(front, at.Top))
                    continue;
                var left = new List<int[]>();
                foreach (int[] part in free)
                {
                    if (Math.Min(part[1], front.Left) > part[0])
                        left.Add(new[] { part[0], Math.Min(part[1], front.Left) });
                    if (part[1] > Math.Max(part[0], front.Right))
                        left.Add(new[] { Math.Max(part[0], front.Right), part[1] });
                }
                free = left;
            }
            foreach (int[] part in free)
                if (part[1] - part[0] > 100)
                    Say("perch " + seen[i].Window.ToInt64() + " " + part[0] + " " + part[1] + " " + at.Top + " "
                        + (seen[i].Window == used ? 1 : 0) + " " + at.Left + " " + at.Right);
        }
        Say("perches");
    }

    static bool IsCovered(IntPtr window, Box at, int from, int to)
    {
        foreach (Seen other in Windows())
        {
            if (other.Window == window)
                return false;
            if (Hides(other.At, at.Top) && other.At.Left < at.Left + to && other.At.Right > at.Left + from)
                return true;
        }
        return false;
    }

    static void Follow()
    {
        IntPtr last = IntPtr.Zero;
        var was = new Box();
        int covered = 0;
        for (int turn = 0; ; turn++)
        {
            IntPtr window;
            int from, to;
            lock (Followed) { window = follow; from = followFrom; to = followTo; }
            if (window == IntPtr.Zero)
            {
                last = window;
                Thread.Sleep(50);
                continue;
            }
            bool isNew = window != last;
            if (isNew)
                covered = 0;
            last = window;
            Box at = was;
            if (!IsWindow(window) || !IsOnScreen(window) || IsZoomed(window) || !Frame(window, out at))
            {
                lock (Followed) if (follow == window) follow = IntPtr.Zero;
                Say("gone " + window.ToInt64());
                continue;
            }
            if (isNew || at.Left != was.Left || at.Right != was.Right || at.Top != was.Top)
                Say("at " + window.ToInt64() + " " + at.Left + " " + at.Right + " " + at.Top);
            was = at;
            if (turn % 30 == 0)  // about four times a second; a passing menu does not count
            {
                covered = IsCovered(window, at, from, to) ? covered + 1 : 0;
                if (covered == 5)
                    Say("covered " + window.ToInt64());
            }
            Thread.Sleep(8);
        }
    }

    [StructLayout(LayoutKind.Sequential)]
    struct Monitor
    {
        public int Size;
        public Box All, Work;
        public int Flags;
    }

    [DllImport("user32.dll")]
    static extern IntPtr MonitorFromWindow(IntPtr window, int otherwise);

    [DllImport("user32.dll")]
    static extern bool GetMonitorInfo(IntPtr monitor, ref Monitor info);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern int GetWindowText(IntPtr window, StringBuilder text, int size);

    static bool FillsScreen(IntPtr window, Box at)
    {
        var info = new Monitor();
        info.Size = Marshal.SizeOf(info);
        if (!GetMonitorInfo(MonitorFromWindow(window, 2), ref info))
            return false;
        int x = GetSystemMetrics(76), y = GetSystemMetrics(77);
        return at.Left <= info.All.Left - x && at.Top <= info.All.Top - y && at.Right >= info.All.Right - x && at.Bottom >= info.All.Bottom - y;
    }

    static GlobalSystemMediaTransportControlsSessionManager media;

    // What Windows knows of the apps that play things.
    static IList<GlobalSystemMediaTransportControlsSession> Sessions()
    {
        if (media == null)
        {
            IAsyncOperation<GlobalSystemMediaTransportControlsSessionManager> asking = GlobalSystemMediaTransportControlsSessionManager.RequestAsync();
            while (asking.Status == AsyncStatus.Started)
                Thread.Sleep(5);
            media = asking.GetResults();
        }
        var list = new List<GlobalSystemMediaTransportControlsSession>();
        foreach (GlobalSystemMediaTransportControlsSession session in media.GetSessions())
            list.Add(session);
        return list;
    }

    // The names of the apps that are playing something.
    static List<string> Players()
    {
        var players = new List<string>();
        foreach (GlobalSystemMediaTransportControlsSession session in Sessions())
            if (session.GetPlaybackInfo().PlaybackStatus == GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing)
                players.Add(session.SourceAppUserModelId.ToLowerInvariant());
        return players;
    }

    static bool IsPlayer(List<string> players, IntPtr window)
    {
        uint id;
        GetWindowThreadProcessId(window, out id);
        string app;
        try { app = Process.GetProcessById((int)id).ProcessName.ToLowerInvariant(); }
        catch (ArgumentException) { return false; }
        foreach (string player in players)  // Firefox goes by a number
            if (player.Contains(app) || (app == "firefox" && (player.Contains("308046b0af4a39cb") || player.Contains("mozilla"))))
                return true;
        return false;
    }

    static bool IsVideoSite(IntPtr window)
    {
        var text = new StringBuilder(512);
        GetWindowText(window, text, text.Capacity);
        string title = text.ToString();
        return (title.Contains("- YouTube") && !title.Contains("- YouTube Music")) || title.Contains("- Twitch");
    }

    // The window with a video playing whose middle can be seen: the same one as last time
    // if it still is, or else the frontmost.
    static IntPtr FindVideo(IntPtr last, out Box at)
    {
        at = new Box();
        IntPtr found = IntPtr.Zero;
        List<string> players = Players();
        if (players.Count == 0)
            return IntPtr.Zero;
        List<Seen> seen = Windows();
        for (int i = 0; i < seen.Count; i++)
        {
            if (found != IntPtr.Zero && seen[i].Window != last)
                continue;
            Box here = seen[i].At;
            int x = (here.Left + here.Right) / 2, y = (here.Top + here.Bottom) / 2;
            bool hidden = false;
            for (int j = 0; j < i && !hidden; j++)
                hidden = seen[j].At.Left <= x && seen[j].At.Right > x && seen[j].At.Top <= y && seen[j].At.Bottom > y;
            if (!hidden && IsVideoSite(seen[i].Window) && IsPlayer(players, seen[i].Window))
            {
                found = seen[i].Window;
                at = here;
            }
        }
        return found;
    }

    static void LookForVideos()
    {
        string said = null;
        IntPtr theatre = IntPtr.Zero;  // stays one while it is full screen, even when paused
        IntPtr last = IntPtr.Zero;
        int missing = 0;
        for (; ; Thread.Sleep(said == null ? 1000 : 500))
        {
            if (!videosWanted)
            {
                if (said != null)
                    Say("no-video");
                said = null;
                theatre = IntPtr.Zero;
                continue;
            }
            Box at;
            IntPtr window = theatre;
            if (theatre == IntPtr.Zero || !IsWindow(theatre) || !IsOnScreen(theatre) || !Frame(theatre, out at) || !FillsScreen(theatre, at))
            {
                try { window = FindVideo(last, out at); }
                catch (COMException) { media = null; continue; }
                theatre = window != IntPtr.Zero && FillsScreen(window, at) ? window : IntPtr.Zero;
            }
            if (window == IntPtr.Zero)
            {
                if (said != null && ++missing >= 5)  // not for a moment's pause or loading
                {
                    Say("no-video");
                    said = null;
                }
                continue;
            }
            missing = 0;
            last = window;
            string now = "video " + window.ToInt64() + " " + at.Left + " " + at.Top + " " + at.Right + " " + at.Bottom + " " + (theatre != IntPtr.Zero ? 1 : 0);
            if (now != said)
                Say(now);
            said = now;
        }
    }

    // Windows versions that cannot tell what is playing simply have no videos.
    static void WatchVideos()
    {
        try { LookForVideos(); }
        catch (Exception) { }
    }

    // ---- Music.

    class Song
    {
        public uint Process;
        public string Name;
        public bool NeedsBeat;  // only music if a beat is heard
    }

    // Video titles and channel names that mean a song.
    static bool HasMusicClues(string title, string channel)
    {
        string text = title.ToLowerInvariant();
        foreach (string clue in new[] { "official audio", "official video", "official music video", "lyric", "visuali", " ft.", " ft ", "feat.", "remix" })
            if (text.Contains(clue))
                return true;
        return channel.EndsWith(" - Topic") || channel.ToUpperInvariant().Contains("VEVO");
    }

    // The window of one of these browsers that has this in its title, even if minimised.
    static string FindTitle(string browser, string media, out uint process)
    {
        var processes = new List<uint>();
        foreach (Process p in Process.GetProcessesByName(browser))
            processes.Add((uint)p.Id);
        string found = null;
        uint owner = 0;
        var text = new StringBuilder(512);
        EnumWindows((window, extra) =>
        {
            uint id;
            GetWindowThreadProcessId(window, out id);
            if (!IsWindowVisible(window) || !processes.Contains(id))
                return true;
            GetWindowText(window, text, text.Capacity);
            if (!text.ToString().Contains(media))
                return true;
            found = text.ToString();
            owner = id;
            return false;
        }, IntPtr.Zero);
        process = owner;
        return found;
    }

    static Song FindSong()
    {
        foreach (GlobalSystemMediaTransportControlsSession session in Sessions())
        {
            if (session.GetPlaybackInfo().PlaybackStatus != GlobalSystemMediaTransportControlsSessionPlaybackStatus.Playing)
                continue;
            string app = session.SourceAppUserModelId.ToLowerInvariant();
            IAsyncOperation<GlobalSystemMediaTransportControlsSessionMediaProperties> asking = session.TryGetMediaPropertiesAsync();
            while (asking.Status == AsyncStatus.Started)
                Thread.Sleep(5);
            GlobalSystemMediaTransportControlsSessionMediaProperties playing = asking.GetResults();
            string title = playing.Title ?? "", artist = playing.Artist ?? "";
            var song = new Song { Name = title + "\n" + artist };
            if (app.Contains("spotify"))
            {
                Process first = null;  // the oldest is the one that started the others
                foreach (Process p in Process.GetProcessesByName("Spotify"))
                    if (first == null || p.StartTime < first.StartTime)
                        first = p;
                if (first == null)
                    continue;
                song.Process = (uint)first.Id;
                return song;
            }
            string browser = app.Contains("308046b0af4a39cb") || app.Contains("mozilla") ? "firefox" : null;
            foreach (string name in new[] { "msedge", "chrome", "firefox", "brave", "opera", "vivaldi" })
                if (app.Contains(name))
                    browser = name;
            if (browser == null || title.Length == 0)
                continue;
            string window = FindTitle(browser, title, out song.Process);
            if (window == null)
                continue;
            if (window.Contains("YouTube Music"))
                return song;
            if (window.Contains("- YouTube") && HasMusicClues(title, artist))
            {
                song.NeedsBeat = true;
                return song;
            }
        }
        return null;
    }

    static void LookForMusic()
    {
        Loopback ear = null;
        BeatFinder finder = null;
        Song song = null;
        bool said = false;
        var checkedAt = Stopwatch.StartNew();
        var seenAt = Stopwatch.StartNew();
        for (bool first = true; ; Thread.Sleep(ear == null ? 500 : 0))
        {
            if (!musicWanted || first || checkedAt.ElapsedMilliseconds >= 1000)
            {
                first = false;
                checkedAt.Restart();
                Song now = null;
                if (musicWanted)
                {
                    try { now = FindSong(); }
                    catch (COMException) { media = null; }
                }
                if (now != null)
                    seenAt.Restart();
                // Not for a moment's pause, or the gap between songs.
                bool stopped = now == null && (!musicWanted || seenAt.ElapsedMilliseconds > 4000);
                bool changed = now != null && (song == null || now.Name != song.Name || now.Process != song.Process);
                if (ear != null && (stopped || changed && now.Process != song.Process))
                {
                    ear.Stop();
                    ear = null;
                }
                if (stopped || changed)
                {
                    finder = null;
                    song = now;
                    if (said && (stopped || now.NeedsBeat))
                    {
                        Say("no-music");
                        said = false;
                    }
                }
                if (changed)
                {
                    bool beaten = false;
                    bool needsBeat = now.NeedsBeat;
                    int reports = 0;
                    finder = new BeatFinder();
                    finder.Heard = (time, bpm, next) =>
                    {
                        beaten |= bpm > 0;
                        if (++reports % 4 != 0 || (needsBeat && !beaten))
                            return;
                        // A beat is only asked of a YouTube video: the music is the video.
                        Say("music " + (int)Math.Round(bpm) + " " + (int)(next * 1000) + " " + (needsBeat ? 1 : 0));
                        said = true;
                    };
                    if (ear == null)
                        ear = new Loopback(now.Process);
                }
            }
            if (ear != null && finder != null)
                ear.Pump(finder.Feed);
        }
    }

    // Windows versions that cannot do this simply have no music.
    static void WatchMusic()
    {
        try { LookForMusic(); }
        catch (Exception e) { Console.Error.WriteLine(e.Message); }
    }

    static void Begin(ThreadStart work)
    {
        var thread = new Thread(work);
        thread.IsBackground = true;
        thread.Start();
    }

    static int Main(string[] args)
    {
        int id;
        if (args.Length != 1 || !int.TryParse(args[0], out id))
            return 2;

        SetProcessDpiAwarenessContext(new IntPtr(-4));  // real pixels, on every screen
        brambleId = (uint)id;
        Process bramble;
        try
        {
            bramble = Process.GetProcessById(id);
            program = bramble.MainModule.FileName;
        }
        catch (ArgumentException) { return 1; }
        Begin(() => { bramble.WaitForExit(); Environment.Exit(0); });
        Begin(Listen);
        Begin(Watch);
        Begin(Notice);
        Begin(Follow);
        Begin(WatchVideos);
        Begin(WatchMusic);

        if (!RegisterHotKey(IntPtr.Zero, 1, Control | Alt | NoRepeat, 'B'))
        {
            Say("taken");
            Thread.Sleep(Timeout.Infinite);  // still of use for watching
        }
        Say("ready");
        Message message;
        while (GetMessage(out message, IntPtr.Zero, 0, 0) > 0)
            if (message.Kind == HotkeyMessage)
                Say("press");
        return 0;
    }
}
