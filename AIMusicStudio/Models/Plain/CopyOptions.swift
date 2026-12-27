// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct CopyOptions: Identifiable {

    let id = UUID()
    let source: Song
    let editing: Bool
    let instrumental: Bool
    let engine: MusicModel
    var score = ScoreOptions()
    var destination = ProjectDestination.inherit
    var creatingProject = false
    var projectName = String.empty

}
