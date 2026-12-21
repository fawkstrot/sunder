# WoW Sound Trigger

A standalone Windows x64 utility for matching one audio cue and optionally pressing Space in a selected foreground window. Its source and executable live outside the Sunder addon and its release packages.

## Run it

1. On a fresh checkout, [publish and test the utility](#build-and-validate) with the .NET 10 SDK. Launch `WowSoundTrigger.exe` from `.local/wow-sound-trigger/`. This local build folder is ignored by Git.
2. To match a recorded sound, select **WAV match** and browse to a clean WAV of the cue, trimmed to 0.15–3 seconds and recorded at 12 kHz or higher. Use a recording of how the cue actually sounds in-game.
3. Start in detection-only mode and play the cue on your default Windows audio output. The status line shows the match count and score. Raise the threshold if unrelated sounds trigger matches, or lower it if the cue is missed.
4. Stop listening, select the WoW window, enable **Send Space to the selected window**, and start again. Space is sent only while the selected process is in the foreground. The cooldown limits repeat presses. Use **Stop** or close the utility to end the session.

The utility listens to the default playback device's mixed audio, so an identical cue played by another app can also trigger a match. Switch output devices before starting or stop and restart capture after a switch. The matcher tolerates volume changes and some overlapping audio. Pitch or speed changes and heavy overlap can cause misses. Space follows the game's current input focus, including an open chat editor.

## Build and validate

Run these commands from the repository root with the .NET 10 SDK.

```powershell
dotnet publish experiments/WowSoundTrigger -c Release -r win-x64 --self-contained true -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -p:DebugType=none -o .local/wow-sound-trigger
$exe = (Resolve-Path '.local/wow-sound-trigger/WowSoundTrigger.exe').Path
$test = Start-Process -FilePath $exe -ArgumentList '--self-test' -Wait -PassThru -WindowStyle Hidden
if ($test.ExitCode -ne 0) { throw "Matcher self-test failed with exit code $($test.ExitCode)" }
```

The published executable bundles the runtime. The self-test verifies rejection of unrelated input and detection of a cue mixed with noise and played at a different amplitude, including across input block boundaries. It does not open a playback device or send keyboard input.
To check a specific WAV and the default capture device, run the Release DLL with dotnet and pass --check-cue followed by the WAV path. This starts capture briefly without playing the file or sending input.

## Troubleshoot a missed cue

Start in detection-only mode. The output label shows the Windows playback device being captured. If the Captured audio meter stays flat while only WoW is playing, look for WoW in Windows Settings under System, Sound, Volume mixer and compare its assigned output with the label. Stop and restart capture after changing the output. Administrator privileges are unnecessary for capture.

Best cue score is the highest normalized waveform match since Start. A brief test with game music and ambience quiet makes the splash easier to compare. To verify the local playback path with a known sample, pass --check-playback and the WAV path to the Release DLL. This plays the WAV and checks the captured score without sending keys.

## Volume spike mode

**Volume spike** is the default trigger mode, with a threshold of 72 on the 0–100 meter. A WAV is optional in this mode. The volume threshold uses the same 0–100 scale as the meter. Start with key sending unchecked, note how high normal game audio reaches, then compare with a bite. Set the threshold between those levels if they are separated. The app can trigger again after the audio falls below the threshold for a short period, subject to the cooldown. The default playback mix includes other apps and game sounds.
The Space triggers count and last trigger time update in both modes even with key sending disabled. The status distinguishes Would send Space, Space sent, and Space skipped.

## Diagnostic CSV

Enable **Save diagnostic CSV** before Start and choose a file. For each update, it logs the timestamp, mode, raw meter reading, configured thresholds, WAV score, volume rearm state, remaining cooldown and trigger decision. It contains measured levels and decisions only. Click Stop to flush and close the file. For a missed bite, note its approximate time so the relevant rows can be compared with the surrounding game audio.

## Delayed second Space

Enable **Send a second Space** and set **Min recast (ms)** and **Max recast (ms)**. The app draws a fresh delay for each qualifying cue. Both bounds accept 100 to 30,000 ms, and default to 1,200 and 1,800 ms. Equal values give a fixed delay. Each qualifying cue can schedule one follow-up after the first Space is sent. Detection-only mode previews both presses. Stop cancels a pending press, and Windows foreground checking applies at the time of each press. The diagnostic CSV reports the follow-up decision separately.

## No-bite timeout

With **Send a second Space** enabled, the no-bite timeout defaults to 35 seconds and accepts 1–300 seconds. The optional 60-second fallback is also enabled by default. The earlier enabled deadline sends one Space and starts a fresh wait. Cast manually for the first attempt. A detected bite cancels the wait and runs the catch-and-recast sequence. If a press is skipped because WoW is in the background, the loop pauses until Stop and Start. Detection-only mode previews retries and the diagnostic CSV distinguishes the two timeout reasons.
