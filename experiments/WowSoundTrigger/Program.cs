using System.Diagnostics;
using NAudio.Wave;

namespace WowSoundTrigger;

internal static class Program
{
    [STAThread]
    private static int Main(string[] args)
    {
        if (args.SequenceEqual(new[] { "--self-test" }))
            return SelfTest();

        if (args.Length == 2 && args[0] is "--check-cue" or "--check-playback")
        {
            try
            {
                var monitor = new AudioMonitor(new CueMatcher(TriggerWindow.LoadCue(args[1])));
                monitor.Start();
                bool play = args[0] == "--check-playback";
                if (play)
                {
                    Thread.Sleep(250);
                    using var player = new System.Media.SoundPlayer(args[1]);
                    player.PlaySync();
                }
                Thread.Sleep(400);
                monitor.Stop();
                if (monitor.Error is not null)
                    System.Runtime.ExceptionServices.ExceptionDispatchInfo.Throw(monitor.Error);
                var (score, level) = monitor.TakeReading();
                Console.WriteLine($"{monitor.OutputName}: peak level {level:F3}, cue score {score:F3}");
                if (play && (level <= 0 || score < 0.72))
                    return 3;
                return 0;
            }
            catch (Exception exception)
            {
                Console.Error.WriteLine(exception);
                return 1;
            }
        }

        ApplicationConfiguration.Initialize();
        Application.Run(new TriggerWindow());
        return 0;
    }

    private static int SelfTest()
    {
        var random = new Random(714);
        float[] cue = Enumerable.Range(0, 2107).Select(_ => (float)random.NextDouble() - 0.5f).ToArray();
        var matcher = new CueMatcher(cue);
        double best = 0;
        void Feed(float sample) => matcher.Push(sample, score => best = Math.Max(best, score));
        for (int i = 0; i < 3000; i++)
            Feed((float)random.NextDouble() - 0.5f);
        if (best > 0.2)
            return 1;

        foreach (float sample in cue)
            Feed(sample * 0.3f + (float)random.NextDouble() * 0.03f + 0.2f);
        for (int i = 0; i < 512; i++)
            Feed(0);
        return best >= 0.98 ? 0 : 2;
    }
}

internal sealed class TriggerWindow : Form
{
    private readonly TextBox cuePath = new() { ReadOnly = true, Width = 355 };
    private readonly ComboBox windows = new() { DropDownStyle = ComboBoxStyle.DropDownList, Width = 355 };
    private readonly Button browse = new() { Text = "Browse…" };
    private readonly Button refresh = new() { Text = "Refresh" };
    private readonly ComboBox triggerMode = new() { DropDownStyle = ComboBoxStyle.DropDownList, Width = 130 };
    private readonly NumericUpDown volumeThreshold = new() { Minimum = 10, Maximum = 100, Value = 72, Width = 60 };
    private readonly NumericUpDown threshold = new()
    {
        DecimalPlaces = 2, Increment = 0.05m, Value = 0.72m, Minimum = 0.25m, Maximum = 0.99m
    };
    private readonly NumericUpDown cooldown = new() { Minimum = 250, Maximum = 30000, Value = 1000, Width = 85 };
    private readonly CheckBox repeatSpace = new() { Text = "Send a second Space", AutoSize = true };
    private readonly NumericUpDown minimumRecastDelay = new()
    {
        Minimum = 100, Maximum = 30000, Value = 1200, Increment = 100, Width = 75
    };
    private readonly NumericUpDown maximumRecastDelay = new()
    {
        Minimum = 100, Maximum = 30000, Value = 1800, Increment = 100, Width = 75
    };
    private readonly CheckBox recastOnTimeout = new() { Text = "Recast if no bite after (seconds)", AutoSize = true, Checked = true };
    private readonly NumericUpDown biteTimeoutSeconds = new() { Minimum = 1, Maximum = 300, Value = 35, Width = 70 };
    private readonly CheckBox fallbackRecast = new() { Text = "Recast after 60 seconds without a trigger", AutoSize = true, Checked = true };
    private const int FallbackTimeoutMs = 60000;
    private long? repeatDue;
    private long? biteDue;
    private readonly CheckBox saveDiagnostics = new() { Text = "Save diagnostic CSV", AutoSize = true };
    private StreamWriter? diagnostics;
    private readonly CheckBox send = new() { Text = "Send Space to the selected window", AutoSize = true };
    private readonly Button start = new() { Text = "Start" };
    private readonly Button stop = new() { Text = "Stop", Enabled = false };
    private readonly Label output = new() { AutoSize = true, MaximumSize = new Size(490, 0) };
    private readonly ProgressBar meter = new() { Width = 240, Height = 16 };
    private readonly Label scores = new() { AutoSize = true };
    private readonly Label triggerActivity = new() { AutoSize = true, MaximumSize = new Size(490, 0), Text = "Space triggers: 0" };
    private readonly Label status = new() { Text = "Choose a WAV cue to begin.", AutoSize = true, MaximumSize = new Size(490, 0) };
    private readonly System.Windows.Forms.Timer timer = new() { Interval = 40 };
    private AudioMonitor? monitor;
    private Process? target;
    private long lastMatch;
    private int matches;
    private double bestScore;
    private double displayedLevel;
    private bool levelArmed;
    private long lastAboveResetLevel;
    private int peakMeter;

