// What to call a game, from where it is installed. Bramble puts the name in what he says; it
// is not kept or sent anywhere.
using System;
using System.Diagnostics;
using System.IO;
using System.Text;

static class Games
{
    const int Longest = 40;

    // Game libraries keep each game in a folder named after it.
    static readonly string[] Libraries = { "\\steamapps\\common\\", "\\epic games\\", "\\riot games\\", "\\xboxgames\\", "\\gog galaxy\\games\\" };

    // What engines and launchers call themselves, which names no game.
    static readonly string[] NoName = { "bootstrap", "unity", "unreal", "launcher", "application", "java", "openjdk" };

    // Browsers and players fill the screen the way a game does, with a video.
    static readonly string[] NeverGuessed = { "firefox", "chrome", "msedge", "brave", "opera", "vivaldi", "vlc", "mpv", "mpc-hc64", "mpc-be64", "wmplayer" };

    // Whether this program is not to be taken for a game unless you say that it is.
    public static bool IsNeverGuessed(string path)
    {
        return Array.IndexOf(NeverGuessed, Path.GetFileNameWithoutExtension(path).ToLowerInvariant()) >= 0;
    }

    // What to call any program when asking whether it is a game. Never empty: a game library's
    // folder, what the program calls itself, or failing those its file's name.
    public static string Label(string path)
    {
        string lower = path.ToLowerInvariant(), name = "";
        foreach (string library in Libraries)
            if (lower.Contains(library))
                name = Name(path);
        if (name.Length == 0)
        {
            string described = "";
            try { described = FileVersionInfo.GetVersionInfo(path).FileDescription ?? ""; }
            catch (IOException) { }
            // Some add what they are after the name: "Notepad++ : a free source code editor".
            foreach (string after in new[] { " : ", " - " })
                if (described.IndexOf(after, StringComparison.Ordinal) > 0)
                    described = described.Substring(0, described.IndexOf(after, StringComparison.Ordinal));
            name = Meaningful(described);
            // Helper processes that own a program's window.
            foreach (string after in new[] { " Client WebHelper", " Host" })
                if (name.EndsWith(after, StringComparison.Ordinal))
                    name = name.Substring(0, name.Length - after.Length);
        }
        if (name.Length == 0)
        {
            var plain = new StringBuilder();
            foreach (char c in Path.GetFileName(path))
                if (c >= ' ' && c < 127)
                    plain.Append(c);
            name = plain.ToString().Trim();
        }
        return name.Length > Longest ? name.Substring(0, Longest - 3) + "..." : name.Length > 0 ? name : "that program";
    }

    public static string Name(string path)
    {
        string lower = path.ToLowerInvariant();
        foreach (string library in Libraries)
        {
            int at = lower.IndexOf(library, StringComparison.Ordinal);
            if (at < 0)
                continue;
            string rest = path.Substring(at + library.Length);
            int end = rest.IndexOf('\\');
            if (end > 0)
                return Plain(rest.Substring(0, end));
        }
        string described = "";
        try { described = FileVersionInfo.GetVersionInfo(path).FileDescription ?? ""; }
        catch (IOException) { }
        string name = Meaningful(described);
        return name.Length > 0 ? name : Meaningful(Path.GetFileNameWithoutExtension(path).Replace("-Win64-Shipping", ""));
    }

    static string Meaningful(string name)
    {
        string plain = Plain(name), lower = plain.ToLowerInvariant();
        if (lower == "game")
            return "";
        foreach (string word in NoName)
            if (lower.Contains(word))
                return "";
        return plain;
    }

    // Only what is safe to send on one line to Bramble, and short enough for his bubble.
    static string Plain(string name)
    {
        var plain = new StringBuilder();
        foreach (char c in name)
            if (c >= ' ' && c < 127)
                plain.Append(c);
        string result = plain.ToString().Trim();
        return result.Length > Longest ? "" : result;
    }
}
