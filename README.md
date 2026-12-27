# AI Music Studio

**English** · [Русский](README.ru.md) · [Roadmap (in Russian)](ROADMAP.md)

A native macOS app for generating music locally with YuE2 and MiniMax Music 3 on Apple Silicon.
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

**YuE2 is selected by default.** Choose **Download YuE2 (4.34 GB)** in **Home**.
To use MiniMax Music 3, switch engines in the upper-right menu and download its weights.
Each engine has its own files. You can install either one or both.

| Engine | Download | Library actions |
| --- | --- | --- |
| [YuE2](https://huggingface.co/Serveurperso/YuE2-GGUF) | 4.34 GB | Cover, Re-render, Continue, Remaster |
| [MiniMax Music 3](https://huggingface.co/Serveurperso/MiniMax-Music3-GGUF) | 9.97 GB | Cover via YuE2, Reinterpret, Extend, Remaster |

The optional `./Scripts/models.sh` installer downloads MiniMax only. Use one installer at a time.
Both installers verify downloaded files with SHA-256. See the [MiniMax license](https://huggingface.co/MiniMaxAI/MiniMax-Music3/blob/main/LICENSE).

The app stores weights in `~/Library/Application Support/AIMusicStudio/Models/`.
The adjacent `Library/` folder holds audio, prompts, lyrics and generation settings.
**Use these settings** restores the track’s engine and locks its composition seed.
Older tracks without an engine label open as MiniMax tracks.

## Your first track with YuE2

**Home** returns to the current draft. **New song** (⌘N) clears the editor and resets the seed.
Use the return arrow in the library to copy a song’s settings. Choose **Preserve composition**
to reuse the melody with or without chords. Choose audio, a compatible saved score or an ABC file.
Click the source song above the title to adjust
these options and transposition without losing your edits.

1. In **Home**, describe the sound. Try *warm electric piano, restrained drums, 1980s pop*.
   For a song, turn off **Instrumental** and enter lyrics.
2. Start with **Composition → Auto**, **15 seconds** and **Fast**, then click **Generate music**.
   Auto plans melody and chords. **Melody** plans notes only. **Direct** skips the score.
3. In **Library** or **Favorites**, choose an action on the take you like.
   Each action creates a separate track and keeps the original.

| Goal | Action | What changes |
| --- | --- | --- |
| Try a different performance | **Re-render** | Enter a new **Acoustic seed** or roll the dice. Quality and duration stay fixed, even on High. |
| Turn a draft into a longer song | **Continue** | Set the total length. Choosing 60 seconds for a 15-second draft adds 45 seconds. |
| Render at higher quality | **Remaster** | Increase synthesis steps while keeping both seeds. Available on Fast and Standard tracks. |

YuE2 saves stereo WAV at 48 kHz. In `track.json` it stores the score when available and a sequence
of musical codes called semantic tokens. **Re-render** and **Remaster** reuse the entire sequence.
**Continue** keeps those tokens at the start and writes more. All three render the full audio again,
so both the vocals and the backing can sound different.

For example, if you like the melody but a word sounds doubled, try **Re-render**.
The composition seed (`lm_seed`) stays fixed and only the acoustic seed (`seed`) changes.
You can compare takes in the library and continue or remaster your favorite with its acoustic seed.

## Projects and versions

In **Library**, click **Select**, check the tracks and choose **Move to project**.
**Related versions** preselects tracks linked by their source IDs. Review the selection
and choose a new or existing project. Tracks with matching titles are never grouped by name.

Open a project in the sidebar to expand or collapse branches. Right-click a song or use **Manage**
to choose an **Original** for new versions and a **Master** for release. They can be the same track.
Favorites are independent. If the first group has one root, it becomes the original automatically.

Covers, continuations, remasters, re-renders and section edits inherit their source project.
The copy dialog lets you change the destination or start a new project.
Deleting a project leaves all tracks in the library. Deleting a parent keeps its versions.

## Search and compare versions

Search **Library**, **Favorites** or a project by title, prompt, lyrics or notes.
Combine filters for engine, quality and generation type. Search includes collapsed branches.
Click the note icon beside a title to save a note for that version. Save an empty note to remove it.

Click **A/B**, select two tracks and click **A/B** again. Switch between **A** and **B** in
the player without losing your position. Both tracks share the timeline up to the end of
the shorter track. The player matches elapsed time, without adjusting tempo or aligning beats.
Click **×** to keep listening to the active track at full length.

## Albums

Click **New album** in the sidebar and use **Add project** to build the track list.
You can also right-click a project and choose **Add to album**. Drag rows or use
the arrows to change the order. The star menu selects the project's master for
every album that includes it. Removing a project from an album keeps its songs.

To include a second take, choose **Add version** and select a recording from the project.
You can also right-click a song in the library and choose **Add to album**. Pinned versions
keep their place and recording when the project master changes. If a master and a pinned
version point to the same recording, remove one entry or change the master before export.

Click **Export WAV files** and choose a parent folder.
The app creates a folder named after the album and copies the original WAV files
in track order, starting with `01 - Title.wav`. Repeated exports get a new folder.

## Reference Audio

In **Home**, select YuE2 and click **Reference Audio**. Choose a mono or stereo WAV,
MP3, M4A or AIFF recording up to five minutes long. Drag the waveform handles to
select a passage, or drag inside the selection to move it. Preview it before applying.

- **Melody** extracts the lead line for a new arrangement.
- **Melody & Chords** also supplies the estimated harmony.
- **Continue** starts with a new rendering of the selected passage and writes the rest.
  The song duration includes this opening. Set it longer than the selection.

Enter your own style and lyrics. YuE2 uses the reference mode in place of the usual
composition picker. For copied drafts, turn off **Preserve composition** first.
Click the filename to adjust the selection or **×** to detach it. The original file
stays untouched. Analysis runs locally. The first use may download MERT, SheetSage2
or the audio tokenizer (47 MB). A reference does not guarantee voice or tone matching.

## Cover with melody and chords

Choose **Cover** on a YuE2 or MiniMax track in **Library** or **Favorites**.
YuE2 creates a new arrangement using the original lyrics or instrumental setting.
Cover always uses both melody and chords. Edit **Cover title** to name the new track.
A blank title keeps the original name. Pick a score source.

- **From audio** transcribes the recording on your Mac. The first use may require
  an additional 1.01 GB for SheetSage2 and MERT. Use this for the performance you actually hear.
- **Saved score** reuses the plan from a YuE2 Auto track. The recorded performance can differ
  from that plan, especially after continuing a song.
- **ABC file** lets you supply a UTF-8 score with a key, notes and quoted chord symbols.
  The file replaces the score for this cover only.

Replace the style description with your new arrangement, for example *soft Rhodes piano,
warm bass and brushed drums*. Check the duration, quality and seed, then click **Create cover**.
The app saves a separate YuE2 track with its own tokens and a copy of the score.
The score guides generation. Individual notes, timing and the singer’s voice can change.
If no chords were detected, try another score source.

## From draft to final track with MiniMax

1. In **Home**, enter your prompt and full lyrics. Try 15 seconds on **Fast**.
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

One MiniMax run on an M3 Pro with 18 GB of unified memory, using Standard quality and a fixed seed.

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
Rerun it when updating an existing checkout to build all five helpers, including `yue-tokenize`.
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
For YuE2 generation, re-rendering, continuation and remaster tests, use `TEST_RUNNER_STUDIO_YUE=1`.
For all three reference modes, set `TEST_RUNNER_STUDIO_REFERENCE` to an absolute path to a local music file at least eight seconds long.
For Cover tests, install the transcription weights and set `TEST_RUNNER_STUDIO_COVER=1`.
Combine it with `TEST_RUNNER_STUDIO_RENDER=1` to test an ABC cover of a MiniMax track.
Live tests are skipped by default.

## Architecture

SwiftUI and AppKit handle the interface, Combine delivers state updates and AVFoundation plays audio.
The app runs [yue2.cpp](https://github.com/ServeurpersoCom/yue2.cpp) or
[minimaxmusic.cpp](https://github.com/ServeurpersoCom/minimaxmusic.cpp) locally using GGML and Metal. No HTTP server is required.

Views call view models, which delegate to providers backed by core services and repositories.
See [AGENTS.md](AGENTS.md) for the project conventions (in Russian).
