//
//  GameScene+Input.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 6/13/22.
//

import Defaults
import GameplayKit
import SpriteKit

extension GameScene {

    override func mouseDown(with event: NSEvent) {
        let clickedNode = self.nodes(at: event.location(in: scene!))
        guard !clickedNode.isEmpty else { return }

        if let buttonName = buttonName(from: clickedNode) {
            footerButton(named: buttonName)?.setPressed(true)
            return
        }

        if let name = tileName(from: clickedNode) ?? clickedNode[0].name {
            if name == "Main Button" {
                mainButton.set(state: .HappyPressed)
            } else if isTileName(name) {
                if isReplaying { return }
                if gameState == .Won || gameState == .Lost { return }
                mainButton.set(state: .Cautious)

                currentTile = name

                let coords = convertLocation(name: name)
                let tile = board.tileAt(r: coords[0], c: coords[1])!

                if tile.state == .Covered || tile.state == .Question {
                    tile.pressed()
                } else if tile.state == .Uncovered && tile.isNumber() {
                    isChord = true
                    board.adjacentPressAt(r: tile.r, c: tile.c)
                }
                if isMiddleClick() || event.modifierFlags.contains(.command) {
                    // TODO: Decrement right clicks by 1
                    isChord = true
                    board.adjacentPressAt(r: tile.r, c: tile.c)
                }
            }
        }
    }

    override func mouseUp(with event: NSEvent) {
        let clickedNode = self.nodes(at: event.location(in: scene!))

        footerButtons.forEach { $0.setPressed(false) }

        if !clickedNode.isEmpty, let buttonName = buttonName(from: clickedNode) {
            switch buttonName {
            case GameOverPanel.nodeName:
                dismissGameOverPanel()
            case "Hint Button":
                if gameState == .Unstarted || gameState == .InProgress {
                    showHint()
                }
            case "Continue Button":
                if gameState == .Lost {
                    continueGame()
                }
            case "Replay Button":
                startReplay()
            case "Stop Replay Button":
                skipReplay()
            case "Stats Button":
                showGameOverPanel(animated: true)
            default:
                break
            }
            return
        }

        if clickedNode.isEmpty {
            mainButton.set(state: .Happy)
            if isChord {
                // Raise tiles if we were chording and released outside a tile
                if let tileName = currentTile {
                    let coords = convertLocation(name: tileName)
                    board.adjacentRaiseAt(r: coords[0], c: coords[1])
                }
                isChord = false
            }
            return
        }

        if let name = tileName(from: clickedNode) ?? clickedNode[0].name {
            if name == "Main Button" {
                mainButton.set(state: .Happy)
                newGame()
            } else if isTileName(name) {
                if gameState == .Won || gameState == .Lost || isReplaying { return }

                clearHintIfActive()

                mainButton.set(state: .Happy)
                let coords = convertLocation(name: name)
                let tile = board.tileAt(r: coords[0], c: coords[1])!

                if tile.state == .Flagged && !isChord {
                    isChord = false
                    return
                }

                playerReveal(r: coords[0], c: coords[1], chord: isChord)
                isChord = false
            }
        }
    }

    override func keyDown(with event: NSEvent) {
        if isReplaying && KeyBindings.action(for: event) != .newGame {
            super.keyDown(with: event)
            return
        }
        switch KeyBindings.action(for: event) {
        case .newGame:
            if event.isARepeat { return }
            mainButton.set(state: .Happy)
            newGame()
        case .reveal:
            // Left click: press the tile (and its neighbors, if chording) under the
            // cursor to show the highlight. The actual reveal happens on keyUp.
            if event.isARepeat { return }
            if let name = tileNameUnderCursor() {
                keyPressTile(named: name)
            }
        case .flag:
            // Right click: flag the tile under the cursor
            if event.isARepeat { return }
            if let name = tileNameUnderCursor() {
                keyFlagTile(named: name)
            }
        default:
            super.keyDown(with: event)
        }
    }

    override func keyUp(with event: NSEvent) {
        switch KeyBindings.action(for: event) {
        case .reveal:
            // Left click release: reveal (or chord) the tile that was pressed.
            if let name = keyPressTile {
                keyPressTile = nil
                keyRevealTile(named: name)
            }
        default:
            super.keyUp(with: event)
        }
    }

    /// Presses the given tile (or its neighbors, when it is an uncovered number) to show
    /// the click highlight, mirroring a left-mouse-down. Records the tile for keyUp.
    private func keyPressTile(named name: String) {
        guard isTileName(name) else { return }
        if gameState == .Won || gameState == .Lost || isReplaying { return }

        let coords = convertLocation(name: name)
        let tile = board.tileAt(r: coords[0], c: coords[1])!

        keyPressTile = name
        mainButton.set(state: .Cautious)

        if tile.state == .Covered || tile.state == .Question {
            tile.pressed()
        } else if tile.state == .Uncovered && tile.isNumber() {
            board.adjacentPressAt(r: tile.r, c: tile.c)
        }
    }

    /// Returns the name of the tile currently under the mouse cursor, or nil if the cursor
    /// isn't over a tile. Used to map keyboard input onto the hovered tile.
    private func tileNameUnderCursor() -> String? {
        guard let view = self.view, let window = view.window else { return nil }
        let windowPoint = window.mouseLocationOutsideOfEventStream
        let viewPoint = view.convert(windowPoint, from: nil)
        let scenePoint = convertPoint(fromView: viewPoint)
        let nodesAtPoint = self.nodes(at: scenePoint)
        return tileName(from: nodesAtPoint) ?? nodesAtPoint.first?.name
    }

