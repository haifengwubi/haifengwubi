// 输入控制：每个输入窗口（客户端）一个实例。各项规则可在“海峰五笔设置”里调整。
//
// 默认规则：
//   a–z          打编码；四码唯一时自动上屏；第五码把高亮的候选顶上屏
//   空格         上屏高亮的候选（默认是首选）；空码时清除
//   1–9          选本页第几个候选
//   ← →（水平）、↑ ↓（垂直）  移动高亮
//   - =、PageUp PageDown，以及水平时的 ↑ ↓、垂直时的 ← →   翻页
//   回车         上屏所打的编码字母
//   Esc          清除编码
//   单按 Shift   中英文切换
//   标点         中文标点；数字后的句号、逗号、冒号保持英文

import Carbon
import Cocoa
import InputMethodKit

@objc(HFInputController)
final class HFInputController: IMKInputController {
    private static let panel = CandidatePanel()
    private static let homepage = URL(string: "https://haifengwubi.github.io")!

    private var version = "86"
    private var code = ""
    private var items: [String] = []
    private var page = 0
    private var highlight = 0
    private var english = false
    private var shiftHeld = false
    private var shiftUsed = false
    private var afterDigit = false
    private var doubleQuoteOpen = false
    private var singleQuoteOpen = false

    private var settings: Settings { Settings.shared }
    private var pageSize: Int { settings.pageSize }

    private var pageCount: Int {
        max(1, (items.count + pageSize - 1) / pageSize)
    }

    private var pageItems: [String] {
        let start = min(page * pageSize, items.count)
        let end = min(start + pageSize, items.count)
        return Array(items[start..<end])
    }

    private var highlightedIndex: Int? {
        let index = page * pageSize + highlight
        return index < items.count ? index : nil
    }

    // MARK: 输入模式与生命周期

    private static func versionOfCurrentSource() -> String {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue() else { return "86" }
        return sourceID(source).hasSuffix(".98") ? "98" : "86"
    }

    override func activateServer(_ sender: Any!) {
        super.activateServer(sender)
        version = Self.versionOfCurrentSource()
        _ = CodeTables.table(version)
    }

    override func deactivateServer(_ sender: Any!) {
        if let client = sender as? IMKTextInput, !code.isEmpty { insert(code, client) }
        Self.panel.hide()
        super.deactivateServer(sender)
    }

    override func setValue(_ value: Any!, forTag tag: Int, client sender: Any!) {
        if tag == Int(kTextServiceInputModePropertyTag), let mode = value as? String {
            let selected = mode.hasSuffix(".98") ? "98" : "86"
            if selected != version {
                if let client = sender as? IMKTextInput { discard(client) }
                version = selected
                _ = CodeTables.table(version)
            }
        }
        super.setValue(value, forTag: tag, client: sender)
    }

    override func commitComposition(_ sender: Any!) {
        if let client = sender as? IMKTextInput, !code.isEmpty { insert(code, client) }
    }

    override func menu() -> NSMenu! {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "海峰五笔设置…", action: #selector(openSettings(_:)), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "打开主页", action: #selector(openHomepage(_:)), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let title = NSMenuItem(title: "海峰五笔 \(appVersion)", action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        return menu
    }

    override func showPreferences(_ sender: Any!) {
        SettingsWindowController.shared.show()
    }

    @objc func openSettings(_ sender: Any?) {
        SettingsWindowController.shared.show()
    }

    @objc func openHomepage(_ sender: Any?) {
        NSWorkspace.shared.open(Self.homepage)
    }

    // MARK: 按键

    override func recognizedEvents(_ sender: Any!) -> Int {
        Int(NSEvent.EventTypeMask([.keyDown, .flagsChanged]).rawValue)
    }

    override func handle(_ event: NSEvent!, client sender: Any!) -> Bool {
        guard let event = event, let client = sender as? IMKTextInput else { return false }
        if event.type == .flagsChanged {
            handleModifiers(event, client)
            return false
        }
        guard event.type == .keyDown else { return false }
        if shiftHeld { shiftUsed = true }

        // 带 Command、Control、Option 的组合键交给程序处理。
        if !event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
            if !code.isEmpty { commitHighlighted(client) }
            return false
        }
        if english { return false }

        let wasAfterDigit = afterDigit
        afterDigit = false
        let vertical = settings.orientation == .vertical

        switch event.keyCode {
        case 49: // 空格
            guard !code.isEmpty else { return false }
            commitHighlighted(client)
            return true
        case 36, 76: // 回车
            guard !code.isEmpty else { return false }
            insert(code, client)
            return true
        case 53: // Esc
            guard !code.isEmpty else { return false }
            discard(client)
            return true
        case 51: // 退格
            guard !code.isEmpty else { return false }
            code.removeLast()
            if code.isEmpty { discard(client) } else { lookUp(client) }
            return true
        case 123: // ←
            guard !code.isEmpty else { return false }
            if vertical { turnPage(-1, client) } else { moveHighlight(-1, client) }
            return true
        case 124: // →
            guard !code.isEmpty else { return false }
            if vertical { turnPage(1, client) } else { moveHighlight(1, client) }
            return true
        case 126: // ↑
            guard !code.isEmpty else { return false }
            if vertical { moveHighlight(-1, client) } else { turnPage(-1, client) }
            return true
        case 125: // ↓
            guard !code.isEmpty else { return false }
            if vertical { moveHighlight(1, client) } else { turnPage(1, client) }
            return true
        case 116: // PageUp
            guard !code.isEmpty else { return false }
            turnPage(-1, client)
            return true
        case 121: // PageDown
            guard !code.isEmpty else { return false }
            turnPage(1, client)
            return true
        default:
            break
        }

