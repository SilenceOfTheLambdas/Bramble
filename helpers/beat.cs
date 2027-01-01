// Finds the tempo of the music one app is playing, by listening to that app and its child
// processes only, never to the microphone. The sound is examined in memory and thrown away.
// Listening to one app needs Windows 10 version 2004 or later.
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;

// One song's worth of listening: start a new one when the song changes.
class BeatFinder
{
    const int Rate = 44100, Hop = 441, Size = 1024, Window = 800, PerSecond = 100;

    // Told of the tempo twice a second: seconds heard, beats a minute (0 while there is no
    // steady beat) and seconds until the next beat.
    public Action<double, double, double> Heard;

    // ---- How suddenly each part of the sound gets louder, 100 times a second.
    readonly float[] ring = new float[Size];
    int filled, sinceHop;
    static readonly int[] Edges = Bands();
    float[] last = new float[64];
    readonly List<float> lows = new List<float>();

    // Groups of neighbouring pitches, so that a hiss counts no more than a drum.
    static int[] Bands()
    {
        var edges = new List<int> { 1 };
        while (edges[edges.Count - 1] < 400)
            edges.Add(Math.Max(edges[edges.Count - 1] + 1, (int)(edges[edges.Count - 1] * 1.22)));
        return edges.ToArray();
    }
    readonly List<float> onsets = new List<float>();
    double energy;
    int energyCount;
    readonly List<double> recent = new List<double>();

    double loudness;
    double chosen;  // the speed picked for this song, or 0
    readonly List<double> early = new List<double>();
    double held;  // the tempo being danced to, or 0
    int sway, lost;

    static bool Near(double a, double b) { return Math.Abs(a - b) < b * 0.04; }

    // Keeps to a tempo through quiet passages, and does not flip between it and one twice as
    // fast or slow unless the other is heard clearly more often.
    void Hold(ref double tempo, ref bool hasBeat, bool settled)
    {
        if (!hasBeat || !settled)
        {
            if (held > 0 && ++lost < 16)  // eight seconds
            {
                tempo = held;
                hasBeat = true;
            }
            else
            {
                held = 0;
                hasBeat = false;
            }
            return;
        }
        lost = 0;
        if (chosen > 0 && (Near(tempo, chosen * 2) || Near(tempo, chosen / 2) || Near(tempo, chosen)))
        {
            held = tempo = chosen;
            return;
        }
        if (chosen == 0 && early.Count >= 30)  // fifteen seconds of beat
        {
            var sorted = new List<double>(early);
            sorted.Sort();
            held = tempo = chosen = sorted[sorted.Count / 2];
            return;
        }
        if (chosen > 0)
            chosen = 0;  // a really different tempo: pick again
        if (early.Count >= 30)
            early.Clear();
        early.Add(tempo);
        if (held > 0 && (Near(tempo, held * 2) || Near(tempo, held / 2)))
        {
            if (--sway < -4)
            {
                held = tempo;
                sway = 4;
            }
            tempo = held;
            return;
        }
        sway = held > 0 && Near(tempo, held) ? Math.Min(sway + 1, 12) : 4;
        held = tempo;
    }
    float volume = 1;

    public void Feed(float sample)
    {
        sample *= volume;
        ring[filled % Size] = sample;
        filled++;
        energy += sample * sample;
        energyCount++;
        if (++sinceHop < Hop || filled < Size)
            return;
        sinceHop = 0;
        var re = new double[Size];
        var im = new double[Size];
        for (int i = 0; i < Size; i++)
            re[i] = ring[(filled + i) % Size] * (0.5 - 0.5 * Math.Cos(2 * Math.PI * i / Size));
        Fft(re, im);
        double square = 0;
        for (int i = 0; i < Size; i++)
            square += ring[i] * ring[i];
        square /= Size;
        loudness = Math.Max(square, loudness * 0.995);
        double gain = 0.15 / Math.Sqrt(loudness + 1e-9);
        var now = new float[64];
        float flux = 0, low = 0;
        for (int band = 0; band + 1 < Edges.Length; band++)
        {
            double sum = 0;
            for (int i = Edges[band]; i < Edges[band + 1]; i++)
                sum += Math.Sqrt(re[i] * re[i] + im[i] * im[i]);
            now[band] = (float)Math.Log(1 + gain * sum);
            float rise = Math.Max(0, now[band] - last[band]);
            flux += rise;
            if (Edges[band] < 5)  // under about 200 Hz, where the drum on the beat is
                low += rise;
        }
        last = now;
        onsets.Add(flux);
        lows.Add(low);
        if (onsets.Count % (PerSecond / 2) == 0)
            Report();
    }