    public TriggerWindow()
    {
        Text = "WoW Sound Trigger";
        ClientSize = new Size(525, 610);
        FormBorderStyle = FormBorderStyle.FixedDialog;
        MaximizeBox = false;
        StartPosition = FormStartPosition.CenterScreen;

        var layout = new FlowLayoutPanel
        {
            Dock = DockStyle.Fill, FlowDirection = FlowDirection.TopDown, WrapContents = false,
            Padding = new Padding(12), AutoScroll = true
        };
        triggerMode.Items.AddRange(["WAV match", "Volume spike"]);
        triggerMode.SelectedIndex = 1;
        layout.Controls.AddRange([
            Caption("Reference WAV"), Row(cuePath, browse),
            Caption("Target window"), Row(windows, refresh),
            Row(Caption("Trigger mode"), triggerMode, Caption("Cooldown (ms)"), cooldown),
            Row(Caption("WAV threshold"), threshold, Caption("Volume threshold"), volumeThreshold),
            send, repeatSpace,
            Row(Caption("Min recast (ms)"), minimumRecastDelay, Caption("Max recast (ms)"), maximumRecastDelay),
            Row(recastOnTimeout, biteTimeoutSeconds), fallbackRecast, saveDiagnostics, Row(start, stop), output, Row(Caption("Captured audio"), meter),
            scores, triggerActivity, status
        ]);
        Controls.Add(layout);

        browse.Click += (_, _) =>
        {
            using var picker = new OpenFileDialog { Filter = "WAV audio (*.wav)|*.wav" };
            if (picker.ShowDialog(this) == DialogResult.OK)
                cuePath.Text = picker.FileName;
        };
        repeatSpace.CheckedChanged += (_, _) => SetRunning(false);
        recastOnTimeout.CheckedChanged += (_, _) => SetRunning(false);
        triggerMode.SelectedIndexChanged += (_, _) => SetRunning(false);
        SetRunning(false);
        refresh.Click += (_, _) => RefreshTargets();
        start.Click += (_, _) => StartListening();
        stop.Click += (_, _) => StopListening("Stopped.");
        timer.Tick += (_, _) => Poll();
        FormClosed += (_, _) =>
        {
            StopListening("Stopped.");
            timer.Dispose();
        };
        RefreshTargets();
    }

    private static Label Caption(string text) => new() { Text = text, AutoSize = true, Margin = new Padding(3, 7, 3, 2) };

    private static FlowLayoutPanel Row(params Control[] controls)
    {
        var row = new FlowLayoutPanel { AutoSize = true, WrapContents = false, Margin = Padding.Empty };
        row.Controls.AddRange(controls);
        return row;
    }

    private void RefreshTargets()
    {
        windows.Items.Clear();
        foreach (Process process in Process.GetProcesses())
        {
            using (process)
            {
                try
                {
                    if (process.Id != Environment.ProcessId && process.MainWindowTitle is { Length: > 0 } title)
                        windows.Items.Add(new WindowChoice(process.Id, process.StartTime, title));
                }
                catch (InvalidOperationException) { }
                catch (System.ComponentModel.Win32Exception) { }
            }
        }

        windows.Sorted = true;
        for (int i = 0; i < windows.Items.Count; i++)
        {
            if (windows.Items[i] is WindowChoice choice && choice.Title.Contains("World of Warcraft", StringComparison.OrdinalIgnoreCase))
            {
                windows.SelectedIndex = i;
                break;
            }
        }
    }

