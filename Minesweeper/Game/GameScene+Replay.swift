//
//  GameScene+Replay.swift
//  Minesweeper
//

import AppKit
import SpriteKit

/// Plays back the last finished game move by move on the same board.
extension GameScene {

    private static let replayActionKey = "replay"

    /// Starts replaying the last finished game from an empty board
    func startReplay() {
        guard gameState == .Won || gameState == .Lost, !isReplaying,
            !recording.actions.isEmpty
        else { return }

        removeAction(forKey: "showGameOverPanel")
        dismissGameOverPanel()
        Confetti.clear(in: self)
        clearHint()

        isReplaying = true
        replayQueue = recording.actions

        // Rebuild the same board, all covered
        board.minesLayout = recording.minesLayout
        board.reset(restart: true)
        NotificationCenter.default.post(name: .resetStats, object: nil)
        mineCounter.reset(mines: mines)
        mainButton.set(state: .Happy)
        gameTimer.stop()
        gameTimer.set(value: 0)
        updateButtonsForGameState()

        // Play at 1.5x speed, keeping very fast moves visible and skipping long pauses.
        var steps: [SKAction] = [.wait(forDuration: 0.4)]
        var previousTime: TimeInterval = 0
        for action in recording.actions {
            let gap = min(max((action.time - previousTime) / 1.5, 0.12), 0.9)
            previousTime = action.time
            steps.append(.wait(forDuration: gap))
            steps.append(.run { [weak self] in self?.playNextReplayMove() })
        }
        steps.append(.wait(forDuration: 0.3))
        steps.append(.run { [weak self] in self?.finishReplay() })

        run(.sequence(steps), withKey: GameScene.replayActionKey)
    }

    /// Skips to the end of the replay
    func skipReplay() {
        guard isReplaying else { return }
        removeAction(forKey: GameScene.replayActionKey)
        while !replayQueue.isEmpty {
            playNextReplayMove(animated: false)
        }
        finishReplay()
    }

    /// Stops the replay without restoring the end state. Used when starting a new game.
    func cancelReplay() {
        removeAction(forKey: GameScene.replayActionKey)
        isReplaying = false
        replayQueue = []
    }

    private func playNextReplayMove(animated: Bool = true) {
        guard !replayQueue.isEmpty else { return }
        let move = replayQueue.removeFirst()
        guard let tile = board.tileAt(r: move.r, c: move.c) else { return }

        switch move.kind {
        case .reveal, .chord:
            if board.revealAt(r: move.r, c: move.c, isChord: move.kind == .chord) {
                board.lostGame()
                mainButton.set(state: .Dead)
            }
        case .mark(let state):
            if tile.state == .Flagged { mineCounter.increment() }
            if state == .Flagged { mineCounter.decrement() }
            board.setAt(r: move.r, c: move.c, state: state)
        }

        gameTimer.set(value: Int(move.time))
        if animated {
            flash(tile: tile)
        }
    }

    private func finishReplay() {
        removeAction(forKey: GameScene.replayActionKey)
        isReplaying = false
        replayQueue = []

        if recording.won {
            board.flagMines()
            mineCounter.set(value: 0)
            mainButton.set(state: .Cool)
        } else {
            board.lostGame()
            mainButton.set(state: .Dead)
            showLossReviewHighlights()
        }
        gameTimer.set(value: Int(recording.finalTime))
        NotificationCenter.default.post(name: .revealStats, object: nil)
        updateButtonsForGameState()
    }

    /// Briefly outlines a tile so the viewer can follow where each move happened
    private func flash(tile: Tile) {
        let size = tile.node.size
        let outline = SKShapeNode(rectOf: CGSize(width: size.width - 2, height: size.height - 2))
        outline.strokeColor = .systemYellow
        outline.lineWidth = max(1.5, scale)
        outline.fillColor = NSColor.systemYellow.withAlphaComponent(0.25)
        outline.position = CGPoint(x: size.width / 2, y: -size.height / 2)
        outline.zPosition = 20
        tile.node.addChild(outline)
        outline.run(.sequence([.fadeOut(withDuration: 0.5), .removeFromParent()]))
    }
}