    static void Fft(double[] re, double[] im)
    {
        int n = re.Length;
        for (int i = 1, j = 0; i < n; i++)
        {
            int bit = n >> 1;
            for (; (j & bit) != 0; bit >>= 1)
                j ^= bit;
            j ^= bit;
            if (i < j)
            {
                double t = re[i]; re[i] = re[j]; re[j] = t;
                t = im[i]; im[i] = im[j]; im[j] = t;
            }
        }
        for (int len = 2; len <= n; len <<= 1)
        {
            double angle = -2 * Math.PI / len, wr = Math.Cos(angle), wi = Math.Sin(angle);
            for (int i = 0; i < n; i += len)
            {
                double cr = 1, ci = 0;
                for (int k = 0; k < len / 2; k++)
                {
                    int a = i + k, b = a + len / 2;
                    double r = re[b] * cr - im[b] * ci, m = re[b] * ci + im[b] * cr;
                    re[b] = re[a] - r; im[b] = im[a] - m;
                    re[a] += r; im[a] += m;
                    double next = cr * wr - ci * wi;
                    ci = cr * wi + ci * wr; cr = next;
                }
            }
        }
    }

    static double At(double[] values, double index)
    {
        int i = (int)index;
        if (i + 1 >= values.Length)
            return 0;
        return values[i] + (values[i + 1] - values[i]) * (index - i);
    }

    // The tempo in the last eight seconds, how strongly it repeats, and when the next beat is.
    void Report()
    {
        double time = onsets.Count / (double)PerSecond;
        double level = 10 * Math.Log10(energy / Math.Max(1, energyCount) + 1e-12);
        energy = 0;
        energyCount = 0;
        int n = Math.Min(Window, onsets.Count);
        if (n < 4 * PerSecond)
            return;
        var x = new double[n];
        int from = onsets.Count - n;
        for (int i = 0; i < n; i++)
        {
            int a = Math.Max(0, i - 50), b = Math.Min(n, i + 51);
            double mean = 0;
            for (int j = a; j < b; j++)
                mean += onsets[from + j];
            x[i] = Math.Max(0, onsets[from + i] - mean / (b - a));
        }
        double all = 0;
        foreach (double v in x)
            all += v;
        all /= n;
        var peaks = (double[])x.Clone();
        Array.Sort(peaks);
        double punch = peaks[n - 1 - n / 50] / (Edges.Length - 1);  // how sharp the sharpest starts are
        double power = 0;
        for (int i = 0; i < n; i++)
        {
            x[i] -= all;
            power += x[i] * x[i];
        }
        power /= n;
        if (level < -90 || power < 1e-9)
        {
            recent.Clear();
            held = 0;
            Heard(time, 0, 0);
            return;
        }
        var ac = new double[Math.Min(n - 100, 420)];
        for (int lag = 0; lag < ac.Length; lag++)
        {
            double sum = 0;
            for (int i = lag; i < n; i++)
                sum += x[i] * x[i - lag];
            ac[lag] = sum / (n - lag) / power;
        }
        double best = -1e9, bpm = 0, strength = 0;
        for (double tempo = 60; tempo <= 200; tempo += 0.25)
        {
            double period = 60.0 * PerSecond / tempo, sum = 0;
            int count = 0;
            for (int k = 1; k <= 4 && k * period + 1 < ac.Length; k++, count++)
                sum += At(ac, k * period);
            sum /= count;
            double octaves = Math.Log(tempo / 115, 2) / 0.9;
            double score = sum * Math.Exp(-0.5 * octaves * octaves);
            if (score > best)
            {
                best = score;
                bpm = tempo;
                strength = sum;
            }
        }
        // A beat and one twice as fast often both fit. Take the faster when it repeats nearly as well.
        if (bpm < 95)
        {
            double sum = 0;
            int count = 0;
            double period = 30.0 * PerSecond / bpm;
            for (int k = 1; k <= 4; k++, count++)
                sum += At(ac, k * period);
            if (sum / count > 0.75 * strength)
                bpm *= 2;
        }
        // Noise and held chords have no sharp starts, and talk and random bangs do not repeat.
        bool hasBeat = punch > 0.16 && strength > 0.25;
        recent.Add(bpm);
        if (recent.Count > 7)
            recent.RemoveAt(0);
        var sorted = new List<double>(recent);
        sorted.Sort();
        double steady = sorted[sorted.Count / 2];
        int agree = 0;
        foreach (double r in recent)
            if (Math.Abs(r - steady) < steady * 0.04)
                agree++;

        int alike = 0;  // counting twice and half as fast as the same
        foreach (double r in recent)
            if (Near(r, steady) || Near(r, steady * 2) || Near(r, steady / 2))
                alike++;
        Hold(ref steady, ref hasBeat, alike >= recent.Count - 2 && recent.Count >= 3);
        double beat = 60.0 * PerSecond / steady, top = -1e9, offset = 0;
        for (double o = 0; o < beat; o += 1)
        {
            double sum = 0;
            for (double i = n - 1 - o; i >= 0; i -= beat)
                sum += At(x, i) + 3 * lows[from + (int)i];
            if (sum > top)
            {
                top = sum;
                offset = o;
            }
        }
        double seconds = 60.0 / steady;
        Heard(time, hasBeat ? steady : 0, hasBeat ? seconds - (offset / PerSecond) % seconds : 0);
    }
}

