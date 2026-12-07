//
//  Confetti.swift
//  Minesweeper
//

import AppKit
import SpriteKit

/// A one-shot confetti shower that rains down over the whole scene. Shown when a game is won.
@MainActor
enum Confetti {

    static let nodeName = "confetti"

    private static let colors: [NSColor] = [
        .systemRed, .systemOrange, .systemYellow, .systemGreen, .systemBlue, .systemPurple,
        .systemPink,
    ]

    /// A small white rectangle; each emitter tints it with its own color.
    private static let texture: SKTexture = {
        let image = NSImage(size: NSSize(width: 6, height: 4), flipped: false) { rect in
            NSColor.white.setFill()
            rect.fill()
            return true
        }
        return SKTexture(image: image)
    }()

    /// Adds a burst of confetti that falls from the top edge of the scene, then removes itself.
    static func burst(in scene: SKScene, scale: CGFloat) {
        clear(in: scene)

        let width = scene.size.width
        let top = scene.size.height / 2

        for color in colors {
            let emitter = SKEmitterNode()
            emitter.name = nodeName
            emitter.particleTexture = texture
            emitter.zPosition = 900

            // Emit a fixed number of pieces spread across the full width of the window.
            emitter.position = CGPoint(x: 0, y: top + 4 * scale)
            emitter.particlePositionRange = CGVector(dx: width, dy: 0)
            emitter.particleBirthRate = 90
            emitter.numParticlesToEmit = Int(max(18, width / (6 * scale)))

            emitter.particleLifetime = 4
            emitter.particleLifetimeRange = 1.5

            // Fall downwards with some sideways scatter and gravity.
            emitter.emissionAngle = -.pi / 2
            emitter.emissionAngleRange = .pi / 2.5
            emitter.particleSpeed = 45 * scale
            emitter.particleSpeedRange = 40 * scale
            emitter.yAcceleration = -55 * scale

            // Tumbling pieces of varying size.
            emitter.particleScale = 0.9 * scale
            emitter.particleScaleRange = 0.5 * scale
            emitter.particleRotation = 0
            emitter.particleRotationRange = .pi * 2
            emitter.particleRotationSpeed = 5

            emitter.particleColor = color
            emitter.particleColorBlendFactor = 1
            emitter.particleAlphaSpeed = -0.2

            scene.addChild(emitter)
            emitter.run(.sequence([.wait(forDuration: 7), .removeFromParent()]))
        }
    }

    /// Removes any confetti still on screen.
    static func clear(in scene: SKScene) {
        for node in scene.children where node.name == nodeName {
            node.removeFromParent()
        }
    }
}
