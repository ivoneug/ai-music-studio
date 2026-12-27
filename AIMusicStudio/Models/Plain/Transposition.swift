// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

struct Transposition: Equatable {

    enum Target {
        case all
        case vocal
    }

    static let range = -12...12
    var semitones = 0
    var target = Target.all

}
