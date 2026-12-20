// 设置窗口：从菜单栏输入法菜单的“海峰五笔设置…”打开。外观、输入、五笔（含 86、98 方案）、词库（含三档词库）四页，
// 与 Windows 版的选项一致。
// 每项改动立即写入设置，正在使用的输入法马上按新设置工作。

import Cocoa

final class SettingsWindowController: NSWindowController {
    static let shared = SettingsWindowController()

    // 外观
    private let orientation = NSPopUpButton(frame: .zero, pullsDown: false)
    private let fontFamily = NSPopUpButton(frame: .zero, pullsDown: false)
    private let fontSize = NSPopUpButton(frame: .zero, pullsDown: false)
    private let pageSize = NSPopUpButton(frame: .zero, pullsDown: false)
    private let theme = NSPopUpButton(frame: .zero, pullsDown: false)
    // 输入
    private let switchKey = NSPopUpButton(frame: .zero, pullsDown: false)
    private let switchCode = NSPopUpButton(frame: .zero, pullsDown: false)
    private let enterKey = NSPopUpButton(frame: .zero, pullsDown: false)
    private let halfWidthPunctuation = NSButton(checkboxWithTitle: "使用半角标点符号", target: nil, action: nil)
    private let semicolonQuote = NSButton(checkboxWithTitle: "用分号、引号选第二、三个候选", target: nil, action: nil)
    // 五笔
    private let scheme = NSPopUpButton(frame: .zero, pullsDown: false)
    private let autoCommit = NSButton(checkboxWithTitle: "四码唯一时自动上屏", target: nil, action: nil)
    private let topCommit = NSButton(checkboxWithTitle: "打第五码时把首选顶上屏", target: nil, action: nil)
    private let emptyClear = NSButton(checkboxWithTitle: "四码空码时自动清除", target: nil, action: nil)
    private let emptyBeep = NSButton(checkboxWithTitle: "四码空码时提示音", target: nil, action: nil)
    private let codeHints = NSButton(checkboxWithTitle: "逐码提示", target: nil, action: nil)
    private let wildcardZ = NSButton(checkboxWithTitle: "Z 键万能查询", target: nil, action: nil)
    private let charset = NSPopUpButton(frame: .zero, pullsDown: false)
    // 词库
    private let lexicon = NSPopUpButton(frame: .zero, pullsDown: false)
    private let adjustFrequency = NSButton(checkboxWithTitle: "调整词频：常用的候选自动往前排（一码、二码简码不变）", target: nil, action: nil)
    private let clearFrequency = NSButton(title: "清除调频记录", target: nil, action: nil)
    private let associations = NSButton(checkboxWithTitle: "联想词语：上屏后列出以它开头的常用词", target: nil, action: nil)
    private let customPhrases = NSButton(checkboxWithTitle: "使用自定义短语", target: nil, action: nil)
    private let editPhrases = NSButton(title: "编辑自定义短语…", target: nil, action: nil)

    private var families: [String] = []

    private init() {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 400),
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

    private func label(_ text: String) -> NSTextField {
        NSTextField(labelWithString: text)
    }