        guard let characters = event.characters, characters.unicodeScalars.count == 1,
              let scalar = characters.unicodeScalars.first, scalar.isASCII
        else {
            if !code.isEmpty { commitHighlighted(client) }
            return false
        }
        let ch = Character(scalar)

        if ("a"..."z").contains(ch) {
            typeLetter(ch, client)
            return true
        }
        if let digit = ch.wholeNumberValue {
            guard !code.isEmpty else {
                afterDigit = true
                return false
            }
            let index = page * pageSize + digit - 1
            if digit >= 1, digit <= pageSize, index < items.count { commitCandidate(at: index, client) }
            return true
        }
        if !code.isEmpty, ch == "-" || ch == "=" {
            turnPage(ch == "-" ? -1 : 1, client)
            return true
        }
        if !settings.halfWidthPunctuation, let mark = chinesePunctuation(ch, afterDigit: wasAfterDigit) {
            if !code.isEmpty { commitHighlighted(client) }
            insert(mark, client)
            return true
        }
        // 大写字母和其余符号原样交给程序；有未上屏的编码时先上屏高亮的候选。
        if !code.isEmpty { commitHighlighted(client) }
        return false
    }

    private func handleModifiers(_ event: NSEvent, _ client: IMKTextInput) {
        let flags = event.modifierFlags.intersection([.shift, .control, .option, .command])
        if flags == .shift {
            if !shiftHeld {
                shiftHeld = true
                shiftUsed = false
            }
        } else if flags.isEmpty {
            if shiftHeld && !shiftUsed && settings.shiftToggle { toggleEnglish(client) }
            shiftHeld = false
        } else {
            shiftUsed = true // 与其他修饰键同按，不算单按 Shift
        }
    }

    // MARK: 编码与候选

    private func typeLetter(_ letter: Character, _ client: IMKTextInput) {
        if code.count >= 4 {
            guard settings.topCommitFifth else { return } // 不顶字时，四码之后的字母不收
            commitHighlighted(client)
        }
        code.append(letter)
        loadCandidates()
        if code.count == 4 && items.count == 1 && settings.autoCommitUniqueFourth {
            commitCandidate(at: 0, client)
            return
        }
        showComposition(client)
    }

    private func loadCandidates() {
        var found = CodeTables.table(version).candidates(for: code)
        if settings.adjustFrequency {
            found = UserFrequency.shared.reorder(found, code: code, version: version)
        }
        items = found
        page = 0
        highlight = 0
    }

    private func lookUp(_ client: IMKTextInput) {
        loadCandidates()
        showComposition(client)
    }

    private func turnPage(_ delta: Int, _ client: IMKTextInput) {
        let target = page + delta
        guard target >= 0, target < pageCount else { return }
        page = target
        highlight = 0
        showComposition(client)
    }

    private func moveHighlight(_ delta: Int, _ client: IMKTextInput) {
        guard !items.isEmpty else { return }
        let index = min(max(page * pageSize + highlight + delta, 0), items.count - 1)
        page = index / pageSize
        highlight = index % pageSize
        showComposition(client)
    }

    private func showComposition(_ client: IMKTextInput) {
        let marked = NSAttributedString(string: code, attributes: [
            .underlineStyle: NSUnderlineStyle.single.rawValue,
        ])
        client.setMarkedText(marked,
                             selectionRange: NSRange(location: code.utf16.count, length: 0),
                             replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
        Self.panel.show(items: pageItems, highlight: highlight,
                        hasPrevious: page > 0, hasNext: page + 1 < pageCount, at: caretRect(client))
    }

    private func caretRect(_ client: IMKTextInput) -> NSRect {
        var rect = NSRect.zero
        _ = client.attributes(forCharacterIndex: 0, lineHeightRectangle: &rect)
        return rect
    }

    // MARK: 上屏与清除

    private func commitCandidate(at index: Int, _ client: IMKTextInput) {
        guard index < items.count else { return }
        let word = items[index]
        if settings.adjustFrequency {
            UserFrequency.shared.bump(word, code: code, version: version)
        }
        insert(word, client)
    }

    private func commitHighlighted(_ client: IMKTextInput) {
        if let index = highlightedIndex { commitCandidate(at: index, client) } else { discard(client) }
    }

    private func insert(_ text: String, _ client: IMKTextInput) {
        client.insertText(text, replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
        reset()
    }

    private func discard(_ client: IMKTextInput) {
        if !code.isEmpty {
            client.setMarkedText("",
                                 selectionRange: NSRange(location: 0, length: 0),
                                 replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
        }
        reset()
    }

    private func reset() {
        code = ""
        items = []
        page = 0
        highlight = 0
        Self.panel.hide()
    }

    private func toggleEnglish(_ client: IMKTextInput) {
        if !code.isEmpty { insert(code, client) }
        english.toggle()
        Self.panel.flash(english ? "英文" : "中文", at: caretRect(client))
    }

    private func chinesePunctuation(_ ch: Character, afterDigit: Bool) -> String? {
        switch ch {
        case ",": return afterDigit ? nil : "，"
        case ".": return afterDigit ? nil : "。"
        case ":": return afterDigit ? nil : "："
        case ";": return "；"
        case "?": return "？"
        case "!": return "！"
        case "\\": return "、"
        case "(": return "（"
        case ")": return "）"
        case "[": return "【"
        case "]": return "】"
        case "{": return "「"
        case "}": return "」"
        case "<": return "《"
        case ">": return "》"
        case "^": return "……"
        case "_": return "——"
        case "$": return "￥"
        case "~": return "～"
        case "`": return "·"
        case "\"":
            doubleQuoteOpen.toggle()
            return doubleQuoteOpen ? "“" : "”"
        case "'":
            singleQuoteOpen.toggle()
            return singleQuoteOpen ? "‘" : "’"
        default:
            return nil
        }
    }
}
