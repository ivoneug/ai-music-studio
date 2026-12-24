// Copyright (c) 2026 Evgeniy Ivon. All rights reserved.

import Foundation

struct SeedSelection {

    // MARK: - Properties
    private(set) var text = String(UInt32.random(in: .min ... .max))
    private(set) var locked = false
    private var used = false

    // MARK: - Computed properties
    var value: UInt32? {
        UInt32(text)
    }

    // MARK: - Internal methods
    mutating func enter(_ string: String) {
        guard locked == false else {
            return
        }
        text = string
        used = false
    }

    mutating func roll() {
        guard locked == false else {
            return
        }
        let previous = value
        repeat {
            text = String(UInt32.random(in: .min ... .max))
        } while value == previous
        used = false
    }

    mutating func toggle() {
        guard value != nil else {
            return
        }
        locked.toggle()
    }

    mutating func next() -> UInt32? {
        if used && locked == false {
            roll()
        }
        used = true
        return value
    }

}
