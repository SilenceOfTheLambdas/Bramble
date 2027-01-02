// Notices a few things about the computer for Bramble to remark on: the battery running low,
// the charger going in, the processor being hard at work for a while, and the system disk
// being nearly full. Only these four words ever leave here.
using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;

static class Pc
{
    const int LowPercent = 20, BusySeconds = 60, DiskEvery = 600;
    const double Busy = 0.9, Calm = 0.6;
    const long LittleRoom = 5L * 1024 * 1024 * 1024;

    [StructLayout(LayoutKind.Sequential)]
    struct Power
    {
        public byte Line, Flag, Percent, Saver;
        public int Lasts, Full;
    }

    [DllImport("kernel32.dll")]
    static extern bool GetSystemPowerStatus(out Power power);

    [DllImport("kernel32.dll")]
    static extern bool GetSystemTimes(out long idle, out long kernel, out long user);

    static int wasPlugged = -1;  // unknown until first looked at
    static bool saidLow, saidBusy, saidDisk;
    static int hardAtIt, turns;
    static long idleThen, totalThen;

    // What is newly worth saying, given how things are now. Called about once a second.
    // "load" is below zero when it is not known, as is "free".
    static List<string> Judge(bool battery, bool plugged, int percent, double load, long free)
    {
        var news = new List<string>();
        if (battery)
        {
            if (plugged && wasPlugged == 0)
                news.Add("plugged");
            wasPlugged = plugged ? 1 : 0;
            if (plugged || percent > LowPercent + 10)
                saidLow = false;
            else if (!saidLow && percent <= LowPercent)
            {
                saidLow = true;
                news.Add("low");
            }
        }
        if (load >= 0)
        {
            if (load < Calm)
                saidBusy = false;
            hardAtIt = load > Busy ? hardAtIt + 1 : 0;
            if (hardAtIt >= BusySeconds && !saidBusy)
            {
                saidBusy = true;
                news.Add("busy");
            }
        }
        if (free >= 0 && free < LittleRoom && !saidDisk)
        {
            saidDisk = true;
            news.Add("disk");
        }
        return news;
    }

    public static List<string> Look()
    {
        Power power;
        bool battery = GetSystemPowerStatus(out power) && power.Flag < 128 && power.Percent <= 100;

        double load = -1;
        long idle, kernel, user;
        if (GetSystemTimes(out idle, out kernel, out user))
        {
            long total = kernel + user;  // the kernel's time includes the idle time
            if (totalThen != 0 && total > totalThen)
                load = 1.0 - (double)(idle - idleThen) / (total - totalThen);
            idleThen = idle;
            totalThen = total;
        }

        long free = -1;
        if (turns++ % DiskEvery == 0)
        {
            try { free = new DriveInfo(Path.GetPathRoot(Environment.SystemDirectory)).AvailableFreeSpace; }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
        return Judge(battery, battery && power.Line == 1, power.Percent, load, free);
    }
}
