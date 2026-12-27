// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

@MainActor
extension StudioProvider {

    func readReference(_ url: URL) async throws -> ReferenceSource {
        try await ReferenceSource.read(url)
    }

    func render(
        _ song: Song, revision: Revision?, destination: ProjectDestination = .inherit,
        reference: AudioReference? = nil
    ) async throws {
        var codes: String?
        var score: String?
        var operation = revision?.kind
        if let reference {
            guard let input = try await referenceInput(reference), state.cancelling == false else {
                return
            }
            if reference.info.mode == .continuation {
                codes = input
                operation = .extend
            } else {
                score = input
                operation = .cover
            }
            state.status = Localizations.Stage.loading
            state.progress = nil
            state.remaining = nil
            changes.send()
        } else if let revision, revision.kind == .cover {
            score = try await coverScore(revision, mode: song.draft.mode)
            guard state.cancelling == false, score != nil else {
                return
            }
            state.status = Localizations.Stage.loading
            state.progress = nil
            state.remaining = nil
            changes.send()
        } else if let revision, revision.kind == .remaster || song.draft.engine == .yue {
            do {
                if song.draft.engine == .yue {
                    let replay = try await library.yueReplay(for: revision.source)
                    codes = replay.semanticTokens
                    score = replay.abc
                } else {
                    codes = try await library.codes(for: revision.source)
                }
            } catch {
                state.failure = Localizations.Error.replay
                return
            }
            guard state.cancelling == false else {
                return
            }
        }
        let folder = song.audio.deletingLastPathComponent()
        let input = folder.appending(path: "request.json")
        let manager = FileManager.default
        try manager.createDirectory(at: folder, withIntermediateDirectories: true)
        var saved = false
        defer {
            if saved == false {
                try? manager.removeItem(at: folder)
            }
        }
        let data = try song.draft.requestData(audioCodes: codes, operation: operation, score: score)
        try data.write(to: input, options: .atomic)
        let tool = song.draft.engine == .yue ? "yue-synth" : "mm-synth"
        let context = operation == .cover ? "24576" : song.draft.context
        guard try await runEngine(tool, input: input, output: song.audio, context: context) else {
            return
        }
        var result = song
        if song.draft.engine == .yue {
            let replay = try await library.yueReplay(for: song)
            result.semanticFrames = replay.semanticTokens.split(separator: ",").count
            guard state.cancelling == false else {
                return
            }
            if operation == .cover, replay.abc != score {
                throw CocoaError(.fileReadCorruptFile)
            }
            if let codes {
                let matches = operation == .extend
                    ? replay.semanticTokens.hasPrefix(codes + ",")
                    : replay.semanticTokens == codes
                guard matches, replay.abc == score else {
                    throw CocoaError(.fileReadCorruptFile)
                }
            }
        }
        try publish(result, destination: destination)
        saved = true
    }

}

@MainActor
private extension StudioProvider {

    func referenceInput(_ reference: AudioReference) async throws -> String? {
        let manager = FileManager.default
        let folder = manager.temporaryDirectory.appending(path: UUID().uuidString)
        try manager.createDirectory(at: folder, withIntermediateDirectories: false)
        defer { try? manager.removeItem(at: folder) }
        let audio = folder.appending(path: "reference.wav")
        let data = try await SectionMixer.clip(source: reference.source.audio, range: reference.info.range)
        try Task.checkCancellation()
        try data.write(to: audio)
        let update: @Sendable (Int, Int) async -> Void = { index, count in
            await self.showDownload(index, count)
        }
        if reference.info.mode != .continuation {
            if models.transcriptionReady == false {
                try await models.installTranscriber(update: update)
            }
            try Task.checkCancellation()
            return try await transcribe(audio, mode: reference.info.mode.composition)
        }
        try await models.installTokenizer(update: update)
        try Task.checkCancellation()
        let csv = folder.appending(path: "codes.csv")
        let command = Command(
            executable: Bundle.main.bundleURL.appending(path: "Contents/Helpers/yue-tokenize"),
            arguments: ["--model", YueWeights.tokenizer.destination.path, "--audio", audio.path, "--out", csv.path]
        )
        state.status = Localizations.Reference.tokenizing
        changes.send()
        guard await run(command), state.cancelling == false else {
            return nil
        }
        let codes = try String(contentsOf: csv, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
        let frames = codes.split(separator: ",", omittingEmptySubsequences: false)
        guard frames.count >= SectionEdit.rate, frames.allSatisfy({ UInt16($0).map { $0 < 32768 } == true }) else {
            throw ReferenceError.invalid
        }
        return frames.prefix(reference.info.range.count).joined(separator: ",")
    }

    func coverScore(_ selection: Revision, mode: Composition) async throws -> String? {
        let update: @Sendable (Int, Int) async -> Void = { index, count in
            await self.showDownload(index, count)
        }
        if models.ready(.yue) == false {
            try await models.install(.yue, update: update)
        }
        try Task.checkCancellation()
        let options = selection.cover.score
        let notation: String?
        switch options.source {
        case .file:
            notation = options.notation
        case .saved:
            guard let saved = try await library.yueReplay(for: selection.source).abc,
                  ScoreParser.valid(saved, mode: selection.source.draft.mode) else {
                state.failure = Localizations.Cover.invalid
                return nil
            }
            notation = saved
        case .audio:
            if models.transcriptionReady == false {
                try await models.installTranscriber(update: update)
            }
            try Task.checkCancellation()
            notation = try await transcribe(selection.source.audio, mode: mode)
        }
        guard let notation else {
            return nil
        }
        let original = mode == .melody ? ScoreParser.melody(notation) : notation
        do {
            return try ScoreTransposer.apply(options.shift, to: original)
        } catch ScoreTransposer.Failure.missingVocal {
            state.failure = Localizations.Transpose.missing
        } catch {
            state.failure = Localizations.Transpose.unsupported
        }
        return nil
    }

    func transcribe(_ audio: URL, mode: Composition) async throws -> String? {
        let manager = FileManager.default
        let folder = manager.temporaryDirectory.appending(path: UUID().uuidString)
        try manager.createDirectory(at: folder, withIntermediateDirectories: false)
        defer {
            try? manager.removeItem(at: folder)
        }
        let score = folder.appending(path: "score.abc")
        let command = Command(
            executable: Bundle.main.bundleURL.appending(path: "Contents/Helpers/yue-transcribe"),
            arguments: ["--model", YueWeights.transcriber.destination.path, "--audio", audio.path, "--out", score.path]
                + (mode == .melody ? ["--melody-only"] : [])
        )
        state.status = Localizations.Stage.transcribe
        changes.send()
        guard await run(command), state.cancelling == false else {
            return nil
        }
        do {
            return try await ScoreParser.read(score, mode: mode)
        } catch {
            state.failure = Localizations.Cover.invalid
            return nil
        }
    }

}
