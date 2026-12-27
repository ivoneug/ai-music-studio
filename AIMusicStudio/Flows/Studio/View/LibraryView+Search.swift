// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

extension LibraryView {

    var searchBar: some View {
        HStack(spacing: Margin.x5) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(Localizations.Library.search, text: $query.text)
                .textFieldStyle(.plain)
            if query.active || query.text.isEmpty == false {
                Button {
                    query = LibraryQuery()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.borderless)
                .help(Localizations.Library.clear)
            }
            Menu {
                Picker(Localizations.Library.engine, selection: $query.engine) {
                    Text(Localizations.Library.all).tag(MusicModel?.none)
                    ForEach(MusicModel.allCases, id: \.self) { engine in
                        Text(engine.title).tag(Optional(engine))
                    }
                }
                Picker(Localizations.Studio.quality, selection: $query.quality) {
                    Text(Localizations.Library.all).tag(Int?.none)
                    ForEach([12, 30, 60], id: \.self) { steps in
                        Text(Draft(steps: steps).qualityTitle).tag(Optional(steps))
                    }
                }
                Picker(Localizations.Library.type, selection: $query.kind) {
                    Text(Localizations.Library.all).tag(LibraryQuery.Kind?.none)
                    ForEach(LibraryQuery.Kind.allCases, id: \.self) { kind in
                        Text(kind.title).tag(Optional(kind))
                    }
                }
            } label: {
                Label(Localizations.Library.filters, systemImage: query.filtered
                      ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
            }
            .fixedSize()
            Button("A/B") {
                if selecting {
                    if model.compare(selected) {
                        endSelection()
                    }
                } else {
                    selecting = true
                }
            }
            .help(selected.count == 2 ? Localizations.Library.compare : Localizations.Library.choose)
            .disabled((selecting && selected.count != 2) || model.state.busy)
        }
        .padding(.horizontal, Margin.x8)
        .padding(.top, Margin.x6)
    }

}

struct VersionNoteView: View {

    let model: StudioViewModel
    let song: Song
    @State private var text: String
    @Environment(\.dismiss) private var dismiss

    init(model: StudioViewModel, song: Song) {
        self.model = model
        self.song = song
        _text = State(initialValue: song.note ?? .empty)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Margin.x6) {
            Text(Localizations.Library.note).font(.headline)
            Text(song.title).lineLimit(1).foregroundStyle(.secondary)
            TextEditor(text: $text)
                .font(.body)
                .padding(Margin.x4)
                .background(.background, in: RoundedRectangle(cornerRadius: Margin.x4))
                .frame(height: Margin.x(70))
            HStack {
                Spacer()
                Button(Localizations.Studio.cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button(Localizations.Library.save) {
                    if model.saveNote(text, for: song) {
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(Margin.x10)
        .frame(width: Margin.x(210))
    }

}