class Loopback
{
    // ---- Listening to one app and its child processes, never the microphone.
    [ComImport, Guid("94EA2B94-E9CC-49E0-C0FF-EE64CA8F5B90"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAgileObject { }

    [ComImport, Guid("72A22D78-CDE4-431D-B8CC-843A71199B6D"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IOperation
    {
        void GetActivateResult(out int result, [MarshalAs(UnmanagedType.IUnknown)] out object activated);
    }

    [ComImport, Guid("41D949AB-9862-444A-80F6-C261334DA5EB"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IHandler
    {
        void ActivateCompleted(IOperation operation);
    }

    class Handler : IHandler, IAgileObject
    {
        public readonly ManualResetEvent Done = new ManualResetEvent(false);
        public void ActivateCompleted(IOperation operation) { Done.Set(); }
    }

    [ComImport, Guid("1CB9AD4C-DBFA-4c32-B178-C2F568A703B2"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface IAudioClient
    {
        void Initialize(int mode, uint flags, long duration, long period, IntPtr format, IntPtr session);
        void GetBufferSize(out uint frames);
        void GetStreamLatency(out long latency);
        void GetCurrentPadding(out uint frames);
        void IsFormatSupported(int mode, IntPtr format, out IntPtr closest);
        void GetMixFormat(out IntPtr format);
        void GetDevicePeriod(out long usual, out long least);
        void Start();
        void Stop();
        void Reset();
        void SetEventHandle(IntPtr handle);
        void GetService(ref Guid id, [MarshalAs(UnmanagedType.IUnknown)] out object service);
    }

    [ComImport, Guid("C8ADBD64-E71E-48a0-A4DE-185C395CD317"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    interface ICaptureClient
    {
        void GetBuffer(out IntPtr data, out uint frames, out uint flags, out ulong position, out ulong time);
        void ReleaseBuffer(uint frames);
        void GetNextPacketSize(out uint frames);
    }

    [StructLayout(LayoutKind.Sequential)]
    struct Activation
    {
        public int Type;
        public uint Process;
        public int Mode;
    }

    [StructLayout(LayoutKind.Explicit, Size = 24)]
    struct Blob
    {
        [FieldOffset(0)] public ushort Kind;
        [FieldOffset(8)] public int Size;
        [FieldOffset(16)] public IntPtr Data;
    }

    [StructLayout(LayoutKind.Sequential, Pack = 2)]
    struct Format
    {
        public ushort Tag, Channels;
        public uint Rate, BytesPerSecond;
        public ushort Align, Bits, Extra;
    }

    [DllImport("Mmdevapi.dll", PreserveSig = false)]
    static extern void ActivateAudioInterfaceAsync([MarshalAs(UnmanagedType.LPWStr)] string device, ref Guid id, IntPtr parameters, IHandler handler, out IOperation operation);

    static IntPtr Pin(object value)
    {
        IntPtr memory = Marshal.AllocHGlobal(Marshal.SizeOf(value));
        Marshal.StructureToPtr(value, memory, false);
        return memory;
    }

    IAudioClient client;
    ICaptureClient capture;
    readonly AutoResetEvent ready = new AutoResetEvent(false);
    readonly Stopwatch clock = new Stopwatch();
    long received;
    short[] samples = new short[0];

    public Loopback(uint process)
    {
        const int Rate = 44100;
        var activation = new Activation { Type = 1, Process = process, Mode = 0 };
        var blob = new Blob { Kind = 65, Size = Marshal.SizeOf(activation), Data = Pin(activation) };
        IntPtr parameters = Pin(blob);
        Guid clientId = typeof(IAudioClient).GUID, captureId = typeof(ICaptureClient).GUID;
        var handler = new Handler();
        IOperation operation;
        ActivateAudioInterfaceAsync("VAD\\Process_Loopback", ref clientId, parameters, handler, out operation);
        if (!handler.Done.WaitOne(5000))
            throw new TimeoutException("no answer from Windows");
        int result;
        object activated;
        operation.GetActivateResult(out result, out activated);
        Marshal.ThrowExceptionForHR(result);
        client = (IAudioClient)activated;
        var format = new Format { Tag = 1, Channels = 2, Rate = Rate, BytesPerSecond = Rate * 4, Align = 4, Bits = 16 };
        IntPtr wanted = Pin(format);
        client.Initialize(0, 0x00020000 | 0x00040000, 2000000, 0, wanted, IntPtr.Zero);
        client.SetEventHandle(ready.SafeWaitHandle.DangerousGetHandle());
        object service;
        client.GetService(ref captureId, out service);
        capture = (ICaptureClient)service;
        client.Start();
        Marshal.FreeHGlobal(wanted);
        Marshal.FreeHGlobal(parameters);
        Marshal.FreeHGlobal(blob.Data);
        clock.Start();
    }

    // Passes on the sound that has arrived since last time.
    public void Pump(Action<float> feed)
    {
        const int Rate = 44100;
        ready.WaitOne(100);  // Windows drops sound that is not collected as it comes
        uint frames;
        capture.GetNextPacketSize(out frames);
        while (frames > 0)
        {
            IntPtr data;
            uint count, flags;
            ulong position, time;
            capture.GetBuffer(out data, out count, out flags, out position, out time);
            if (samples.Length < count * 2)
                samples = new short[count * 2];
            bool silent = (flags & 2) != 0;
            if (!silent)
                Marshal.Copy(data, samples, 0, (int)count * 2);
            capture.ReleaseBuffer(count);
            for (int i = 0; i < count; i++)
                feed(silent ? 0 : (samples[2 * i] + samples[2 * i + 1]) / 65536f);
            received += count;
            capture.GetNextPacketSize(out frames);
        }
        // Nothing arrives while the app is quiet, so count that as silence.
        while (clock.Elapsed.TotalSeconds * Rate - received > Rate / 2)
        {
            feed(0);
            received++;
        }
    }

    public void Stop()
    {
        try { client.Stop(); }
        catch (COMException) { }
        Marshal.ReleaseComObject(capture);
        Marshal.ReleaseComObject(client);
    }
}
