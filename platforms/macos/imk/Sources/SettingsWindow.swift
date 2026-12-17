// 设置窗口：从菜单栏输入法菜单的“海峰五笔设置…”打开，排版仿照系统五笔的选项面板。
// 每项改动立即写入设置，正在使用的输入法马上按新设置工作。

import Cocoa

final class SettingsWindowController: NSWindowController {
    static let shared = SettingsWindowController()

    private let orientation = NSPopUpButton(frame: .zero, pullsDown: false)
    private let fontSize = NSPopUpButton(frame: .zero, pullsDown: false)
    private let pageSize = NSPopUpButton(frame: .zero, pullsDown: false)
    private let adjustFrequency = NSButton(checkboxWithTitle: "调整词频（常用的候选自动往前排，一二码简码不变）", target: nil, action: nil)
    private let clearFrequency = NSButton(title: "清除调频记录", target: nil, action: nil)
    private let halfWidthPunctuation = NSButton(checkboxWithTitle: "使用半角标点符号", target: nil, action: nil)
    private let autoCommit = NSButton(checkboxWithTitle: "四码唯一时自动上屏", target: nil, action: nil)
    private let topCommit = NSButton(checkboxWithTitle: "打第五码时把首选顶上屏", target: nil, action: nil)
    private let shiftToggle = NSButton(checkboxWithTitle: "单按 Shift 切换中英文", target: nil, action: nil)

    private init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 420),
                              styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "海峰五笔设置"
        window.isReleasedWhenClosed = false
        super.init(window: window)
        buildContent()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func show() {
        load()
        NSApp.activate(ignoringOtherApps: true)
        window?.center()
        window?.makeKeyAndOrderFront(nil)
    }

    // MARK: 界面

    private func label(_ text: String, bold: Bool = false) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = bold ? NSFont.boldSystemFont(ofSize: NSFont.systemFontSize) : NSFont.systemFont(ofSize: NSFont.systemFontSize)
        return field
    }

    private func indented(_ view: NSView) -> NSView {
        let box = NSStackView(views: [view])
        box.edgeInsets = NSEdgeInsets(top: 0, left: 18, bottom: 0, right: 0)
        return box
    }

    private func buildContent() {
        orientation.addItems(withTitles: ["水平", "垂直"])
        fontSize.addItems(withTitles: Settings.fontSizes.map(String.init))
        pageSize.addItems(withTitles: Settings.pageSizes.map(String.init))

        for control in [orientation, fontSize, pageSize] as [NSControl] {
            control.target = self
            control.action = #selector(changed(_:))
        }
        for button in [adjustFrequency, halfWidthPunctuation, autoCommit, topCommit, shiftToggle] {
            button.target = self
            button.action = #selector(changed(_:))
        }
        clearFrequency.target = self
        clearFrequency.action = #selector(clearFrequencyRecords(_:))
        clearFrequency.bezelStyle = .rounded

        let grid = NSGridView(views: [
            [label("方向："), orientation],
            [label("字体大小："), fontSize],
            [label("每页候选个数："), pageSize],
        ])
        grid.rowSpacing = 10
        grid.columnSpacing = 8
        grid.column(at: 0).xPlacement = .trailing

        let frequencyRow = NSStackView(views: [adjustFrequency, clearFrequency])
        frequencyRow.spacing = 12

        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let footer = label("海峰五笔 \(appVersion)　码表与程序以 0BSD 许可发布")
        footer.textColor = .secondaryLabelColor
        footer.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)

        let stack = NSStackView(views: [
            label("候选字窗口：", bold: true),
            indented(grid),
            label("输入：", bold: true),
            indented(frequencyRow),
            indented(halfWidthPunctuation),
            indented(shiftToggle),
            label("五笔规则：", bold: true),
            indented(autoCommit),
            indented(topCommit),
            footer,
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.setCustomSpacing(20, after: stack.views[1])
        stack.setCustomSpacing(20, after: stack.views[5])
        stack.setCustomSpacing(24, after: stack.views[8])
        stack.translatesAutoresizingMaskIntoConstraints = false

        guard let content = window?.contentView else { return }
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 28),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: content.trailingAnchor, constant: -28),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 24),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor, constant: -20),
        ])
    }

    // MARK: 读写设置

    private func load() {
        let s = Settings.shared
        orientation.selectItem(at: s.orientation == .vertical ? 1 : 0)
        fontSize.selectItem(at: Settings.fontSizes.firstIndex(of: s.fontSize) ?? 0)
        pageSize.selectItem(at: Settings.pageSizes.firstIndex(of: s.pageSize) ?? 0)
        adjustFrequency.state = s.adjustFrequency ? .on : .off
        halfWidthPunctuation.state = s.halfWidthPunctuation ? .on : .off
        autoCommit.state = s.autoCommitUniqueFourth ? .on : .off
        topCommit.state = s.topCommitFifth ? .on : .off
        shiftToggle.state = s.shiftToggle ? .on : .off
    }

    /// 只写入用户动过的那一项；没动过的项继续跟随默认值，以后默认值调整时自然生效。
    @objc private func changed(_ sender: Any?) {
        let s = Settings.shared
        guard let control = sender as? NSControl else { return }
        switch control {
        case orientation: s.orientation = orientation.indexOfSelectedItem == 1 ? .vertical : .horizontal
        case fontSize: s.fontSize = Settings.fontSizes[max(0, fontSize.indexOfSelectedItem)]
        case pageSize: s.pageSize = Settings.pageSizes[max(0, pageSize.indexOfSelectedItem)]
        case adjustFrequency: s.adjustFrequency = adjustFrequency.state == .on
        case halfWidthPunctuation: s.halfWidthPunctuation = halfWidthPunctuation.state == .on
        case autoCommit: s.autoCommitUniqueFourth = autoCommit.state == .on
        case topCommit: s.topCommitFifth = topCommit.state == .on
        case shiftToggle: s.shiftToggle = shiftToggle.state == .on
        default: break
        }
    }

    @objc private func clearFrequencyRecords(_ sender: Any?) {
        let alert = NSAlert()
        alert.messageText = "清除调频记录？"
        alert.informativeText = "清除后，候选恢复码表原来的顺序。"
        alert.addButton(withTitle: "清除")
        alert.addButton(withTitle: "取消")
        if let window = window {
            alert.beginSheetModal(for: window) { response in
                if response == .alertFirstButtonReturn { UserFrequency.shared.reset() }
            }
        }
    }
}
