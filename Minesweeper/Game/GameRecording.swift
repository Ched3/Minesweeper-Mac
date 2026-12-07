//
//  GameRecording.swift
//  Minesweeper
//

import Foundation

/// A single player move, recorded so a finished game can be replayed and summarized.
struct GameAction {
    enum Kind: Equatable {
        /// Left click on a tile
        case reveal
        /// Chord on a revealed number
        case chord
        /// Right click; carries the state the tile was changed to
        case mark(Tile.State)
    }

    /// Seconds since the game started
    let time: TimeInterval
    let kind: Kind
    let r: Int
    let c: Int
}

/// Every move of one game, plus what is needed to rebuild its board.
struct GameRecording {
    var actions: [GameAction] = []
    var minesLayout: [(Int, Int)] = []
    var won = false
    var finalTime: TimeInterval = 0
    /// Number of times the player used Continue after hitting a mine
    var continues = 0

    var leftClicks: Int { actions.filter { $0.kind == .reveal }.count }
    var chordClicks: Int { actions.filter { $0.kind == .chord }.count }
    var rightClicks: Int {
        actions.filter {
            if case .mark = $0.kind { return true }
            return false
        }.count
    }
    var totalClicks: Int { actions.count }
}

/// Explains what went wrong on the click that lost a game.
struct LossReview {
    /// One or two sentences shown in the game-over panel
    let message: String
    /// Covered tiles worth highlighting on the lost board (provably safe, or the safest guesses)
    let highlights: Set<Coord>

    /// Analyzes the losing move against the board as it was just before that move.
    /// The player's flags are ignored, so the verdict only uses what the numbers showed.
    static func analyze(
        before snapshot: BoardSnapshot, losingMove move: GameAction, rows: Int, cols: Int,
        totalMines: Int
    ) -> LossReview {
        let clicked = Coord(r: move.r, c: move.c)

        if move.kind == .chord {
            var wrongFlags = 0
            for dr in -1...1 {
                for dc in -1...1 where dr != 0 || dc != 0 {
                    let r = move.r + dr
                    let c = move.c + dc
                    guard r >= 0, r < rows, c >= 0, c < cols else { continue }
                    let cell = snapshot.cells[r][c]
                    if cell.state == .Flagged && cell.value != .Mine { wrongFlags += 1 }
                }
            }
            let flags = wrongFlags == 1 ? "a misplaced flag" : "\(wrongFlags) misplaced flags"
            return LossReview(
                message: "You chorded next to \(flags). The crossed-out mines show where.",
                highlights: [])
        }

        if snapshot.revealedTiles == 0 {
            return LossReview(
                message: "Unlucky: the very first click was a mine. Nothing could have predicted it.",
                highlights: [])
        }

        let grid = snapshot.solverGrid(ignoringFlags: true)
        let (safe, mines) = HintSolver.deduce(grid: grid, rows: rows, cols: cols)

        if mines.contains(clicked) {
            return LossReview(
                message: "That tile was a provable mine: the numbers around it already said so.",
                highlights: safe)
        }

        if !safe.isEmpty {
            let tiles = safe.count == 1 ? "1 tile was" : "\(safe.count) tiles were"
            return LossReview(
                message:
                    "Not a forced guess: \(tiles) provably safe (highlighted in green).",
                highlights: safe)
        }

        let probabilities = HintSolver.probabilities(
            grid: grid, rows: rows, cols: cols, totalMines: totalMines, knownMines: mines)
        guard let chance = probabilities[clicked], let best = probabilities.values.min() else {
            return LossReview(message: "That one was a guess.", highlights: [])
        }

        let clickedPercent = Int((chance * 100).rounded())
        let bestPercent = Int((best * 100).rounded())
        if clickedPercent <= bestPercent + 1 {
            return LossReview(
                message:
                    "Forced guess, and you picked one of the safest tiles (\(clickedPercent)% risk). Just unlucky!",
                highlights: [])
        }

        let safest = Set(probabilities.filter { Int(($0.value * 100).rounded()) == bestPercent }.keys)
        return LossReview(
            message:
                "Forced guess, but your tile had a \(clickedPercent)% risk. The green tiles were only \(bestPercent)%.",
            highlights: safest)
    }
}

extension BoardSnapshot {
    /// Builds a solver grid from this snapshot.
    /// - Parameter ignoringFlags: Treat flagged tiles as plain covered tiles
    func solverGrid(ignoringFlags: Bool) -> [[SolverCell]] {
        cells.map { row in
            row.map { cell in
                let revealed = cell.state == .Uncovered
                return SolverCell(
                    isRevealed: revealed,
                    isFlagged: !ignoringFlags && cell.state == .Flagged,
                    revealedNumber: revealed ? cell.value.adjacentCount : nil)
            }
        }
    }
}

extension Tile.Value {
    /// The number shown on a revealed tile (0 for blanks and mines)
    var adjacentCount: Int {
        switch self {
        case .One: return 1
        case .Two: return 2
        case .Three: return 3
        case .Four: return 4
        case .Five: return 5
        case .Six: return 6
        case .Seven: return 7
        case .Eight: return 8
        default: return 0
        }
    }
}
