//
//  GameOverPanel.swift
//  Minesweeper
//

import AppKit
import SpriteKit

/// A card shown over the board when a game ends, summarizing the game's stats.
/// Clicking anywhere on it dismisses it.
@MainActor
final class GameOverPanel: SKNode {

    static let nodeName = "Game Over Panel"

    struct Row {
        let label: String
        let value: String
    }

    /// - Parameters:
    ///   - title: Heading, e.g. "You Win!"
    ///   - rows: Label/value pairs
    ///   - note: Optional paragraph under the stats (used for the loss review)
    ///   - width: Width of the card in scene points
    ///   - scale: The game's current scale
    init(title: String, rows: [Row], note: String?, width: CGFloat, scale: CGFloat) {
        super.init()
        name = GameOverPanel.nodeName
        zPosition = 950

        let fontSize = 7.5 * scale
        let padding = 8 * scale
        let lineHeight = fontSize * 1.45
        let innerWidth = width - padding * 2

        var items: [(node: SKLabelNode, height: CGFloat)] = []

        let titleLabel = makeLabel(title, size: fontSize * 1.4, bold: true, color: .labelColor)
        titleLabel.horizontalAlignmentMode = .center
        items.append((titleLabel, fontSize * 2))

        var rowLabels: [(SKLabelNode, SKLabelNode)] = []
        for row in rows {
            let key = makeLabel(row.label, size: fontSize, bold: false, color: .secondaryLabelColor)
            key.horizontalAlignmentMode = .left
            let value = makeLabel(row.value, size: fontSize, bold: true, color: .labelColor)
            value.horizontalAlignmentMode = .right
            rowLabels.append((key, value))
        }

        var noteLabel: SKLabelNode?
        if let note {
            let label = makeLabel(note, size: fontSize * 0.95, bold: false, color: .labelColor)
            label.horizontalAlignmentMode = .center
            label.numberOfLines = 0
            label.lineBreakMode = .byWordWrapping
            label.preferredMaxLayoutWidth = innerWidth
            noteLabel = label
        }

        let footer = makeLabel(
            "Click to close", size: fontSize * 0.8, bold: false, color: .tertiaryLabelColor)
        footer.horizontalAlignmentMode = .center

        // Measure total height, then lay out from the top down.
        let noteHeight = noteLabel.map { $0.frame.height + fontSize } ?? 0
        let height =
            padding * 2 + fontSize * 2 + CGFloat(rows.count) * lineHeight + noteHeight
            + fontSize * 1.6

        let background = SKShapeNode(
            rect: CGRect(x: -width / 2, y: -height / 2, width: width, height: height),
            cornerRadius: 6 * scale)
        background.fillColor = (NSColor.windowBackgroundColor.usingColorSpace(.sRGB) ?? .white)
            .withAlphaComponent(0.95)
        background.strokeColor = NSColor.separatorColor.usingColorSpace(.sRGB) ?? .gray
        background.lineWidth = 1
        background.name = GameOverPanel.nodeName
        addChild(background)

        var y = height / 2 - padding

        titleLabel.verticalAlignmentMode = .top
        titleLabel.position = CGPoint(x: 0, y: y)
        addChild(titleLabel)
        y -= fontSize * 2

        for (key, value) in rowLabels {
            key.verticalAlignmentMode = .top
            value.verticalAlignmentMode = .top
            key.position = CGPoint(x: -innerWidth / 2, y: y)
            value.position = CGPoint(x: innerWidth / 2, y: y)
            addChild(key)
            addChild(value)
            y -= lineHeight
        }

        if let noteLabel {
            y -= fontSize * 0.5
            noteLabel.verticalAlignmentMode = .top
            noteLabel.position = CGPoint(x: 0, y: y)
            addChild(noteLabel)
            y -= noteLabel.frame.height + fontSize * 0.5
        }

        footer.verticalAlignmentMode = .bottom
        footer.position = CGPoint(x: 0, y: -height / 2 + padding * 0.75)
        addChild(footer)

        // Pop in.
        setScale(0.85)
        alpha = 0
        run(.group([.fadeIn(withDuration: 0.15), .scale(to: 1, duration: 0.15)]))
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func makeLabel(_ text: String, size: CGFloat, bold: Bool, color: NSColor)
        -> SKLabelNode
    {
        let label = SKLabelNode(text: text)
        label.fontName = bold ? "Helvetica-Bold" : "Helvetica"
        label.fontSize = size
        label.fontColor = color.usingColorSpace(.sRGB) ?? color
        label.name = GameOverPanel.nodeName
        return label
    }
}
