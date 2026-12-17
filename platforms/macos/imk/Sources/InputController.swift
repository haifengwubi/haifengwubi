// 输入控制：每个输入窗口（客户端）一个实例。
//
// 规则：
//   a–z          打编码；四码唯一时自动上屏；第五码把前四码的首选顶上屏
//   空格         上屏本页首选；空码时清除
//   1–9、0       选本页第几个候选
//   - =、↑ ↓、PageUp PageDown   翻页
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
    private static let pageSize = 5
    private static let homepage = URL(string: "https://haifengwubi.github.io")!

    private var version = "86"
    private var code = ""
    private var items: [String] = []
    private var page = 0
    private var english = false
    private var shiftHeld = false
    private var shiftUsed = false
    private var afterDigit = false
    private var doubleQuoteOpen = false
    private var singleQuoteOpen = false

    private var pageCount: Int {
        max(1, (items.count + Self.pageSize - 1) / Self.pageSize)
    }

    private var pageItems: [String] {
        let start = min(page * Self.pageSize, items.count)
        let end = min(start + Self.pageSize, items.count)
        return Array(items[start..<end])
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
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
        let title = NSMenuItem(title: "海峰五笔 \(appVersion)", action: nil, keyEquivalent: "")
        title.isEnabled = false
        menu.addItem(title)
        menu.addItem(NSMenuItem(title: "打开主页", action: #selector(openHomepage(_:)), keyEquivalent: ""))
        return menu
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
            if !code.isEmpty { commitFirst(client) }
            return false
        }
        if english { return false }

        let wasAfterDigit = afterDigit
        afterDigit = false

        switch event.keyCode {
        case 49: // 空格
            guard !code.isEmpty else { return false }
            commitFirst(client)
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
        case 116, 126: // PageUp、上箭头
            guard !code.isEmpty else { return false }
            turnPage(-1, client)
            return true
        case 121, 125: // PageDown、下箭头
            guard !code.isEmpty else { return false }
            turnPage(1, client)
            return true
        default:
            break
        }

        guard let characters = event.characters, characters.unicodeScalars.count == 1,
              let scalar = characters.unicodeScalars.first, scalar.isASCII
        else {
            if !code.isEmpty { commitFirst(client) }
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
            let n = digit == 0 ? 10 : digit
            let index = page * Self.pageSize + n - 1
            if n <= Self.pageSize, index < items.count { insert(items[index], client) }
            return true
        }
        if !code.isEmpty, ch == "-" || ch == "=" {
            turnPage(ch == "-" ? -1 : 1, client)
            return true
        }
        if let mark = chinesePunctuation(ch, afterDigit: wasAfterDigit) {
            if !code.isEmpty { commitFirst(client) }
            insert(mark, client)
            return true
        }
        // 大写字母和其余符号原样交给程序；有未上屏的编码时先上屏首选。
        if !code.isEmpty { commitFirst(client) }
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
            if shiftHeld && !shiftUsed { toggleEnglish(client) }
            shiftHeld = false
        } else {
            shiftUsed = true // 与其他修饰键同按，不算单按 Shift
        }
    }

    // MARK: 编码与候选

    private func typeLetter(_ letter: Character, _ client: IMKTextInput) {
        if code.count >= 4 { commitFirst(client) } // 五码顶字
        code.append(letter)
        items = CodeTables.table(version).candidates(for: code)
        page = 0
        if code.count == 4 && items.count == 1 { // 四码唯一，自动上屏
            insert(items[0], client)
            return
        }
        showComposition(client)
    }

    private func lookUp(_ client: IMKTextInput) {
        items = CodeTables.table(version).candidates(for: code)
        page = 0
        showComposition(client)
    }

    private func turnPage(_ delta: Int, _ client: IMKTextInput) {
        let target = page + delta
        guard target >= 0, target < pageCount else { return }
        page = target
        showComposition(client)
    }

    private func showComposition(_ client: IMKTextInput) {
        let marked = NSAttributedString(string: code, attributes: [
            .underlineStyle: NSUnderlineStyle.single.rawValue,
        ])
        client.setMarkedText(marked,
                             selectionRange: NSRange(location: code.utf16.count, length: 0),
                             replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
        Self.panel.show(code: code, items: pageItems, page: page, pages: pageCount, at: caretRect(client))
    }

    private func caretRect(_ client: IMKTextInput) -> NSRect {
        var rect = NSRect.zero
        _ = client.attributes(forCharacterIndex: 0, lineHeightRectangle: &rect)
        return rect
    }

    // MARK: 上屏与清除

    private func insert(_ text: String, _ client: IMKTextInput) {
        client.insertText(text, replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
        reset()
    }

    private func commitFirst(_ client: IMKTextInput) {
        if let first = pageItems.first { insert(first, client) } else { discard(client) }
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
