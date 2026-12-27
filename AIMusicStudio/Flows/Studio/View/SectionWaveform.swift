// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct SectionWaveform: View {

    // MARK: - Properties
    @Binding var section: SectionSelection
    let music: MusicAnalysis
    let preview: StudioPreview?
    let position: Double
    var frameLimit: Int?
    @State private var dragging = false
    @State private var dragOrigin: Int?

    // MARK: - Computed properties
    private var range: Range<Int> {
        section.range
    }

    private var playhead: Double {
        if case .selection(_, let clip) = preview {
            return time(clip.lowerBound) + position
        }
        return position
    }

    // MARK: - Layout
    var body: some View {
        let start = time(range.lowerBound) / music.duration
        let end = time(range.upperBound) / music.duration
        WaveformBars(peaks: music.peaks, highlight: start..<end)
            .frame(height: Margin.x16)
            .overlay {
                GeometryReader { proxy in
                    let scale = proxy.size.width / music.duration
                    let left = start * proxy.size.width
                    let right = end * proxy.size.width
                    ZStack(alignment: .leading) {
                        Color.clear
                        Color.accentColor.opacity(0.13)
                            .frame(width: right - left)
                            .offset(x: left)
                        handle.offset(x: left)
                        handle.offset(x: max(left, right - Margin.x2))
                        if preview != nil {
                            Rectangle().fill(.primary).frame(width: Margin.x1)
                                .offset(x: min(proxy.size.width, playhead * scale))
                        }
                    }
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                        if dragging == false {
                            dragging = true
                            let location = value.startLocation.x
                            section.adjustingStart = location < (left + right) / 2
                            if location > left + Margin.x4 && location < right - Margin.x4 {
                                dragOrigin = range.lowerBound
                                section.adjustingStart = true
                            }
                        }
                        if let dragOrigin, scale > 0 {
                            let delta = Int((value.translation.width / scale * Double(SectionEdit.rate)).rounded())
                            section.relocate(start: dragOrigin + delta, limit: frameLimit ?? music.lastFrame)
                            return
                        }
                        let fraction = max(0, min(1, value.location.x / max(1, proxy.size.width)))
                        let frame = Int((fraction * music.duration * Double(SectionEdit.rate)).rounded())
                        section.move(to: frame, limit: frameLimit ?? music.lastFrame)
                    }.onEnded { _ in
                        dragging = false
                        dragOrigin = nil
                    })
                }
            }
    }

    // MARK: - Private methods
    private var handle: some View {
        Capsule().fill(Color.accentColor).frame(width: Margin.x2)
    }

    private func time(_ frames: Int) -> Double {
        Double(frames) / Double(SectionEdit.rate)
    }

}
