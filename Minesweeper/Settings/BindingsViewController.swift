//
//  BindingsViewController.swift
//  Minesweeper
//
//  Created by Cameron Goddard on 6/19/22.
//

import Cocoa

/// Settings pane for rebinding the keyboard shortcuts used while playing.
/// Click a key button, then press the new key (Escape cancels).
class BindingsViewController: NSViewController {

    private var keyButtons: [KeyAction: NSButton] = [:]
    private var capturingAction: KeyAction?
    private var keyMonitor: Any?

    override func viewDidLoad() {
        super.viewDidLoad()
        self.preferredContentSize = NSMakeSize(self.view.frame.size.width, self.view.frame.size.height)
        buildInterface()
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        self.view.window?.title = "Key Bindings"
        refreshButtons()
    }

    override func viewWillDisappear() {
        super.viewWillDisappear()
        stopCapturing()
    }

    private func buildInterface() {
        // Replace the storyboard placeholder ("Coming soon!")
        view.subviews.forEach { $0.removeFromSuperview() }

        let grid = NSGridView()
        grid.translatesAutoresizingMaskIntoConstraints = false
        grid.rowSpacing = 14
        grid.columnSpacing = 20

        for action in KeyAction.allCases {
            let title = NSTextField(labelWithString: action.title)
            title.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .medium)
            let detail = NSTextField(labelWithString: action.detail)
            detail.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            detail.textColor = .secondaryLabelColor

            let labels = NSStackView(views: [title, detail])
            labels.orientation = .vertical
            labels.alignment = .leading
            labels.spacing = 2

            let button = NSButton(
                title: "", target: self, action: #selector(keyButtonClicked(_:)))
            button.bezelStyle = .rounded
            button.identifier = NSUserInterfaceItemIdentifier(action.rawValue)
            button.widthAnchor.constraint(equalToConstant: 110).isActive = true
            keyButtons[action] = button

            grid.addRow(with: [labels, button])
        }
        grid.column(at: 1).xPlacement = .trailing
        for i in 0..<grid.numberOfRows {
            grid.row(at: i).yPlacement = .center
        }

        let hint = NSTextField(
            labelWithString: "Keys act on the tile under the mouse cursor. Press Esc to cancel.")
        hint.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        hint.textColor = .secondaryLabelColor
        hint.translatesAutoresizingMaskIntoConstraints = false

        let reset = NSButton(
            title: "Restore Defaults", target: self, action: #selector(resetClicked(_:)))
        reset.bezelStyle = .rounded
        reset.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(grid)
        view.addSubview(hint)
        view.addSubview(reset)

        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: view.topAnchor, constant: 30),
            grid.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 30),
            grid.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -30),

            hint.topAnchor.constraint(equalTo: grid.bottomAnchor, constant: 20),
            hint.leadingAnchor.constraint(equalTo: grid.leadingAnchor),

            reset.trailingAnchor.constraint(equalTo: grid.trailingAnchor),
            reset.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -20),
        ])

        refreshButtons()
    }

    private func refreshButtons() {
        for (action, button) in keyButtons {
            if action == capturingAction {
                button.title = "Press a key…"
            } else {
                button.title = KeyBindings.displayName(for: KeyBindings.key(for: action))
            }
        }
    }

    @objc private func keyButtonClicked(_ sender: NSButton) {
        guard let raw = sender.identifier?.rawValue, let action = KeyAction(rawValue: raw)
        else { return }
        startCapturing(action)
    }

    @objc private func resetClicked(_: NSButton) {
        stopCapturing()
        KeyBindings.resetToDefaults()
        refreshButtons()
    }

    private func startCapturing(_ action: KeyAction) {
        stopCapturing()
        capturingAction = action
        refreshButtons()

        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let action = self.capturingAction else { return event }
            // Escape cancels; other keys become the new binding.
            if event.keyCode != 53, let key = KeyBindings.normalizedKey(from: event),
                event.modifierFlags.intersection([.command, .control]).isEmpty
            {
                KeyBindings.set(key, for: action)
            } else if event.keyCode != 53 {
                NSSound.beep()
                return nil
            }
            self.stopCapturing()
            return nil
        }
    }

    private func stopCapturing() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
        }
        keyMonitor = nil
        capturingAction = nil
        refreshButtons()
    }
}
