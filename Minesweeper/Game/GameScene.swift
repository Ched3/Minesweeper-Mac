//
//  GameScene.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/3/22.
//

import Defaults
import GameplayKit
import SpriteKit

enum GameState {
    case Unstarted
    case InProgress
    case Won
    case Lost
}

class GameScene: SKScene {

    /// Height (in unscaled points) of the footer compartment below the board that holds the
    /// Hint / Continue buttons. Shared with the window sizing in `ViewController`, the board's
    /// vertical offset in `Board`, and the footer divider in `Borders` so the layout stays in
    /// sync. Sized to fit the 11pt divider plus the 26pt button with a little padding.
    static let footerHeight: CGFloat = 44

    var gameState: GameState = .Unstarted

    var board: Board
    var borders: Borders
    var gameTimer: GameTimer
    var mineCounter: MineCounter
    var mainButton: MainButton
    var hintButton: GameButton!
    var continueButton: GameButton!
    var replayButton: GameButton!
    var stopReplayButton: GameButton!
    var statsButton: GameButton!

    /// All footer buttons, in the order they appear left to right
    var footerButtons: [GameButton] {
        [hintButton, continueButton, replayButton, stopReplayButton, statsButton]
    }

    var rows, cols, mines: Int
    var scale: CGFloat

    let isThemePreview: Bool
    let gameMode: GameMode

    var currentTile: String? = nil
    var isChord = false
    /// Tile being held down via the keyboard reveal key, for press/raise animation.
    var keyPressTile: String? = nil
    var lastSnapshot: BoardSnapshot?
    var hintOverlay: HintOverlay!
    var hintActive = false

    /// Every move of the current game, for the end-of-game stats and replays
    var recording = GameRecording()
    /// What the end-of-game panel shows for the last finished game
    var lastSummary: GameSummary?
    /// Why the last game was lost, with tiles to highlight on the board
    var lastReview: LossReview?
    var gameOverPanel: GameOverPanel?

    /// Whether a replay is playing. Board input is ignored while it is.
    var isReplaying = false
    /// Moves of the playing replay that have not been shown yet
    var replayQueue: [GameAction] = []

