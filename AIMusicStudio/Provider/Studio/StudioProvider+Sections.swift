// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

@MainActor
extension StudioProvider {

    func loadHistory(_ source: Song) {
        state.history = []
        do {
            state.history = try library.history(for: source)
            changes.send()
        } catch {
            report(error)
        }
    }

    func reinterpret(_ source: Song, edit: SectionEdit) {
        guard source.draft.engine == .miniMax, state.installed.contains(.miniMax), state.busy == false, edit.valid,
              state.songs.contains(where: { $0.id == source.id }) else {
            return
        }
        stopPreview()
        start(Localizations.Stage.loading)
        Task { @MainActor in
            defer {
                finish()
            }
            do {
                guard let original = try? await library.codes(for: source) else {
                    throw SectionError.codes
                }
                let section = try SectionCodes(original: original, range: edit.range)
                guard state.cancelling == false else {
                    return
                }
                let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
                let take = SectionTake(source: source, edit: edit, folder: folder)
                guard try await renderTake(take, section: section) else {
                    return
                }
                state.takes.append(take)
                state.history.append(edit)
                try library.saveHistory(state.history, for: source)
            } catch {
                report(error)
            }
        }
    }

    func audition(_ preview: StudioPreview?) {
        guard state.busy == false else {
            return
        }
        let stop = state.previewing == preview && (previewPlayer.playing || previewTask != nil)
        stopPreview()
        guard let preview, stop == false else {
            refresh()
            return
        }
        state.previewing = preview
        previewTask = Task { @MainActor in
            defer {
                if Task.isCancelled == false {
                    previewTask = nil
                    refresh()
                }
            }
            do {
                switch preview {
                case .full(let url):
                    try previewPlayer.load(url)
                case .selection(let url, let range):
                    let clip = try await SectionMixer.clip(source: url, range: range)
                    try Task.checkCancellation()
                    try previewPlayer.load(clip)
                }
                previewPlayer.toggle()
            } catch where Task.isCancelled == false {
                report(error)
            } catch {
                return
            }
        }
        changes.send()
    }

    func apply(_ take: SectionTake, fade: Double, save: Bool) async -> Bool {
        guard state.busy == false, state.takes.contains(where: { $0.id == take.id }) else {
            return false
        }
        stopPreview()
        start(Localizations.Edit.mixing)
        defer {
            finish()
        }
        var edit = take.edit
        edit.fade = fade
        do {
            try await SectionMixer.mix(source: take.source.audio, segment: take.segment, edit: edit, output: take.preview)
            guard state.cancelling == false else {
                return false
            }
            if save {
                try saveTake(take, edit: edit)
            } else {
                try previewPlayer.load(take.preview)
                previewPlayer.seek(max(0, Double(edit.range.lowerBound) / Double(SectionEdit.rate) - 1))
                state.previewTime = previewPlayer.position
                previewPlayer.toggle()
                state.previewing = .full(take.preview)
            }
            return true
        } catch {
            report(error)
            return false
        }
    }

    func closeEditor() {
        guard state.busy == false else {
            return
        }
        stopPreview()
        for take in state.takes {
            try? FileManager.default.removeItem(at: take.folder)
        }
        state.takes = []
        state.history = []
        state.failure = nil
        changes.send()
    }

    private func stopPreview() {
        previewTask?.cancel()
        previewTask = nil
        previewPlayer.unload()
        state.previewing = nil
        state.previewTime = 0
        if player.playing {
            player.toggle()
            refresh()
        }
    }

    private func renderTake(_ take: SectionTake, section: SectionCodes) async throws -> Bool {
        let manager = FileManager.default
        try manager.createDirectory(at: take.folder, withIntermediateDirectories: true)
        var complete = false
        defer {
            if complete == false {
                try? manager.removeItem(at: take.folder)
            }
        }
        var draft = take.edit.draft(for: take.source)
        let input = take.folder.appending(path: "section.json")
        let generated = take.folder.appending(path: "generated.json")
        try draft.requestData(audioCodes: section.reference, caption: take.edit.prompt).write(to: input)
        guard try await runEngine("mm-lm", input: input, output: generated, context: draft.context) else {
            return false
        }
        let fresh = try await library.codes(at: generated, seed: take.edit.seed)
        let codes = try section.replacing(with: fresh)
        draft.duration = codes.duration
        let window = take.folder.appending(path: "window.json")
        try draft.requestData(audioCodes: codes.window, caption: take.edit.prompt).write(to: window)
        guard try await runEngine("mm-synth", input: window, output: take.segment, context: draft.context) else {
            return false
        }
        try take.source.draft.requestData(audioCodes: codes.full).write(to: take.folder.appending(path: "track.json"))
        try await SectionMixer.mix(source: take.source.audio, segment: take.segment, edit: take.edit, output: take.preview)
        complete = state.cancelling == false
        return complete
    }

    private func saveTake(_ take: SectionTake, edit: SectionEdit) throws {
        let source = take.source
        let song = Song(id: UUID(), date: Date(), title: source.title, draft: source.draft, sourceID: source.id, edit: edit)
        let folder = song.audio.deletingLastPathComponent()
        let manager = FileManager.default
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            try manager.copyItem(at: take.preview, to: song.audio)
            try manager.copyItem(at: take.folder.appending(path: "track.json"), to: song.replay)
            try manager.copyItem(at: take.folder.appending(path: "section.json"), to: folder.appending(path: "request.json"))
            try library.saveHistory(state.history, for: song)
            try publish(song)
        } catch {
            try? manager.removeItem(at: folder)
            throw error
        }
    }

}