    /// Reveals (or chords) the given tile, mirroring a left-click release.
    private func keyRevealTile(named name: String) {
        guard isTileName(name) else { return }
        if gameState == .Won || gameState == .Lost { return }

        clearHintIfActive()

        let coords = convertLocation(name: name)
        let tile = board.tileAt(r: coords[0], c: coords[1])!

        let isChordAction = tile.state == .Uncovered && tile.isNumber()
        if tile.state == .Flagged && !isChordAction { return }

        mainButton.set(state: .Happy)
        playerReveal(r: coords[0], c: coords[1], chord: isChordAction)
    }

    /// Toggles the flag/question state of the given tile, mirroring a right-click.
    private func keyFlagTile(named name: String) {
        guard isTileName(name) else { return }
        if gameState == .Won || gameState == .Lost || isReplaying { return }

        let coords = convertLocation(name: name)
        playerToggleMark(r: coords[0], c: coords[1])
    }

    override func rightMouseDown(with event: NSEvent) {
        if gameState == .Won || gameState == .Lost || isReplaying { return }
        let clickedNode = self.nodes(at: event.location(in: scene!))
        guard !clickedNode.isEmpty else { return }

        if buttonName(from: clickedNode) != nil { return }

        if let name = tileName(from: clickedNode) ?? clickedNode[0].name {
            if name == "Main Button" { return }
            guard isTileName(name) else { return }

            let coords = convertLocation(name: name)
            let tile = board.tileAt(r: coords[0], c: coords[1])!

            if isMiddleClick() {
                isChord = true
                board.adjacentPressAt(r: tile.r, c: tile.c)
                return
            }

            playerToggleMark(r: coords[0], c: coords[1])
        }
    }

    override func rightMouseUp(with event: NSEvent) {
        // If we were chording, we need to perform the chord action
        if isChord {
            let clickedNode = self.nodes(at: event.location(in: scene!))

            // If still over a tile, perform the chord
            if let name = tileName(from: clickedNode) ?? clickedNode.first?.name,
                isTileName(name)
            {
                if gameState == .Won || gameState == .Lost || isReplaying {
                    isChord = false
                    return
                }

                clearHintIfActive()

                let coords = convertLocation(name: name)
                playerReveal(r: coords[0], c: coords[1], chord: true)
            } else if let tileName = currentTile {
                // If not over a tile, use the last known tile position
                let coords = convertLocation(name: tileName)
                board.adjacentRaiseAt(r: coords[0], c: coords[1])
            }

            isChord = false
            mainButton.set(state: .Happy)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        let clickedNode = self.nodes(at: event.location(in: scene!))

        if let name = tileName(from: clickedNode) ?? clickedNode.first?.name {
            if name == "Main Button" { return }
            if gameState == .Won || gameState == .Lost || isReplaying { return }
            guard isTileName(name) else { return }

            if currentTile == name {
                let coords = convertLocation(name: name)
                let tile = board.tileAt(r: coords[0], c: coords[1])

                if tile?.state == .Covered || tile?.state == .Question {
                    tile?.pressed()
                }
                if isChord {
                    board.adjacentPressAt(r: tile!.r, c: tile!.c)
                }
            } else if let currentTile {
                let coords = convertLocation(name: currentTile)
                let tile = board.tileAt(r: coords[0], c: coords[1])

                if isChord, let dragName = tileName(from: clickedNode) ?? clickedNode.first?.name,
                    isTileName(dragName)
                {
                    let dragCoords = convertLocation(name: dragName)
                    board.adjacentRaiseAt(
                        r: tile!.r, c: tile!.c, diffR: dragCoords[0], diffC: dragCoords[1])
                } else {
                    tile?.raised()
                }
                self.currentTile = name
            }
        }
    }

    /// Names of nodes that act as buttons (footer buttons and the game-over card)
    private static let clickableNames: Set<String> = [
        "Hint Button", "Continue Button", "Replay Button", "Stop Replay Button", "Stats Button",
        GameOverPanel.nodeName,
    ]

    private func footerButton(named name: String) -> GameButton? {
        footerButtons.first { $0.name == name && !$0.isHiddenButton }
    }

    private func clearHintIfActive() {
        if hintActive {
            clearHint()
        }
    }

    private func buttonName(from nodes: [SKNode]) -> String? {
        for node in nodes {
            var current: SKNode? = node
            while let n = current {
                if let name = n.name, GameScene.clickableNames.contains(name), !n.isHidden {
                    return name
                }
                current = n.parent
            }
        }
        return nil
    }

    private func tileName(from nodes: [SKNode]) -> String? {
        for node in nodes {
            var current: SKNode? = node
            while let n = current {
                if let name = n.name, isTileName(name) {
                    return name
                }
                current = n.parent
            }
        }
        return nil
    }

    private func isTileName(_ name: String) -> Bool {
        let parts = name.split(separator: ",")
        guard parts.count == 2 else { return false }
        return parts[0].allSatisfy(\.isNumber) && parts[1].allSatisfy(\.isNumber)
    }

    private func isMiddleClick() -> Bool {
        return (NSEvent.pressedMouseButtons & 0b11) == 0b11
    }

    private func convertLocation(name: String) -> [Int] {
        let coords = name.components(separatedBy: ",")
        let r = Int(String(coords[0]))!
        let c = Int(String(coords[1]))!
        return [r, c]
    }
}
