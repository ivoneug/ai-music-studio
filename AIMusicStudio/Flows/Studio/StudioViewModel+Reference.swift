// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import AppKit
import UniformTypeIdentifiers

struct ReferenceSheet: Identifiable {
    let id = UUID()
    let url: URL
    let existing: AudioReference?
}

extension StudioViewModel {

    var referenceFits: Bool {
        reference?.info.fits(draft.targetDuration) ?? true
    }

    func readReference(_ url: URL) async throws -> ReferenceSource {
        try await provider.readReference(url)
    }

    func chooseReference() {
        guard provider.state.busy == false else {
            return
        }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.wav, .mp3, .mpeg4Audio, .aiff]
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            referenceSheet = ReferenceSheet(url: url, existing: nil)
        }
    }

    func editReference() {
        if let reference {
            referenceSheet = ReferenceSheet(url: reference.source.audio, existing: reference)
        }
    }

    func previewReference(_ reference: AudioReference) {
        guard reference.valid else {
            return
        }
        provider.audition(.selection(reference.source.audio, reference.info.range))
    }

    func applyReference(_ value: AudioReference?) {
        guard provider.state.busy == false, draft.engine == .yue, preservation == .off, value?.valid != false else {
            return
        }
        stopSelection()
        reference = value
        referenceSheet = nil
    }

}
