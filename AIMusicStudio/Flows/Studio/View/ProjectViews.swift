// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import SwiftUI

struct ProjectNameView: View {

    @Environment(\.dismiss) private var dismiss
    @State var form: ProjectSheet
    @ObservedObject var model: StudioViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: Margin.x8) {
            Text(form.editing == nil ? Localizations.Projects.new : Localizations.Projects.rename)
                .font(.title2.bold())
            TextField(Localizations.Projects.name, text: $form.name)
                .textFieldStyle(.roundedBorder)
            if form.tracks.isEmpty == false {
                Text(Localizations.Projects.selected(form.tracks.count)).foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button(Localizations.Studio.cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button(form.editing == nil ? Localizations.Projects.create : Localizations.Copy.apply) {
                    model.saveProject(form)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(form.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.canOrganize == false)
            }
        }
        .padding(Margin.x12)
        .frame(width: Margin.x(194))
    }

}

struct ProjectMenu: View {

    let project: MusicProject
    @ObservedObject var model: StudioViewModel

    var body: some View {
        Button(Localizations.Projects.rename) {
            model.renameProject(project)
        }
        Button(Localizations.Projects.delete, role: .destructive) {
            model.pendingProjectDeletion = project
        }
    }

}

struct ProjectPicker: View {

    @Binding var destination: ProjectDestination
    let catalog: ProjectCatalog
    let source: Song?

    var body: some View {
        Picker(Localizations.Projects.project, selection: $destination) {
            if let source {
                let name = catalog.containing(source.id)?.name ?? Localizations.Projects.none
                Text(Localizations.Projects.inherit(name)).tag(ProjectDestination.inherit)
            }
            Text(Localizations.Projects.none).tag(ProjectDestination.unassigned)
            ForEach(catalog.projects) { project in
                Text(project.name).tag(ProjectDestination.project(project.id))
            }
        }
        .lineLimit(1)
    }

}

struct ProjectMoveMenu: View {

    @ObservedObject var model: StudioViewModel
    let ids: Set<UUID>
    let done: () -> Void

    var body: some View {
        Menu {
            Button(Localizations.Projects.new) {
                model.newProject(tracks: ids)
            }
            Divider()
            ForEach(model.state.catalog.projects) { project in
                Button(project.name) {
                    move(project.id)
                }
            }
            Divider()
            Button(Localizations.Projects.remove) {
                move(nil)
            }
        } label: {
            Label(Localizations.Projects.move, systemImage: "folder")
        }
        .disabled(ids.isEmpty || model.canOrganize == false)
    }

    private func move(_ target: UUID?) {
        if model.changeProject(.move(ids, target)) {
            done()
        }
    }

}