    private void StartListening()
    {
        if (repeatSpace.Checked && minimumRecastDelay.Value > maximumRecastDelay.Value)
        {
            status.Text = "Set the minimum recast delay at or below the maximum.";
            return;
        }

        if (triggerMode.SelectedIndex == 0 && string.IsNullOrWhiteSpace(cuePath.Text))
        {
            status.Text = "Choose a WAV file first.";
            return;
        }

        try
        {
            if (send.Checked)
            {
                if (windows.SelectedItem is not WindowChoice choice)
                    throw new InvalidOperationException("Choose a target window to send Space.");
                target = Process.GetProcessById(choice.Id);
                if (target.StartTime != choice.Started)
                    throw new InvalidOperationException("The target closed. Refresh the window list.");
            }

            CueMatcher? matcher = triggerMode.SelectedIndex == 0 ? new CueMatcher(LoadCue(cuePath.Text)) : null;
            monitor = new AudioMonitor(matcher);
            levelArmed = true;
            lastAboveResetLevel = Environment.TickCount64;
            if (saveDiagnostics.Checked)
            {
                using var picker = new SaveFileDialog
                {
                    Filter = "CSV (*.csv)|*.csv",
                    FileName = $"SoundTrigger-{DateTime.Now:yyyyMMdd-HHmmss}.csv"
                };
                if (picker.ShowDialog(this) != DialogResult.OK)
                {
                    StopListening("Diagnostic recording canceled.");
                    return;
                }
                diagnostics = new StreamWriter(picker.FileName);
                diagnostics.WriteLine("time,mode,volume,volume_threshold,wav_score,wav_threshold,armed_before_tick,cooldown_ms_remaining,bite_timeout_ms_remaining,decision");
            }
            monitor.Start();
            matches = 0;
            triggerActivity.Text = "Space triggers: 0";
            bestScore = 0;
            displayedLevel = 0;
            peakMeter = 0;
            scores.Text = matcher is null ? "Peak captured audio: 0 / 100" : "Best cue score: 0.00";
            output.Text = $"Listening on {monitor.OutputName}";
            lastMatch = -30000;
            SetRunning(true);
            biteDue = TimeoutEnabled ? Environment.TickCount64 + RecastWaitMs : null;
            status.Text = TimeoutEnabled ? $"Waiting up to {RecastWaitMs / 1000} seconds for a bite." :
                matcher is null ? "Waiting for a volume spike." : "Waiting for a cue match.";
            timer.Start();
        }
        catch (Exception exception)
        {
            StopListening(exception.Message);
        }
    }

    internal static float[] LoadCue(string path)
    {
        using var reader = new AudioFileReader(path);
        if (reader.TotalTime.TotalSeconds is < 0.15 or > 3 || reader.WaveFormat.SampleRate < MonoSampler.Rate)
            throw new InvalidDataException("Use a WAV that is 0.15–3 seconds long at 12 kHz or higher.");

        var cue = new List<float>();
        var sampler = new MonoSampler(reader.WaveFormat.SampleRate, reader.WaveFormat.Channels, cue.Add);
        var buffer = new float[1024 * reader.WaveFormat.Channels];
        int read;
        while ((read = reader.Read(buffer, 0, buffer.Length)) > 0)
            sampler.Push(buffer, read);
        if (cue.Count < MonoSampler.Rate * 0.15)
            throw new InvalidDataException("The WAV contains too few audio samples.");
        return cue.ToArray();
    }

