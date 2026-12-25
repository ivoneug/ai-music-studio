# AI Music Studio

**English** · [Русский](README.ru.md) · [Roadmap (in Russian)](ROADMAP.md)

A native macOS app for generating music locally with MiniMax Music 3 and YuE2 on Apple Silicon.
Describe a sound, try a few short drafts, then turn your favorite into a full-length track
and export it as a WAV file. Once the model is installed, you can work offline.

## Features

- **Songs and instrumentals.** Describe the genre, tempo, instruments and mood. For vocals,
  turn off **Instrumental** and add lyrics with `[Verse]` and `[Chorus]` on separate lines.
  Instrumental mode is a hint to the model, so you may still hear vocals.
- **Target length** from 4 seconds to 5 minutes. Pick a preset, adjust the slider or use
  **Auto** to let the model decide within the five-minute limit. A track can end early.
- **Three quality levels.** Fast, Standard and High use 12, 30 and 60 synthesis steps
  per window, respectively.
- **Local library.** Play tracks, mark favorites, reuse settings and export WAV files.
  Each extension or remaster gets its own entry, so you can compare it with the original.
- **Move to Trash.** Click the trash icon in the library, favorites or player and confirm.
  Only that track’s folder moves to the macOS Trash. Other versions and exported files stay in place.

## First run

