using NAudio.Dsp;

namespace WowSoundTrigger;

internal sealed class MonoSampler(int sampleRate, int channels, Action<float> emit)
{
    public const int Rate = 12000;
    private int phase;
    private float sum;
    private int frames;

    public void Push(float[] samples, int count)
    {
        for (int index = 0; index < count; index += channels)
        {
            for (int channel = 0; channel < channels; channel++)
                sum += samples[index + channel];
            frames++;
            phase += Rate;
            if (phase < sampleRate)
                continue;

            emit(sum / (frames * channels));
            phase -= sampleRate;
            sum = 0;
            frames = 0;
        }
    }
}

internal sealed class CueMatcher
{
    private const int Block = 512;
    private readonly Complex[] filter;
    private readonly Complex[] work;
    private readonly float[] samples;
    private readonly int power;
    private readonly int cueLength;
    private int pending;

    public CueMatcher(float[] cue)
    {
        cueLength = cue.Length;
        samples = new float[cueLength - 1 + Block];
        int size = 1;
        while (size < samples.Length)
        {
            size *= 2;
            power++;
        }

        filter = new Complex[size];
        work = new Complex[size];
        double mean = cue.Average();
        double energy = cue.Sum(sample => Math.Pow(sample - mean, 2));
        if (energy < 0.00001)
            throw new InvalidDataException("The cue is silent.");
        double norm = Math.Sqrt(energy);
        for (int i = 0; i < cueLength; i++)
            filter[i].X = (float)((cue[cueLength - 1 - i] - mean) / norm);
        FastFourierTransform.FFT(true, power, filter);
    }

    public void Push(float sample, Action<double> report)
    {
        samples[cueLength - 1 + pending++] = sample;
        if (pending != Block)
            return;

        Array.Clear(work);
        for (int i = 0; i < samples.Length; i++)
            work[i].X = samples[i];
        FastFourierTransform.FFT(true, power, work);
        for (int i = 0; i < work.Length; i++)
        {
            float real = work[i].X * filter[i].X - work[i].Y * filter[i].Y;
            work[i].Y = work[i].X * filter[i].Y + work[i].Y * filter[i].X;
            work[i].X = real;
        }
        FastFourierTransform.FFT(false, power, work);

        double sum = 0;
        double squares = 0;
        for (int i = 0; i < cueLength - 1; i++)
        {
            sum += samples[i];
            squares += (double)samples[i] * samples[i];
        }

        double best = 0;
        for (int start = 0; start < Block; start++)
        {
            int end = start + cueLength - 1;
            double newest = samples[end];
            sum += newest;
            squares += newest * newest;
            double energy = squares - sum * sum / cueLength;
            if (energy > 0.00001)
                best = Math.Max(best, work[end].X * work.Length / Math.Sqrt(energy));
            double oldest = samples[start];
            sum -= oldest;
            squares -= oldest * oldest;
        }

        Array.Copy(samples, Block, samples, 0, cueLength - 1);
        pending = 0;
        report(Math.Min(best, 1));
    }
}