    private void Poll()
    {
        if (monitor is null)
            return;
        if (monitor.Ended)
        {
            StopListening(monitor.Error?.Message ?? "Audio capture stopped. Start again to use the current output.");
            return;
        }
        if (target is { HasExited: true })
        {
            StopListening("The target window closed. Refresh the window list.");
            return;
        }

        (double score, float level) = monitor.TakeReading();
        displayedLevel = Math.Max(level, displayedLevel * 0.85);
        meter.Value = MeterValue(displayedLevel);
        int currentVolume = MeterValue(level);
        long now = Environment.TickCount64;
        bool armedBeforeTick = levelArmed;
        bool triggered;
        string measurement;
        if (triggerMode.SelectedIndex == 1)
        {
            if (currentVolume > peakMeter)
            {
                peakMeter = currentVolume;
                scores.Text = $"Peak captured audio: {peakMeter} / 100";
            }

            int thresholdLevel = (int)volumeThreshold.Value;
            if (currentVolume > thresholdLevel - 5)
                lastAboveResetLevel = now;
            else if (now - lastAboveResetLevel >= 200)
                levelArmed = true;

            triggered = levelArmed && currentVolume >= thresholdLevel;
            if (triggered)
                levelArmed = false;
            measurement = $"Volume: {currentVolume} / 100";
        }
        else
        {
            if (score > bestScore)
            {
                bestScore = score;
                scores.Text = $"Best cue score: {bestScore:F2}";
            }

            triggered = score >= (double)threshold.Value;
            measurement = $"Score: {score:F2}";
        }

        long cooldownRemaining = Math.Max(0, (long)cooldown.Value - (now - lastMatch));
        string decision = "below threshold";
        if (triggerMode.SelectedIndex == 1 && currentVolume >= (int)volumeThreshold.Value && !triggered)
            decision = "waiting to rearm";

        if (repeatDue is long due)
        {
            decision = "waiting for second Space";
            if (now >= due)
            {
                repeatDue = null;
                decision = target is null ? "Would send second Space" :
                    Keyboard.SendSpace(target) ? "Second Space sent" : "Second Space skipped";
                if (TimeoutEnabled && decision != "Second Space skipped")
                {
                    lastMatch = now;
                    biteDue = now + RecastWaitMs;
                }
                status.Text = decision;
            }
        }
        else if (TimeoutEnabled && biteDue is null)
            decision = "paused after skipped Space";
        else if (triggered && cooldownRemaining > 0 && (biteDue is null || now < biteDue))
            decision = "cooldown";
        else if (triggered && cooldownRemaining == 0)
        {
            biteDue = null;
            lastMatch = now;
            matches++;
            triggerActivity.Text = $"Space triggers: {matches}   Last trigger: {DateTime.Now:T}";
            decision = target is null ? "Would send Space" :
                Keyboard.SendSpace(target) ? "Space sent" : "Space skipped";
            if (repeatSpace.Checked && decision != "Space skipped")
            {
                int delay = Random.Shared.Next((int)minimumRecastDelay.Value, (int)maximumRecastDelay.Value + 1);
                repeatDue = now + delay;
                status.Text = $"{decision}   {measurement}. Second Space in {delay} ms.";
            }
            else
            {
                status.Text = $"{decision}   {measurement}";
            }
        }

        else if (biteDue is long deadline && now >= deadline)
        {
            string reason = RecastWaitMs == FallbackTimeoutMs && fallbackRecast.Checked &&
                (!recastOnTimeout.Checked || biteTimeoutSeconds.Value > 60) ? "60-second fallback" : "bite timeout";
            bool sent = target is null || Keyboard.SendSpace(target);
            decision = target is null ? $"Would recast after {reason}" :
                sent ? $"Recast sent after {reason}" : $"Recast skipped after {reason}";
            lastMatch = now;
            biteDue = sent ? now + RecastWaitMs : null;
            status.Text = decision;
        }

        if (diagnostics is not null)
        {
            string mode = triggerMode.SelectedIndex == 1 ? "volume" : "wav";
            long? timeoutRemaining = biteDue is long nextDeadline ? Math.Max(0, nextDeadline - now) : null;
            try
            {
                diagnostics.WriteLine(FormattableString.Invariant(
                    $"{DateTimeOffset.Now:O},{mode},{currentVolume},{volumeThreshold.Value},{score:F4},{threshold.Value},{armedBeforeTick},{cooldownRemaining},{timeoutRemaining},{decision}"));
            }
            catch (IOException exception)
            {
                StopListening($"Diagnostic write failed. {exception.Message}");
            }
        }
    }

    private bool TimeoutEnabled => repeatSpace.Checked && (recastOnTimeout.Checked || fallbackRecast.Checked);

    private int RecastWaitMs => Math.Min(
        recastOnTimeout.Checked ? (int)biteTimeoutSeconds.Value * 1000 : int.MaxValue,
        fallbackRecast.Checked ? FallbackTimeoutMs : int.MaxValue);

    private static int MeterValue(double level) =>
        (int)Math.Clamp(100 + 40 * Math.Log10(Math.Max(level, 0.0001)), 0, 100);

    private void StopListening(string message)
    {
        timer.Stop();
        biteDue = null;
        repeatDue = null;
        try
        {
            diagnostics?.Dispose();
        }
        catch (IOException exception)
        {
            message = $"Diagnostic write failed. {exception.Message}";
        }
        diagnostics = null;
        meter.Value = 0;
        output.Text = string.Empty;
        monitor?.Stop();
        monitor = null;
        target?.Dispose();
        target = null;
        SetRunning(false);
        status.Text = message;
    }

    private void SetRunning(bool running)
    {
        foreach (Control control in new Control[] { browse, refresh, windows, send, saveDiagnostics, start })
            control.Enabled = !running;
        triggerMode.Enabled = !running;
        repeatSpace.Enabled = !running;
        minimumRecastDelay.Enabled = !running && repeatSpace.Checked;
        maximumRecastDelay.Enabled = !running && repeatSpace.Checked;
        recastOnTimeout.Enabled = !running && repeatSpace.Checked;
        biteTimeoutSeconds.Enabled = !running && repeatSpace.Checked && recastOnTimeout.Checked;
        fallbackRecast.Enabled = !running && repeatSpace.Checked;
        browse.Enabled = !running && triggerMode.SelectedIndex == 0;
        threshold.Enabled = triggerMode.SelectedIndex == 0;
        volumeThreshold.Enabled = triggerMode.SelectedIndex == 1;
        stop.Enabled = running;
    }

    private sealed record WindowChoice(int Id, DateTime Started, string Title)
    {
        public override string ToString() => $"{Title} ({Id})";
    }
}
