//
//  ViewController.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 4/3/22.
//

import Cocoa
import Defaults
import GameplayKit
import SpriteKit

class ViewController: NSViewController {

    @IBOutlet var skView: SKView!

    var difficulty = Defaults[.Game.difficulty]
    let scale = Defaults[.General.scale]

    var minesLayout: [(Int, Int)]?
    var rows, cols, mines: Int!

    var difficulties = [
        "Beginner": [8, 8, 10],
        "Intermediate": [16, 16, 40],
        "Hard": [16, 30, 99],
        "Custom": [8, 8, 10],
    ]

    var noGuessDifficulties = [
        "No Guess Beginner": [8, 8, 10],
        "No Guess Intermediate": [16, 16, 40],
        "No Guess Hard": [16, 30, 99],
    ]

    var gameMode: GameMode {
        difficulty.hasPrefix("No Guess ") ? .noGuessing : .standard
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        NotificationCenter.default.addObserver(
            self, selector: #selector(self.setSubtitle(_:)), name: .setSubtitle, object: nil)
        NotificationCenter.default.addObserver(
            self, selector: #selector(self.setScale(_:)), name: .setScale, object: nil)

        if let view = self.skView {
            ThemeManager.shared.setCurrent(with: Defaults[.Themes.theme])

            if difficulty == "Custom" || difficulty == "Loaded Custom" {
                rows = Defaults[.Game.customDifficulty][0]
                cols = Defaults[.Game.customDifficulty][1]
                mines = Defaults[.Game.customDifficulty][2]
            } else if let noGuessDimensions = noGuessDifficulties[difficulty] {
                rows = noGuessDimensions[0]
                cols = noGuessDimensions[1]
                mines = noGuessDimensions[2]
            } else if let dimensions = difficulties[difficulty] {
                rows = dimensions[0]
                cols = dimensions[1]
                mines = dimensions[2]
            } else {
                difficulty = "Beginner"
                Defaults[.Game.difficulty] = difficulty
                rows = difficulties[difficulty]![0]
                cols = difficulties[difficulty]![1]
                mines = difficulties[difficulty]![2]
            }

            // Consider changing fullSizeContentView in the future
            let frameWidth = scale * CGFloat(24 + cols * 16)
            let frameHeight = scale * (CGFloat(67 + rows * 16) + GameScene.footerHeight)
            view.setFrameSize(NSSize(width: frameWidth, height: frameHeight))

            let scene = GameScene(
                size: self.skView.frame.size, scale: scale, rows: rows, cols: cols, mines: mines,
                minesLayout: minesLayout, gameMode: gameMode)
            view.presentScene(scene)

            // view.showsFPS = true
            // view.showsNodeCount = true
        }
    }

    override func viewDidAppear() {
        if Defaults[.General.toolbarDifficulty] {
            view.window!.subtitle = difficulty
        }

        // Ensure window level matches the persisted preference when the view appears
        if Defaults[.General.keepOnTop] {
            view.window?.level = .floating
        } else {
            view.window?.level = .normal
        }

        view.window?.makeFirstResponder(skView)
    }

    @objc func setSubtitle(_: Notification) {
        if Defaults[.General.toolbarDifficulty] {
            view.window!.subtitle = difficulty
        } else {
            view.window!.subtitle = ""
        }
    }

    @objc func setScale(_: Notification) {
        let scale = Defaults[.General.scale]

        let newWidth = scale * CGFloat(24 + cols * 16)
        let newHeight = scale * (CGFloat(67 + rows * 16) + GameScene.footerHeight)
        let newSize = NSSize(width: newWidth, height: newHeight)
        view.setFrameSize(newSize)
        skView.setFrameSize(newSize)

        if let scene = getScene() {
            scene.size = newSize
            scene.updateScale(size: newSize, scale: scale)
        }
    }

    func getScene() -> GameScene? {
        return skView.scene as? GameScene
    }

    func getBoard() -> Board? {
        return (skView.scene as? GameScene)?.board
    }
}
