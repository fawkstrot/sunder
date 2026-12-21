using NAudio.Wave;
using NAudio.CoreAudioApi;

namespace WowSoundTrigger;

internal sealed class AudioMonitor
{
    private readonly WasapiLoopbackCapture capture;
    private readonly BufferedWaveProvider buffer;
    private readonly ISampleProvider samples;
    private readonly MonoSampler? sampler;
    private readonly Action<double> report;
    private float[] packet = [];
    private readonly object peakLock = new();
    private double peak;
    private float level;
    private volatile bool ended;
    private bool started;

    public bool Ended => ended;
    public string OutputName { get; }
    public Exception? Error { get; private set; }

    public AudioMonitor(CueMatcher? matcher)
    {
        using var enumerator = new MMDeviceEnumerator();
        using var endpoint = enumerator.GetDefaultAudioEndpoint(DataFlow.Render, Role.Multimedia);
        OutputName = endpoint.FriendlyName;
        capture = new WasapiLoopbackCapture(endpoint);
        try
        {
            buffer = new BufferedWaveProvider(capture.WaveFormat) { ReadFully = false };
            samples = buffer.ToSampleProvider();
            report = RecordPeak;
            if (matcher is not null)
                sampler = new MonoSampler(samples.WaveFormat.SampleRate, samples.WaveFormat.Channels,
                    sample => matcher.Push(sample, report));
            capture.DataAvailable += CapturePacket;
            capture.RecordingStopped += (_, args) =>
            {
                Error ??= args.Exception;
                capture.Dispose();
                ended = true;
            };
        }
        catch
        {
            capture.Dispose();
            throw;
        }
    }

    public void Start()
    {
        capture.StartRecording();
        started = true;
    }

    public void Stop()
    {
        if (ended)
            return;
        if (started)
            capture.StopRecording();
        else
            capture.Dispose();
    }

    public (double Score, float Level) TakeReading()
    {
        lock (peakLock)
        {
            var result = (peak, level);
            peak = 0;
            level = 0;
            return result;
        }
    }

    private void RecordPeak(double score)
    {
        lock (peakLock)
            peak = Math.Max(peak, score);
    }

    private void CapturePacket(object? sender, WaveInEventArgs args)
    {
        // WASAPI can report an empty packet before any audio arrives.
        if (args.BytesRecorded == 0)
            return;

        try
        {
            buffer.AddSamples(args.Buffer, 0, args.BytesRecorded);
            int count = args.BytesRecorded / (capture.WaveFormat.BitsPerSample / 8);
            if (packet.Length < count)
                packet = new float[count];
            int read = samples.Read(packet, 0, count);
            float packetLevel = 0;
            for (int i = 0; i < read; i++)
                packetLevel = Math.Max(packetLevel, Math.Abs(packet[i]));
            lock (peakLock)
                level = Math.Max(level, packetLevel);
            sampler?.Push(packet, read);
        }
        catch (Exception exception)
        {
            Error = exception;
            capture.StopRecording();
        }
    }
}
