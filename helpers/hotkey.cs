// Tells Bramble when Ctrl+Alt+B is pressed, whichever app is in use.
//
// It asks Windows for that one key combination and is told about no other keys.
// Usage: hotkey.exe <process id of Bramble>; it ends when that process does.
// It prints "ready" or "taken" once, then "press" for each press.
//
// While Bramble is after the mouse pointer it also says when to leave it alone.
// Told "watch", it prints "busy" while a mouse button is held or something is
// full screen, and "free" otherwise, until told "rest".
//
// Build: helpers\build.ps1
using System;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;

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
    static volatile bool watching;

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
            watching = word.Trim() == "watch";
        watching = false;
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
            if (turn % 25 == 0)
                fullScreen = IsFullScreen();
            string now = fullScreen || IsButtonHeld() ? "busy" : "free";
            if (now != said)
                Say(now);
            said = now;
            Thread.Sleep(10);
        }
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

        Process bramble;
        try { bramble = Process.GetProcessById(id); }
        catch (ArgumentException) { return 1; }
        Begin(() => { bramble.WaitForExit(); Environment.Exit(0); });
        Begin(Listen);
        Begin(Watch);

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
