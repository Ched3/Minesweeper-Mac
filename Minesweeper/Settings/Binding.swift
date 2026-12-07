//
//  Binding.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 7/20/25.
//

import AppKit
import Defaults

/// A game action that can be triggered from the keyboard. Keys act on the tile under the cursor.
enum KeyAction: String, CaseIterable {
    case reveal
    case flag
    case newGame

    var title: String {
        switch self {
        case .reveal: return "Left Click"
        case .flag: return "Right Click"
        case .newGame: return "New Game"
        }
    }

    var detail: String {
        switch self {
        case .reveal: return "Reveal the tile under the cursor, or chord a number"
        case .flag: return "Flag or unflag the tile under the cursor"
        case .newGame: return "Start a new game"
        }
    }

    var defaultKey: String {
        switch self {
        case .reveal: return "x"
        case .flag: return "z"
        case .newGame: return "r"
        }
    }
}

/// Reads and writes the user's keyboard bindings.
@MainActor
enum KeyBindings {

    /// The key currently bound to an action
    static func key(for action: KeyAction) -> String {
        Defaults[.Keys.bindings][action.rawValue] ?? action.defaultKey
    }

    /// The action bound to a key event, if any. Events with Command or Control held are left
    /// alone so menu shortcuts keep working.
    static func action(for event: NSEvent) -> KeyAction? {
        if !event.modifierFlags.intersection([.command, .control]).isEmpty { return nil }
        guard let key = normalizedKey(from: event) else { return nil }
        return KeyAction.allCases.first { self.key(for: $0) == key }
    }

    /// Binds a key to an action. If another action already used that key, the two swap keys.
    static func set(_ key: String, for action: KeyAction) {
        var bindings = Defaults[.Keys.bindings]
        let previous = self.key(for: action)
        if let other = KeyAction.allCases.first(where: { $0 != action && self.key(for: $0) == key }) {
            bindings[other.rawValue] = previous
        }
        bindings[action.rawValue] = key
        Defaults[.Keys.bindings] = bindings
    }

    static func resetToDefaults() {
        Defaults[.Keys.bindings] = [:]
    }

    /// The key an event represents, lowercased, or nil for keys that can't be bound.
    static func normalizedKey(from event: NSEvent) -> String? {
        guard let chars = event.charactersIgnoringModifiers?.lowercased(), chars.count == 1
        else { return nil }
        // Escape is reserved for cancelling a key capture.
        if event.keyCode == 53 { return nil }
        return chars
    }

    /// A readable name for a bound key, e.g. "X", "Space", "←"
    static func displayName(for key: String) -> String {
        guard let scalar = key.unicodeScalars.first else { return key }
        switch Int(scalar.value) {
        case 0x20: return "Space"
        case 0x0D, 0x03: return "Return"
        case 0x09: return "Tab"
        case 0x7F: return "Delete"
        case NSUpArrowFunctionKey: return "↑"
        case NSDownArrowFunctionKey: return "↓"
        case NSLeftArrowFunctionKey: return "←"
        case NSRightArrowFunctionKey: return "→"
        default:
            if (NSF1FunctionKey...NSF35FunctionKey).contains(Int(scalar.value)) {
                return "F\(Int(scalar.value) - NSF1FunctionKey + 1)"
            }
            return key.uppercased()
        }
    }
}
