// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

@MainActor
extension StudioProvider {

    func saveNote(_ text: String, for song: Song) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let result = updateSong(song) { current in
            current.note = trimmed.isEmpty ? nil : trimmed
        }
        return result != nil
    }

    func compare(_ first: UUID, _ second: UUID) -> Bool {
        guard first != second, state.previewing == nil,
              let left = state.songs.first(where: { $0.id == first }),
              let right = state.songs.first(where: { $0.id == second }) else {
            return false
        }
        let pair = TrackComparison(first: first, second: second)
        let offset = state.current.map { pair.contains($0.id) } == true ? player.position : 0
        do {
            try player.compare(left.audio, right.audio, from: offset)
            state.comparison = pair
            state.current = left
            state.failure = nil
            refresh()
            return true
        } catch {
            report(error)
            return false
        }
    }

    func listen(_ id: UUID) {
        guard let pair = state.comparison, pair.contains(id), state.current?.id != id,
              let song = state.songs.first(where: { $0.id == id }) else {
            return
        }
        player.swapTracks()
        state.current = song
        refresh()
    }

    func endComparison() {
        player.endComparison()
        state.comparison = nil
        refresh()
    }

    func play(_ song: Song) {
        do {
            if state.current?.id != song.id {
                if state.comparison?.contains(song.id) == true {
                    listen(song.id)
                    if player.playing {
                        return
                    }
                } else {
                    try player.load(song.audio)
                    state.comparison = nil
                    state.current = song
                }
            }
            player.toggle()
            refresh()
        } catch {
            report(error)
        }
    }

}
