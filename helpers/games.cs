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
