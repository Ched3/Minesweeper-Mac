//
//  GameButton.swift
//  Minesweeper
//

import AppKit
import SpriteKit

class GameButton: SKSpriteNode {

    private let label: SKLabelNode
    private var iconNode: SKSpriteNode?
    private let baseSize: CGSize
    private var sceneSize: CGSize
    private var buttonScale: CGFloat

    var isHiddenButton: Bool = false {
        didSet {
            self.isHidden = isHiddenButton
        }
    }

    init(title: String, name: String, sceneSize: CGSize, scale: CGFloat, iconSymbol: String? = nil) {
        self.sceneSize = sceneSize
        self.buttonScale = scale

        let theme = ThemeManager.shared.current
        let buttonSize = theme.mainButton.happy.size()
        self.baseSize = buttonSize

        label = SKLabelNode(text: title)
        label.fontName = "Helvetica-Bold"
        label.fontSize = title.count > 4 ? 5 : 7
        label.fontColor = .black
        label.verticalAlignmentMode = .center
        label.horizontalAlignmentMode = .center
        label.zPosition = 1
        label.isHidden = title.isEmpty

        super.init(texture: theme.tiles.covered, color: .clear, size: buttonSize)

        self.name = name
        self.anchorPoint = CGPoint(x: 0, y: 1)
        self.zPosition = 5
        self.setScale(scale)

        // Prefer an SF Symbol icon when provided; otherwise fall back to the text label.
        if let iconSymbol, let texture = GameButton.iconTexture(named: iconSymbol) {
            let icon = SKSpriteNode(texture: texture)
            let targetHeight = baseSize.height * 0.5
            let aspect = texture.size().width / max(texture.size().height, 1)
            icon.size = CGSize(width: targetHeight * aspect, height: targetHeight)
            icon.position = CGPoint(x: baseSize.width / 2, y: -baseSize.height / 2)
            icon.zPosition = 1
            addChild(icon)
            iconNode = icon
        } else if !title.isEmpty {
            addChild(label)
            centerLabel()
        }
    }

    /// Renders an SF Symbol into a black texture for use as a button icon.
    private static func iconTexture(named symbolName: String) -> SKTexture? {
        guard
            let symbol = NSImage(
                systemSymbolName: symbolName, accessibilityDescription: nil)
        else { return nil }

        let config = NSImage.SymbolConfiguration(pointSize: 32, weight: .bold)
        let configured = symbol.withSymbolConfiguration(config) ?? symbol

        // Paint the (template) symbol solid black on a transparent background.
        let rendered = NSImage(size: configured.size)
        rendered.lockFocus()
        NSColor.black.set()
        let rect = NSRect(origin: .zero, size: configured.size)
        configured.draw(in: rect)
        rect.fill(using: .sourceAtop)
        rendered.unlockFocus()

        return SKTexture(image: rendered)
    }

    required init?(coder aDecoder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setPressed(_ pressed: Bool) {
        let theme = ThemeManager.shared.current
        texture = pressed ? theme.tiles.pressed : theme.tiles.covered
    }

    func updateTextures(to theme: Theme) {
        texture = theme.tiles.covered
    }

    func updateScale(sceneSize: CGSize, scale: CGFloat) {
        self.sceneSize = sceneSize
        self.buttonScale = scale
        self.setScale(scale)
        if !label.isHidden {
            label.fontSize = (label.text?.count ?? 0) > 4 ? 5 * scale / 1.5 : 7 * scale / 1.5
            centerLabel()
        }
    }

    /// Centers the button horizontally and vertically in the footer compartment, which spans
    /// from the footer divider (just below the board) down to the bottom border.
    /// - Parameter centerX: Horizontal center of the button in scene coordinates
    func layoutInFooter(centerX: CGFloat = 0) {
        let theme = ThemeManager.shared.current
        let minY = -sceneSize.height / 2
        let dividerHeight = theme.borders.borderMiddle.size().height * buttonScale
        let bottomBorderHeight = theme.borders.borderBottom.size().height * buttonScale

        // Clear area between the bottom of the footer divider and the top of the bottom border.
        let clearTop = minY + (12 + GameScene.footerHeight) * buttonScale - dividerHeight
        let clearBottom = minY + bottomBorderHeight
        let centerY = (clearTop + clearBottom) / 2

        // `frame` is the button's actual rendered rect (size with scale already applied), so
        // use it directly to center the button rather than re-applying the scale to `size`.
        let buttonWidth = frame.width
        let buttonHeight = frame.height
        position = CGPoint(
            x: centerX - buttonWidth / 2,
            y: centerY + buttonHeight / 2
        )
    }

    private func centerLabel() {
        label.position = CGPoint(x: baseSize.width / 2, y: -baseSize.height / 2)
    }
}