    init(
        size: CGSize, scale: CGFloat, rows: Int, cols: Int, mines: Int, minesLayout: [(Int, Int)]?,
        isThemePreview: Bool = false, gameMode: GameMode = .standard
    ) {
        self.rows = rows
        self.cols = cols
        self.mines = mines
        self.scale = scale
        self.isThemePreview = isThemePreview
        self.gameMode = gameMode

        borders = Borders(sceneSize: size, scale: scale, includesFooter: !isThemePreview)
        board = Board(
            scale: scale, rows: rows, cols: cols, mines: mines, minesLayout: minesLayout,
            isThemePreview: isThemePreview, gameMode: gameMode)
        mainButton = MainButton(sceneSize: size, scale: scale)
        gameTimer = GameTimer(sceneSize: size, scale: scale)
        mineCounter = MineCounter(sceneSize: size, scale: scale, mines: mines)

        super.init(size: size)

        hintOverlay = HintOverlay(board: board)
        hintButton = GameButton(
            title: "", name: "Hint Button", sceneSize: size, scale: scale,
            iconSymbol: "lightbulb.fill")
        continueButton = GameButton(
            title: "Continue", name: "Continue Button", sceneSize: size, scale: scale,
            iconSymbol: "play.fill")
        continueButton.isHiddenButton = true
        replayButton = GameButton(
            title: "", name: "Replay Button", sceneSize: size, scale: scale, iconSymbol: "film")
        stopReplayButton = GameButton(
            title: "", name: "Stop Replay Button", sceneSize: size, scale: scale,
            iconSymbol: "forward.end.fill")
        statsButton = GameButton(
            title: "", name: "Stats Button", sceneSize: size, scale: scale,
            iconSymbol: "chart.bar.fill")
        replayButton.isHiddenButton = true
        stopReplayButton.isHiddenButton = true
        statsButton.isHiddenButton = true

        NotificationCenter.default.addObserver(
            self, selector: #selector(self.restartGame(_:)), name: .restartGame, object: nil)
    }

    /// Called when the scene is presented by a view
    /// - Parameter view: The view that is presenting this scene
    override func didMove(to view: SKView) {
        self.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        addNodes()
    }

    /// Creates the game board, number displays, and borders with the current theme. Adds all to this game scene
    func addNodes() {
        self.addChild(borders)
        self.addChild(mainButton)
        self.addChild(mineCounter)
        self.addChild(gameTimer)
        if !isThemePreview {
            footerButtons.forEach { self.addChild($0) }
            updateButtonsForGameState()
            layoutFooterButtons()
        }
        self.addChild(board.node)

        if isThemePreview {
            // Add a transparent blocker to prevent user interaction in the themes settings window
            let blocker = SKSpriteNode(color: .clear, size: self.size)
            blocker.position = .zero
            blocker.zPosition = 1000
            self.addChild(blocker)

            mineCounter.mines = 7
            gameTimer.elapsedTime = 42
        }
    }

    /// Force update all game textures. Called when a theme is changed
    /// - Parameter theme: The theme to update to
    func updateTextures(to theme: Theme = ThemeManager.shared.current) {
        borders.updateTextures(to: theme)
        mainButton.updateTextures(to: theme)
        board.updateTextures(to: theme)
        gameTimer.updateTextures(to: theme)
        mineCounter.updateTextures(to: theme)
        if !isThemePreview {
            footerButtons.forEach { $0.updateTextures(to: theme) }
        }
    }

    /// Lays out the visible footer buttons side by side, centered in the footer
    func layoutFooterButtons() {
        guard !isThemePreview else { return }
        let visible = footerButtons.filter { !$0.isHiddenButton }
        guard let first = visible.first else { return }
        let spacing = 6 * scale
        let width = first.frame.width
        let total = CGFloat(visible.count) * width + CGFloat(visible.count - 1) * spacing
        for (i, button) in visible.enumerated() {
            let centerX = -total / 2 + width / 2 + CGFloat(i) * (width + spacing)
            button.layoutInFooter(centerX: centerX)
        }
    }

    /// Force update the size of all nodes. Called when the scale setting is changed, or the Zoom button is pressed
    /// - Parameters:
    ///   - size: The new scene size to adapt to
    ///   - scale: The new scaling for each node
    func updateScale(size: CGSize, scale: CGFloat) {
        self.scale = scale

        borders.updateScale(sceneSize: size, scale: scale)
        mainButton.updateScale(sceneSize: size, scale: scale)
        board.updateScale(scale: scale)
        gameTimer.updateScale(sceneSize: size, scale: scale)
        mineCounter.updateScale(sceneSize: size, scale: scale)
        if !isThemePreview {
            footerButtons.forEach { $0.updateScale(sceneSize: size, scale: scale) }
            layoutFooterButtons()
        }
        clearHint()
        if gameOverPanel != nil {
            showGameOverPanel(animated: false)
        }
    }

    func clearHint() {
        hintActive = false
        hintOverlay.clear()
    }

    func showHint() {
        clearHint()
        let grid = board.exportSolverGrid()
        let result = HintSolver.solve(
            grid: grid,
            rows: rows,
            cols: cols,
            totalMines: mines,
            flagCount: board.flagCount()
        )
        switch result {
        case .deterministic(let safe, let mineTiles):
            hintOverlay.showDeterministic(safe: safe, mines: mineTiles)
        case .probabilities(let probs):
            hintOverlay.showProbabilities(probs)
        }
        hintActive = true
    }

    func continueGame() {
        guard let snapshot = lastSnapshot, !isReplaying else { return }
        dismissGameOverPanel()
        removeAction(forKey: "showGameOverPanel")
        lastReview = nil
        lastSummary = nil
        // Continuing undoes the losing move, so drop it from the recording.
        if let last = recording.actions.last, last.kind == .reveal || last.kind == .chord {
            recording.actions.removeLast()
        }
        recording.continues += 1
        board.restoreSnapshot(snapshot)
        mineCounter.mines = snapshot.mineCounter
        mineCounter.set(value: snapshot.mineCounter)
        gameState = .InProgress
        mainButton.set(state: .Happy)
        gameTimer.resume(from: snapshot.elapsedTime)
        lastSnapshot = nil
        updateButtonsForGameState()
    }

    func updateButtonsForGameState() {
        guard !isThemePreview else { return }
        let finished = gameState == .Won || gameState == .Lost
        hintButton.isHiddenButton = finished
        continueButton.isHiddenButton = gameState != .Lost || lastSnapshot == nil || isReplaying
        replayButton.isHiddenButton = !finished || isReplaying || recording.actions.isEmpty
        stopReplayButton.isHiddenButton = !isReplaying
        statsButton.isHiddenButton = !finished || isReplaying || lastSummary == nil
        layoutFooterButtons()
    }

    /// Seconds since the current game started (0 before the first reveal)
    func currentGameTime() -> TimeInterval {
        guard gameState == .InProgress, let start = gameTimer.startTime else { return 0 }
        return Date().timeIntervalSince(start)
    }

    /// Reveals (or chords) a tile as the player, records the move, and ends the game if the
    /// move won or lost it.
    func playerReveal(r: Int, c: Int, chord: Bool) {
        if gameState == .Unstarted {
            gameTimer.start()
            gameState = .InProgress
        }
        let time = currentGameTime()

        let snapshot = board.captureSnapshot(
            elapsedTime: gameTimer.elapsedTime,
            mineCounter: mineCounter.mines
        )
        let hitMine = board.revealAt(r: r, c: c, isChord: chord)

        // In no-guessing mode a first click can fail to generate a board; that click did nothing.
        if board.canSave {
            recording.actions.append(
                GameAction(time: time, kind: chord ? .chord : .reveal, r: r, c: c))
        }

        if hitMine {
            lastSnapshot = snapshot
            finishGame(won: false)
        } else if board.revealedTiles == rows * cols - mines {
            finishGame(won: true)
        }
    }

    /// Cycles a covered tile through flagged / question / covered as the player, and records it.
    func playerToggleMark(r: Int, c: Int) {
        guard let tile = board.tileAt(r: r, c: c) else { return }

        let newState: Tile.State
        switch tile.state {
        case .Flagged:
            newState = Defaults[.General.questions] ? .Question : .Covered
            mineCounter.increment()
        case .Covered:
            newState = .Flagged
            mineCounter.decrement()
        case .Question:
            newState = .Covered
        case .Uncovered:
            return
        }
        board.setAt(r: r, c: c, state: newState)
        tile.clearHintOverlay()

        recording.actions.append(
            GameAction(time: currentGameTime(), kind: .mark(newState), r: r, c: c))

        NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Effective": 0])
        NotificationCenter.default.post(name: .updateStat, object: nil, userInfo: ["Right": 0])
    }

    /// Handle game ending logic for the board, main button, and stats
    /// - Parameter won: Whether the player won the game
    func finishGame(won: Bool) {
        NotificationCenter.default.post(name: .revealStats, object: nil)

        recording.won = won
        recording.finalTime = currentGameTime()
        recording.minesLayout = board.minesLayout
        gameTimer.stop()

        var isNewBest = false
        if won {
            gameState = .Won
            board.flagMines()
            mineCounter.set(value: 0)
            mainButton.set(state: .Cool)
            lastSnapshot = nil
            lastReview = nil
            clearHint()

            isNewBest = updateBestTimes()
            Confetti.burst(in: self, scale: scale)
        } else {
            gameState = .Lost
            board.lostGame()
            mainButton.set(state: .Dead)
            clearHint()

            if let snapshot = lastSnapshot, let move = recording.actions.last {
                lastReview = LossReview.analyze(
                    before: snapshot, losingMove: move, rows: rows, cols: cols, totalMines: mines)
            } else {
                lastReview = nil
            }
            showLossReviewHighlights()
        }

        lastSummary = makeSummary(isNewBest: isNewBest)
        updateButtonsForGameState()

        // Give the board (and confetti) a moment before covering it with the stats card.
        run(
            .sequence([
                .wait(forDuration: won ? 0.8 : 0.6),
                .run { [weak self] in self?.showGameOverPanel(animated: true) },
            ]), withKey: "showGameOverPanel")
    }

    /// Highlights the tiles the loss review points at (safe tiles, or the safest guesses)
    func showLossReviewHighlights() {
        guard let review = lastReview else { return }
        for coord in review.highlights {
            guard let tile = board.tileAt(r: coord.r, c: coord.c), tile.state != .Uncovered
            else { continue }
            tile.showHintOverlay(kind: .safe, scale: scale)
        }
    }

    /// Builds the end-of-game stats from the recording and board
    private func makeSummary(isNewBest: Bool) -> GameSummary {
        let time = recording.finalTime
        let total3BV = board.calculate3BV()
        let solved3BV = recording.won ? total3BV : board.solved3BV()
        let clicks = recording.totalClicks

        var rows: [GameOverPanel.Row] = [
            .init(label: "Time", value: String(format: "%.2fs", time) + (isNewBest ? "  ★ Best" : "")),
            .init(label: "3BV", value: recording.won ? "\(total3BV)" : "\(solved3BV) / \(total3BV)"),
            .init(
                label: "3BV/s",
                value: time > 0 ? String(format: "%.2f", Double(solved3BV) / time) : "–"),
            .init(
                label: "Clicks",
                value:
                    "\(clicks)  (L \(recording.leftClicks) · R \(recording.rightClicks) · C \(recording.chordClicks))"),
            .init(
                label: "Efficiency",
                value: clicks > 0 ? "\(Int((Double(solved3BV) / Double(clicks) * 100).rounded()))%" : "–"),
        ]
        if recording.continues > 0 {
            rows.append(.init(label: "Continues", value: "\(recording.continues)"))
        }

        return GameSummary(
            title: recording.won ? "You Win!" : "Game Over",
            rows: rows,
            note: recording.won ? nil : lastReview?.message)
    }

    /// Shows the stats card for the last finished game over the board
    func showGameOverPanel(animated: Bool) {
        guard let summary = lastSummary else { return }
        dismissGameOverPanel()

        let boardWidth = CGFloat(cols) * 16 * scale
        let width = min(max(boardWidth - 8 * scale, 136 * scale), 190 * scale)

        var panel: GameOverPanel!
        let build = {
            panel = GameOverPanel(
                title: summary.title, rows: summary.rows, note: summary.note, width: width,
                scale: self.scale)
        }
        if let appearance = view?.effectiveAppearance {
            appearance.performAsCurrentDrawingAppearance(build)
        } else {
            build()
        }
        panel.position = CGPoint(x: 0, y: board.centerY)
        if !animated {
            panel.removeAllActions()
            panel.setScale(1)
            panel.alpha = 1
        }
        addChild(panel)
        gameOverPanel = panel
    }

    func dismissGameOverPanel() {
        gameOverPanel?.removeFromParent()
        gameOverPanel = nil
    }

    /// Update the list of best game times across all difficulties
    /// - Returns: Whether this time is the new best for the difficulty
    @discardableResult
    private func updateBestTimes() -> Bool {
        let offset: Int
        switch Defaults[.Game.difficulty] {
        case "Beginner":
            offset = 0
        case "Intermediate":
            offset = 2
        case "Hard":
            offset = 5
        default:
            return false
        }

        if gameTimer.elapsedTime < Defaults[.BestTimes.bestTimes][offset]
            || Defaults[.BestTimes.bestTimes][offset] == -1
        {
            Defaults[.BestTimes.bestTimes][offset + 2] = Defaults[.BestTimes.bestTimes][offset + 1]
            Defaults[.BestTimes.bestTimes][offset + 1] = Defaults[.BestTimes.bestTimes][offset]
            Defaults[.BestTimes.bestTimes][offset] = gameTimer.elapsedTime
            return true
        } else if gameTimer.elapsedTime < Defaults[.BestTimes.bestTimes][offset + 1]
            || Defaults[.BestTimes.bestTimes][offset + 1] == -1
        {
            Defaults[.BestTimes.bestTimes][offset + 2] = Defaults[.BestTimes.bestTimes][offset + 1]
            Defaults[.BestTimes.bestTimes][offset + 1] = gameTimer.elapsedTime
        } else if gameTimer.elapsedTime < Defaults[.BestTimes.bestTimes][offset + 2]
            || Defaults[.BestTimes.bestTimes][offset + 2] == -1
        {
            Defaults[.BestTimes.bestTimes][offset + 2] = gameTimer.elapsedTime
        }
        return false
    }

    /// Handles game reset logic for the board, stats, and number displays
    /// - Parameter restart: Whether the previous board is being replayed
    func newGame(restart: Bool = false) {
        cancelReplay()
        removeAction(forKey: "showGameOverPanel")
        dismissGameOverPanel()
        Confetti.clear(in: self)
        recording = GameRecording()
        lastSummary = nil
        lastReview = nil

        gameState = .Unstarted
        lastSnapshot = nil
        clearHint()
        NotificationCenter.default.post(name: .resetStats, object: nil)

        board.reset(restart: restart)
        gameTimer.reset()
        mineCounter.reset(mines: mines)
        mainButton.set(state: .Happy)
        updateButtonsForGameState()
    }

    /// Called when the previous board should be replayed
    @objc func restartGame(_: Notification) {
        newGame(restart: true)
    }

    /// Required method
    override func update(_ currentTime: TimeInterval) {
        // Called before each frame is rendered
    }

    /// Required method
    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}

/// What the end-of-game panel shows
struct GameSummary {
    let title: String
    let rows: [GameOverPanel.Row]
    let note: String?
}
