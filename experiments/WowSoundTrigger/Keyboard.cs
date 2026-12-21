using System.Diagnostics;
using System.Runtime.InteropServices;

namespace WowSoundTrigger;

internal static class Keyboard
{
    public static bool SendSpace(Process target)
    {
        if (target.HasExited)
            return false;

        GetWindowThreadProcessId(GetForegroundWindow(), out uint foreground);
        if (foreground != target.Id)
            return false;

        Input[] keys =
        [
            new() { Type = 1, Data = new() { Keyboard = new() { ScanCode = 0x39, Flags = 8 } } },
            new() { Type = 1, Data = new() { Keyboard = new() { ScanCode = 0x39, Flags = 10 } } }
        ];
        return SendInput(2, keys, Marshal.SizeOf<Input>()) == 2;
    }

    [DllImport("user32.dll")]
    private static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    private static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);

    [DllImport("user32.dll")]
    private static extern uint SendInput(uint count, Input[] inputs, int size);

    [StructLayout(LayoutKind.Sequential)]
    private struct Input
    {
        public uint Type;
        public InputData Data;
    }

    [StructLayout(LayoutKind.Explicit)]
    private struct InputData
    {
        [FieldOffset(0)] public KeyInput Keyboard;
        // INPUT's union must also accommodate MOUSEINPUT on Windows.
        [FieldOffset(0)] public MouseInput Mouse;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct KeyInput
    {
        public ushort VirtualKey, ScanCode;
        public uint Flags, Time;
        public UIntPtr ExtraInfo;
    }

    [StructLayout(LayoutKind.Sequential)]
    private struct MouseInput
    {
        public int X, Y;
        public uint MouseData, Flags, Time;
        public UIntPtr ExtraInfo;
    }
}
