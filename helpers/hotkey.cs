// Tells Bramble when Ctrl+Alt+B is pressed, whichever app is in use.
//
// It asks Windows for that one key combination and is told about nothing else.
// Usage: hotkey.exe <process id of Bramble>; it ends when that process does.
// It prints "ready" or "taken" once, then "press" for each press.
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

    static void Say(string word)
    {
        Console.Out.Write(word + "\n");
        Console.Out.Flush();
    }

    static int Main(string[] args)
    {
        int id;
        if (args.Length != 1 || !int.TryParse(args[0], out id))
            return 2;

        Process bramble;
        try { bramble = Process.GetProcessById(id); }
        catch (ArgumentException) { return 1; }
        var watcher = new Thread(() => { bramble.WaitForExit(); Environment.Exit(0); });
        watcher.IsBackground = true;
        watcher.Start();

        if (!RegisterHotKey(IntPtr.Zero, 1, Control | Alt | NoRepeat, 'B'))
        {
            Say("taken");
            return 1;
        }
        Say("ready");
        Message message;
        while (GetMessage(out message, IntPtr.Zero, 0, 0) > 0)
            if (message.Kind == HotkeyMessage)
                Say("press");
        return 0;
    }
}