You need a Mac with Apple Silicon and macOS 14 or later. To build the app from source,
follow the [build instructions](#building).

Select an engine in the upper-right menu and download its weights in the app.
The optional `./Scripts/models.sh` installer only downloads MiniMax.
Use one installer at a time. Both verify each file against its SHA-256 checksum.

The [GGUF weights](https://huggingface.co/Serveurperso/MiniMax-Music3-GGUF) take up 9.97 GB
and are distributed separately under the [MiniMax license](https://huggingface.co/MiniMaxAI/MiniMax-Music3/blob/main/LICENSE).
The app stores everything under `~/Library/Application Support/AIMusicStudio/`.
`Models/` holds the weights. `Library/` holds the audio and generation requests, including prompts and lyrics.

## YuE2

[YuE2 weights](https://huggingface.co/Serveurperso/YuE2-GGUF) take 4.34 GB. The app runs
[yue2.cpp](https://github.com/ServeurpersoCom/yue2.cpp) locally and saves stereo WAV at 48 kHz.
**Auto** plans melody and chords, **Melody** plans notes only and **Direct** skips the score.
The library stores the generated score when available and the semantic tokens in `track.json`.
**Re-render** saves a separate take with a new acoustic seed. Enter a value or roll the dice.
The score, semantic tokens, composition seed and quality stay fixed. Both vocals and instruments
can sound different. Use **Re-render** again on a saved take to try another seed.
**Continue** keeps the track’s tokens and writes up to the new total duration.
Rendering the full track again can change how the opening sounds. **Remaster** reuses all tokens.
**Reinterpret** is currently available for MiniMax only.

## From draft to final track with MiniMax

1. In **Create**, enter your prompt and full lyrics. Try 15 seconds on **Fast**.
   Leave the seed unlocked to get a new variation with each run.
2. When you like a take, lock the displayed seed. To return to an older take, choose
   **Use these settings** in the library. This restores the settings and locks the seed.
3. For a longer song, choose **Extend** and increase the target length. You can also raise
   the quality. The engine composes the track again with the same prompt, lyrics and seed.
   The opening may sound different from the draft.
4. If you like the arrangement and length, choose **Remaster** to render the saved musical
   codes from `track.json` at a higher quality. This requires the original codes and a quality
   level above the current one.

To enter a seed from `0` to `4294967295` or roll the dice, unlock it first.
For a new composition the app uses the same value for `lm_seed` and `seed`. Older tracks without a saved seed use `42`.
All generation settings stay locked until the run finishes or you cancel it.

## Reinterpret

In **Library** or **Favorites**, click **Reinterpret** on a track with saved musical codes.

1. Drag the selection or either edge. Adjust **Start** and **Duration** in 40 ms steps.
   **Nearest beat** snaps the active edge to the estimated grid. Click ▶ to hear the selection.
2. Edit the prompt. The seed stays fixed until you change it. Use the dice for a random seed
   or the reset button to restore the original seed without changing the prompt.
3. **Reinterpret** generates one take with the original lyrics and quality. The history menu
   restores the original prompt and seed or a previous take’s prompt, seed, selection and fade.
4. Preview starts up to one second before the edit. The crossfade defaults to 80 ms at each
   join. Set it to zero for a hard cut. Adjusting it requires no new generation.
5. **Save as new track** keeps the selected mix. Closing discards temporary audio.
   The settings history stays with the track. Reopen it and generate again to hear an unsaved take.

For each frame, `mm-lm --reinterpret` keeps the source
semantic token and generates seven acoustic tokens conditioned on it. This helps retain the
musical phrasing, although individual notes and timbres can change. If the original codes
are unavailable, the edit stops. The app verifies the semantic sequence before synthesis,
renders the selection with a short section of the original as context, and crossfades inside
the selection. The WAV samples outside the selection stay identical.

**Extend** is unavailable on an edited version because regenerating from the original seed would lose
the edit. **Remaster** resynthesizes the entire combined code sequence, including the original tail.
It cannot reproduce the exact WAV crossfade.

## Performance

One run on an M3 Pro with 18 GB of unified memory, using Standard quality and a fixed seed.

| Target length | Elapsed time | Peak process memory |
| --- | --- | --- |
| 15 s | 3 min 32 s | 8.59 GB |
| 30 s | 7 min 14 s | 8.71 GB |
| 60 s | 16 min 12 s | 8.94 GB |

The table covers the entire `mm-synth` run. The app estimates time remaining for the current
stage only. Longer tracks and High quality were outside this benchmark.

Run `./Scripts/benchmark.sh` with the model installed to repeat the three runs in sequence.
It checks the WAV files with Python 3, measures peak memory footprint with `/usr/bin/time -l`
and leaves logs and audio in `build/benchmark.*`.

## Building

You need Xcode with the Metal Toolchain, Git, CMake, [XcodeGen](https://github.com/yonaskolb/XcodeGen),
[SwiftGen](https://github.com/SwiftGen/SwiftGen) and [SwiftLint](https://github.com/realm/SwiftLint).
Set `DEVELOPMENT_TEAM_ID` in [Scripts/project.env](Scripts/project.env) for your signing team.

```bash
brew install cmake xcodegen swiftgen swiftlint
./Scripts/engine.sh
(cd Scripts && ./generateProject.sh)
open AIMusicStudio.xcodeproj
```

On the first run, `engine.sh` fetches pinned versions of both engines and GGML, applies
the [progress](Scripts/progress.patch) and [Reinterpret](Scripts/reinterpret.patch) patches and builds the tools.
Rerun it when updating an existing checkout to build all three helpers, including `yue-synth`.
Run the **AIMusicStudio** scheme with ⌘R. Repeat the project generation step after adding
or removing files or editing localizations.

### Tests

```bash
swiftlint
xcodebuild -project AIMusicStudio.xcodeproj -scheme AIMusicStudio \
  -destination 'platform=macOS,arch=arm64' \
  -derivedDataPath ~/Library/Developer/Xcode/DerivedData/AIMusicStudio-agent test
```

To include the end-to-end tests, install the model and prefix the `xcodebuild` command with
`TEST_RUNNER_STUDIO_RENDER=1`. The tests run in a temporary directory and cover
extension, remastering, section generation, preview and preservation of the untouched WAV samples.
For YuE2 generation, continuation and remaster tests, use `TEST_RUNNER_STUDIO_YUE=1`.
Live tests are skipped by default.

## Architecture

SwiftUI and AppKit handle the interface, Combine delivers state updates and AVFoundation plays audio.
The app runs [minimaxmusic.cpp](https://github.com/ServeurpersoCom/minimaxmusic.cpp) as a local
process using GGML and Metal. No HTTP server is required.

Views call view models, which delegate to providers backed by core services and repositories.
See [AGENTS.md](AGENTS.md) for the project conventions (in Russian).