    private func note(_ text: String) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.textColor = .secondaryLabelColor
        field.font = NSFont.systemFont(ofSize: NSFont.smallSystemFontSize)
        field.preferredMaxLayoutWidth = 420
        return field
    }

    private func indented(_ view: NSView) -> NSView {
        let box = NSStackView(views: [view])
        box.edgeInsets = NSEdgeInsets(top: 0, left: 20, bottom: 0, right: 0)
        return box
    }

    private func grid(_ rows: [[NSView]]) -> NSGridView {
        let grid = NSGridView(views: rows)
        grid.rowSpacing = 10
        grid.columnSpacing = 8
        grid.column(at: 0).xPlacement = .trailing
        return grid
    }

    private func page(_ views: [NSView]) -> NSView {
        let stack = NSStackView(views: views)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        let container = NSView()
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(lessThanOrEqualTo: container.trailingAnchor, constant: -24),
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: container.bottomAnchor, constant: -16),
        ])
        return container
    }

    private func buildContent() {
        orientation.addItems(withTitles: ["水平", "垂直"])
        families = NSFontManager.shared.availableFontFamilies.sorted {
            $0.localizedStandardCompare($1) == .orderedAscending
        }
        fontFamily.addItem(withTitle: "系统字体")
        for family in families {
            fontFamily.addItem(withTitle: NSFontManager.shared.localizedName(forFamily: family, face: nil))
        }
        fontSize.addItems(withTitles: Settings.fontSizes.map(String.init))
        pageSize.addItems(withTitles: Settings.pageSizes.map(String.init))
        theme.addItems(withTitles: ["跟随系统", "浅色", "深色"])
        switchKey.addItems(withTitles: ["单按 Shift", "单按 Control", "不用"])
        switchCode.addItems(withTitles: ["作为英文字母上屏", "清除"])
        enterKey.addItems(withTitles: ["上屏所打的编码字母", "清除编码"])
        charset.addItems(withTitles: ["全部汉字（十万多字）", "GBK 汉字（两万多字）", "通用规范汉字（8105 字）"])
        scheme.addItems(withTitles: ["86 版", "98 版"])
        lexicon.addItems(withTitles: ["无词库（只出单字）", "小词库（1.8 万词）", "中词库（7.2 万词）", "大词库（17 万词）"])

        let controls: [NSControl] = [orientation, fontFamily, fontSize, pageSize, theme, switchKey, switchCode, enterKey,
                                     halfWidthPunctuation, semicolonQuote, autoCommit, topCommit, emptyClear, emptyBeep,
                                     codeHints, wildcardZ, charset, adjustFrequency, associations, customPhrases, scheme, lexicon]
        for control in controls {
            control.target = self
            control.action = #selector(changed(_:))
        }
        clearFrequency.target = self
        clearFrequency.action = #selector(clearFrequencyRecords(_:))
        clearFrequency.bezelStyle = .rounded
        editPhrases.target = self
        editPhrases.action = #selector(openPhrases(_:))
        editPhrases.bezelStyle = .rounded

        let appearancePage = page([
            grid([
                [label("排列方向："), orientation],
                [label("字体："), fontFamily],
                [label("字号："), fontSize],
                [label("每页候选个数："), pageSize],
                [label("深浅色："), theme],
            ]),
            note("所选字体里没有的字，系统会自动换用别的字体显示。生僻字显示成方框时，可以装一种收字多的字体（例如收有扩展区汉字的宋体、明体），再在这里选用。"),
        ])

        let inputPage = page([
            grid([
                [label("中英文切换键："), switchKey],
                [label("切换时已打的编码："), switchCode],
                [label("回车键："), enterKey],
            ]),
            halfWidthPunctuation,
            semicolonQuote,
            note("要用 Caps Lock 切换中英文，可在“\(inputSourcesSettingsPath)”里打开。"),
        ])

        let wubiPage = page([
            grid([[label("五笔方案："), scheme]]),
            autoCommit,
            topCommit,
            emptyClear,
            emptyBeep,
            codeHints,
            indented(note("打一至三码时，接着列出再打一码能出的字词，并用小字标出还差的那一码。")),
            wildcardZ,
            indented(note("不会拆的码用 z 代替，列出所有可能的字词，并用小字标出完整编码。")),
            grid([[label("字符集："), charset]]),
            indented(note("只限制汉字，标点和符号不受影响。")),
        ])

        let frequencyRow = NSStackView(views: [adjustFrequency])
        let phrasesRow = NSStackView(views: [customPhrases, editPhrases])
        phrasesRow.spacing = 12
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let footer = note("海峰五笔 \(appVersion)　码表与程序以 BSD 三条款许可发布")
        let lexiconPage = page([
            grid([[label("词库："), lexicon]]),
            indented(note("四档依次完全包含：中词库即原来的中档词库，小词库收常用词，大词库再加十万词。")),
            frequencyRow,
            indented(clearFrequency),
            associations,
            indented(note("按数字键或空格选用；按 Esc 或接着打字就收起。")),
            phrasesRow,
            indented(note("给常用的字词、地址等定个编码，排在候选最前面；保存后马上生效。")),
            footer,
        ])

        let tabs = NSTabView()
        for (title, view) in [("外观", appearancePage), ("输入", inputPage), ("五笔", wubiPage), ("词库", lexiconPage)] {
            let item = NSTabViewItem(identifier: title)
            item.label = title
            item.view = view
            tabs.addTabViewItem(item)
        }
        tabs.translatesAutoresizingMaskIntoConstraints = false
        guard let content = window?.contentView else { return }
        content.addSubview(tabs)
        NSLayoutConstraint.activate([
            tabs.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 16),
            tabs.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -16),
            tabs.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            tabs.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
        ])
    }

    // MARK: 读写设置

    private func load() {
        let s = Settings.shared
        scheme.selectItem(at: s.scheme == "98" ? 1 : 0)
        lexicon.selectItem(at: Lexicon.menuOrder.firstIndex(of: s.lexicon) ?? 2)
        orientation.selectItem(at: s.orientation == .vertical ? 1 : 0)
        if let i = families.firstIndex(of: s.fontName) { fontFamily.selectItem(at: i + 1) } else { fontFamily.selectItem(at: 0) }
        fontSize.selectItem(at: Settings.fontSizes.firstIndex(of: s.fontSize) ?? 0)
        pageSize.selectItem(at: Settings.pageSizes.firstIndex(of: s.pageSize) ?? 0)
        theme.selectItem(at: [CandidateTheme.system, .light, .dark].firstIndex(of: s.theme) ?? 0)
        switchKey.selectItem(at: [SwitchKey.shift, .control, .none].firstIndex(of: s.switchKey) ?? 0)
        switchCode.selectItem(at: s.switchCommitsCode ? 0 : 1)
        enterKey.selectItem(at: s.enterClears ? 1 : 0)
        halfWidthPunctuation.state = s.halfWidthPunctuation ? .on : .off
        semicolonQuote.state = s.semicolonQuoteSelect ? .on : .off
        autoCommit.state = s.autoCommitUniqueFourth ? .on : .off
        topCommit.state = s.topCommitFifth ? .on : .off
        emptyClear.state = s.emptyAutoClear ? .on : .off
        emptyBeep.state = s.emptyBeep ? .on : .off
        codeHints.state = s.codeHints ? .on : .off
        wildcardZ.state = s.wildcardZ ? .on : .off
        charset.selectItem(at: [Charset.all, .gbk, .tghz].firstIndex(of: s.charset) ?? 0)
        adjustFrequency.state = s.adjustFrequency ? .on : .off
        associations.state = s.associations ? .on : .off
        customPhrases.state = s.customPhrases ? .on : .off
    }

    /// 只写入用户动过的那一项；没动过的项继续跟随默认值，以后默认值调整时自然生效。
    @objc private func changed(_ sender: Any?) {
        let s = Settings.shared
        guard let control = sender as? NSControl else { return }
        switch control {
        case scheme: s.scheme = scheme.indexOfSelectedItem == 1 ? "98" : "86"
        case lexicon: s.lexicon = Lexicon.menuOrder[min(max(0, lexicon.indexOfSelectedItem), Lexicon.menuOrder.count - 1)]
        case orientation: s.orientation = orientation.indexOfSelectedItem == 1 ? .vertical : .horizontal
        case fontFamily:
            let i = fontFamily.indexOfSelectedItem
            s.fontName = i > 0 && i - 1 < families.count ? families[i - 1] : ""
        case fontSize: s.fontSize = Settings.fontSizes[max(0, fontSize.indexOfSelectedItem)]
        case pageSize: s.pageSize = Settings.pageSizes[max(0, pageSize.indexOfSelectedItem)]
        case theme: s.theme = [CandidateTheme.system, .light, .dark][max(0, theme.indexOfSelectedItem)]
        case switchKey: s.switchKey = [SwitchKey.shift, .control, .none][max(0, switchKey.indexOfSelectedItem)]
        case switchCode: s.switchCommitsCode = switchCode.indexOfSelectedItem == 0
        case enterKey: s.enterClears = enterKey.indexOfSelectedItem == 1
        case halfWidthPunctuation: s.halfWidthPunctuation = halfWidthPunctuation.state == .on
        case semicolonQuote: s.semicolonQuoteSelect = semicolonQuote.state == .on
        case autoCommit: s.autoCommitUniqueFourth = autoCommit.state == .on
        case topCommit: s.topCommitFifth = topCommit.state == .on
        case emptyClear: s.emptyAutoClear = emptyClear.state == .on
        case emptyBeep: s.emptyBeep = emptyBeep.state == .on
        case codeHints: s.codeHints = codeHints.state == .on
        case wildcardZ: s.wildcardZ = wildcardZ.state == .on
        case charset: s.charset = [Charset.all, .gbk, .tghz][max(0, charset.indexOfSelectedItem)]
        case adjustFrequency: s.adjustFrequency = adjustFrequency.state == .on
        case associations: s.associations = associations.state == .on
        case customPhrases: s.customPhrases = customPhrases.state == .on
        default: break
        }
    }

    @objc private func openPhrases(_ sender: Any?) {
        CustomPhrases.shared.open()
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
