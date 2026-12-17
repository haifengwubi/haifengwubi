// 候选窗：光标下方一行，显示已打的编码和本页候选。

import Cocoa

final class CandidatePanel {
    private let panel: NSPanel
    private let label = NSTextField(labelWithString: "")
    private var token = 0

    private let wordFont = NSFont.systemFont(ofSize: 17)
    private let indexFont = NSFont.systemFont(ofSize: 13)

    init() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 120, height: 32),
                        styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: true)
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]

        let background = NSVisualEffectView()
        background.material = .popover
        background.blendingMode = .behindWindow
        background.state = .active
        background.wantsLayer = true
        background.layer?.cornerRadius = 8
        background.layer?.masksToBounds = true

        label.isBordered = false
        label.drawsBackground = false
        label.isEditable = false
        label.isSelectable = false
        background.addSubview(label)
        panel.contentView = background
    }

    /// 显示编码和本页候选。首个候选是空格上屏的那一个，用强调色标出。
    func show(code: String, items: [String], page: Int, pages: Int, at caret: NSRect) {
        let text = NSMutableAttributedString(string: code, attributes: [
            .font: wordFont, .foregroundColor: NSColor.secondaryLabelColor,
        ])
        for (index, word) in items.enumerated() {
            text.append(NSAttributedString(string: "   \(index + 1) ", attributes: [
                .font: indexFont, .foregroundColor: NSColor.tertiaryLabelColor,
            ]))
            text.append(NSAttributedString(string: word, attributes: [
                .font: wordFont,
                .foregroundColor: index == 0 ? NSColor.controlAccentColor : NSColor.labelColor,
            ]))
        }
        if pages > 1 {
            text.append(NSAttributedString(string: "   \(page + 1)/\(pages)", attributes: [
                .font: indexFont, .foregroundColor: NSColor.tertiaryLabelColor,
            ]))
        }
        token += 1
        place(text, at: caret)
    }

    /// 短暂提示（如中英切换），一秒后自动消失。
    func flash(_ message: String, at caret: NSRect) {
        token += 1
        let current = token
        place(NSAttributedString(string: message, attributes: [
            .font: wordFont, .foregroundColor: NSColor.labelColor,
        ]), at: caret)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self = self, self.token == current else { return }
            self.panel.orderOut(nil)
        }
    }

    func hide() {
        token += 1
        panel.orderOut(nil)
    }

    private func place(_ text: NSAttributedString, at caret: NSRect) {
        label.attributedStringValue = text
        label.sizeToFit()
        let padX: CGFloat = 12, padY: CGFloat = 6
        let size = NSSize(width: ceil(label.frame.width) + padX * 2,
                          height: ceil(label.frame.height) + padY * 2)
        label.setFrameOrigin(NSPoint(x: padX, y: padY))

        // 有的程序报不出光标位置，退而用鼠标位置。
        var anchor = caret
        if anchor == .zero {
            let mouse = NSEvent.mouseLocation
            anchor = NSRect(x: mouse.x, y: mouse.y, width: 0, height: 0)
        }
        var origin = NSPoint(x: anchor.minX, y: anchor.minY - size.height - 6)
        let screen = NSScreen.screens.first { $0.frame.contains(anchor.origin) } ?? NSScreen.main
        if let frame = screen?.visibleFrame {
            if origin.y < frame.minY { origin.y = anchor.maxY + 6 }
            if origin.x + size.width > frame.maxX { origin.x = frame.maxX - size.width }
            if origin.x < frame.minX { origin.x = frame.minX }
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        panel.orderFrontRegardless()
    }
}
