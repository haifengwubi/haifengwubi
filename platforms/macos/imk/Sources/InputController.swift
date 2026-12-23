// 输入控制：每个输入窗口（客户端）一个实例。各项规则可在“海峰五笔设置”里调整。
//
// 默认规则：
//   a–z          打编码；四码唯一时自动上屏；第五码把高亮的候选顶上屏
//   空格         上屏高亮的候选（默认是首选）；空码时清除
//   1–9          选本页第几个候选
//   ← →（水平）、↑ ↓（垂直）  移动高亮
//   - =、PageUp PageDown，以及水平时的 ↑ ↓、垂直时的 ← →   翻页
//   回车         上屏所打的编码字母（可改为清除）
//   Esc          清除编码
//   单按 Shift   中英文切换（可改为单按 Control 或不用）
//   标点         中文标点；数字后的句号、逗号、冒号保持英文，小键盘的小数点一律出小数点；大写锁定时都出英文的
//   大写字母     转成英文接着打，见下；大写锁定时打的，直接出
// 英文串：按着 Shift 打一个大写字母，就转成英文接着打，大小写、长短不限，如 iPhone、Python，不列候选。
//   空格、回车   整串原样上屏，不另出空格、不换行
//   数字、标点、符号  先把整串上屏，再照常出这个字符
//   退格         删最后一个字母；大写字母删完了，又回到编码
//   Esc          清除整串
//   正打着编码的，不满四码或者没有候选，编码字母并进这一串；打满四码、有候选的，先上屏首选，字母另起一串，如“维生素C”。
// 五笔方案（86、98）和词库（无词库、小词库、中词库、大词库）在设置里选。
// 可选：分号、引号选第二、三个候选；四码空码自动清除、提示音；逐码提示；字符集；自定义短语；联想词语。
// 联想词语列出时：数字键或空格选用，Esc 收起，回车收起后照常换行，接着打字也会收起。

import Carbon
import Cocoa
import InputMethodKit

/// 一个候选：自定义短语或码表里的字词；逐码提示的候选带着还差的编码。
struct Candidate {
    let text: String
    let hint: String
    let fromTable: Bool
}

@objc(HFInputController)
final class HFInputController: IMKInputController {
    private static let panel = CandidatePanel()
    private static let homepage = URL(string: "https://okuc.net/haifengwubi/")!
    /// 逐码提示按五笔区位顺序列出下一码：一区 g f d s a，二区 h j k l m，三区 t r e w q，四区 y u i o p，五区 n b v c x，最后是 z
    private static let zoneOrder = Array("gfdsahjklmtrewqyuiopnbvcxz")

    /// 五笔方案取自设置（86 或 98）；开始打新的编码时才换，打到一半改了设置不受影响。
    private var version = Settings.shared.scheme
    private var code = ""
    private var items: [Candidate] = []
    private var page = 0
    private var highlight = 0
    private var english = false
    private var typingEnglish = false   // 正在打英文串，字母也放在 code 里
    private var heldModifier: NSEvent.ModifierFlags?
    private var modifierUsed = false
    private var afterDigit = false
    private var doubleQuoteOpen = false
    private var singleQuoteOpen = false
    private var titleMarks = TitleMarks()

    // 联想词语
    private var assoc: [String] = []
    private var assocBase = ""
    private var assocPage = 0
    private var assocHighlight = 0

    private var settings: Settings { Settings.shared }
    private var pageSize: Int { settings.pageSize }

    private var pageCount: Int {
        max(1, (items.count + pageSize - 1) / pageSize)
    }

    private var pageItems: [Candidate] {
        let start = min(page * pageSize, items.count)
        let end = min(start + pageSize, items.count)
        return Array(items[start..<end])
    }

    private var highlightedIndex: Int? {
        let index = page * pageSize + highlight
        return index < items.count ? index : nil
    }

    private var showingAssociations: Bool { code.isEmpty && !assoc.isEmpty }

    // MARK: 输入模式与生命周期

    override func activateServer(_ sender: Any!) {
        super.activateServer(sender)
        version = settings.scheme
        _ = CodeTables.table(version)
    }

    override func deactivateServer(_ sender: Any!) {
        if let client = sender as? IMKTextInput, !code.isEmpty { insert(code, client) }
        closeAssociations()
        Self.panel.hide()
        super.deactivateServer(sender)
    }

    override func commitComposition(_ sender: Any!) {
        if let client = sender as? IMKTextInput, !code.isEmpty { insert(code, client) }
        closeAssociations()
    }

    override func menu() -> NSMenu! {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "海峰五笔设置…", action: #selector(openSettings(_:)), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "编辑自定义短语…", action: #selector(editPhrases(_:)), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "打开主页", action: #selector(openHomepage(_:)), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        let title = NSMenuItem(title: "海峰五笔 \(versionString())", action: nil, keyEquivalent: "")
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

    @objc func editPhrases(_ sender: Any?) {
        CustomPhrases.shared.open()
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
        if heldModifier != nil { modifierUsed = true }

        // 带 Command、Control、Option 的组合键交给程序处理。
        if !event.modifierFlags.intersection([.command, .control, .option]).isEmpty {
            if typingEnglish { insert(code, client) } else if !code.isEmpty { commitHighlighted(client) }
            closeAssociations()
            return false
        }
        if english { return false }
        if typingEnglish, let handled = handleEnglishKey(event, client) { return handled }

        if showingAssociations, let handled = handleAssociationKey(event, client) {
            return handled
        }

        let capsLock = event.modifierFlags.contains(.capsLock)
        let wasAfterDigit = afterDigit
        afterDigit = false
        let vertical = settings.orientation == .vertical

        switch event.keyCode {
        case 49: // 空格
            guard !code.isEmpty else { return false }
            commitHighlighted(client, associate: true)
            return true
        case 36, 76: // 回车
            guard !code.isEmpty else { return false }
            if settings.enterClears { discard(client) } else { insert(code, client) }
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
        if ch.isLetter {
            return typeCapital(ch, client, capsLock: capsLock)
        }
        if let digit = ch.wholeNumberValue {
            guard !code.isEmpty else {
                afterDigit = true
                return false
            }
            let index = page * pageSize + digit - 1
            if digit >= 1, digit <= pageSize, index < items.count { commitCandidate(at: index, client, associate: true) }
            return true
        }
        if !code.isEmpty, ch == "-" || ch == "=" {
            turnPage(ch == "-" ? -1 : 1, client)
            return true
        }
        // 分号选第二个候选、引号选第三个；本页没有那么多候选时照常出标点；大写锁定时仍是标点
        if !code.isEmpty, settings.semicolonQuoteSelect, !capsLock, ch == ";" || ch == "'" {
            let offset = ch == ";" ? 1 : 2
            if offset < pageItems.count {
                commitCandidate(at: page * pageSize + offset, client, associate: true)
                return true
            }
        }
        if !settings.halfWidthPunctuation, !capsLock,   // 大写锁定时是在打英文，标点也出英文的
           event.keyCode != 65,                         // 65 是小键盘的小数点，不管前面是什么都保持英文
           let mark = chinesePunctuation(ch, afterDigit: wasAfterDigit) {
            if !code.isEmpty { commitHighlighted(client) }
            insert(mark, client)
            return true
        }
        // 其余符号原样交给程序；有未上屏的编码时先上屏高亮的候选
        if !code.isEmpty { commitHighlighted(client) }
        return false
    }

    /// 单按 Shift 或 Control（按设置）切换中英文：按下与松开之间没有按别的键才算。
    private func handleModifiers(_ event: NSEvent, _ client: IMKTextInput) {
        let flags = event.modifierFlags.intersection([.shift, .control, .option, .command])
        if flags == .shift || flags == .control {
            if heldModifier == nil {
                heldModifier = flags
                modifierUsed = false
            } else if heldModifier != flags {
                modifierUsed = true
            }
        } else if flags.isEmpty {
            if let held = heldModifier, !modifierUsed {
                let key = settings.switchKey
                if (held == .shift && key == .shift) || (held == .control && key == .control) {
                    toggleEnglish(client)
                }
            }
            heldModifier = nil
        } else {
            modifierUsed = true // 与其他修饰键同按，不算单按
        }
    }

    // MARK: 英文串

    /// 打了一个大写字母。返回 false 表示这个字母由程序自己出。
    private func typeCapital(_ letter: Character, _ client: IMKTextInput, capsLock: Bool) -> Bool {
        closeAssociations()
        // 打满四码、有候选的，同第五码顶字一样，先上屏高亮的候选
        if code.count >= 4, highlightedIndex != nil, settings.topCommitFifth { commitHighlighted(client) }
        if capsLock {
            if !code.isEmpty { insert(code, client) }
            return false
        }
        if code.isEmpty { version = settings.scheme }
        code.append(letter)
        typingEnglish = true
        showEnglish(client)
        return true
    }

    /// 打着英文串时的按键。返回 nil 表示整串已经上屏，这个键照常处理。
    private func handleEnglishKey(_ event: NSEvent, _ client: IMKTextInput) -> Bool? {
        switch event.keyCode {
        case 49, 36, 76: // 空格、回车
            insert(code, client)
            return true
        case 53: // Esc
            discard(client)
            return true
        case 51: // 退格
            code.removeLast()
            if code.isEmpty {
                discard(client)
            } else if code.contains(where: { $0.isUppercase }) {
                showEnglish(client)
            } else {
                typingEnglish = false
                lookUp(client)
            }
            return true
        case 115, 116, 119, 121, 123, 124, 125, 126: // Home、PageUp、End、PageDown 和方向键，不理会
            return true
        default:
            break
        }
        if let characters = event.characters, characters.count == 1, let ch = characters.first, ch.isASCII, ch.isLetter {
            code.append(ch)
            showEnglish(client)
            return true
        }
        insert(code, client)
        return nil
    }

    private func showEnglish(_ client: IMKTextInput) {
        items = []
        page = 0
        highlight = 0
        showMarkedText(client)
        Self.panel.hide()
    }

    // MARK: 编码与候选

    private func typeLetter(_ letter: Character, _ client: IMKTextInput) {
        closeAssociations()
        if code.isEmpty { version = settings.scheme }   // 设置里换了方案，从下一个编码起生效
        if code.count >= 4 {
            guard settings.topCommitFifth else { return } // 不顶字时，四码之后的字母不收
            commitHighlighted(client)
        }
        code.append(letter)
        loadCandidates()
        if code.count == 4 {
            if items.isEmpty {
                if settings.emptyBeep { NSSound.beep() }
                if settings.emptyAutoClear {
                    discard(client)
                    return
                }
            } else if items.count == 1 && settings.autoCommitUniqueFourth && !isWildcardQuery {
                commitCandidate(at: 0, client, associate: true)
                return
            }
        }
        showComposition(client)
    }

    /// 先列自定义短语，再列码表候选（按字符集过滤，按调频排序）；编码里有 z 且打开 Z 键万能查询时，
    /// 接着列出 z 代任意字母后相配的字词并标出完整编码；否则打一至三码且打开逐码提示时，
    /// 后面接着列出下一码各编码的首选，标出还差的那一码。
    private func loadCandidates() {
        let s = settings
        let table = CodeTables.table(version)
        var list: [Candidate] = []
        if s.customPhrases {
            list = CustomPhrases.shared.phrases(for: code).map { Candidate(text: $0, hint: "", fromTable: false) }
        }
        var words = table.candidates(for: code, lexicon: s.lexicon).filter { word in
            CharsetFilter.shared.allows(word, s.charset) && !list.contains { $0.text == word }
        }
        if s.adjustFrequency {
            words = UserFrequency.shared.reorder(words, code: code, version: version)
        }
        list += words.map { Candidate(text: $0, hint: "", fromTable: true) }
        if isWildcardQuery {
            // 万能查询的结果不记调频（打的编码里有 z，不是它真正的编码）
            for hit in table.wildcard(code, lexicon: s.lexicon) where CharsetFilter.shared.allows(hit.word, s.charset)
                && !list.contains(where: { $0.text == hit.word }) {
                list.append(Candidate(text: hit.word, hint: hit.code, fromTable: false))
            }
        } else if s.codeHints && code.count < 4 {
            for letter in Self.zoneOrder {
                let next = code + String(letter)
                guard let word = table.candidates(for: next, lexicon: s.lexicon).first(where: { CharsetFilter.shared.allows($0, s.charset) }),
                      !list.contains(where: { $0.text == word })
                else { continue }
                list.append(Candidate(text: word, hint: String(letter), fromTable: true))
            }
        }
        items = list
        page = 0
        highlight = 0
    }

    /// 打开了 Z 键万能查询、且编码里有 z。
    private var isWildcardQuery: Bool {
        settings.wildcardZ && code.lowercased().contains("z")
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

    private func showMarkedText(_ client: IMKTextInput) {
        let marked = NSAttributedString(string: code, attributes: [
            .underlineStyle: NSUnderlineStyle.single.rawValue,
        ])
        client.setMarkedText(marked,
                             selectionRange: NSRange(location: code.utf16.count, length: 0),
                             replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
    }

    private func showComposition(_ client: IMKTextInput) {
        showMarkedText(client)
        Self.panel.show(items: pageItems.map { PanelItem(text: $0.text, hint: $0.hint) }, highlight: highlight,
                        hasPrevious: page > 0, hasNext: page + 1 < pageCount, at: caretRect(client))
    }

    private func caretRect(_ client: IMKTextInput) -> NSRect {
        var rect = NSRect.zero
        _ = client.attributes(forCharacterIndex: 0, lineHeightRectangle: &rect)
        return rect
    }

    // MARK: 上屏与清除

    /// 上屏第 index 个候选。associate 为真且设置里打开了联想词语时，接着列出联想。
    private func commitCandidate(at index: Int, _ client: IMKTextInput, associate: Bool = false) {
        guard index < items.count else { return }
        let candidate = items[index]
        if settings.adjustFrequency && candidate.fromTable {
            UserFrequency.shared.bump(candidate.text, code: code + candidate.hint, version: version)
        }
        insert(candidate.text, client)
        if associate { showAssociations(for: candidate.text, client) }
    }

    private func commitHighlighted(_ client: IMKTextInput, associate: Bool = false) {
        if let index = highlightedIndex { commitCandidate(at: index, client, associate: associate) } else { discard(client) }
    }

    private func insert(_ text: String, _ client: IMKTextInput) {
        client.insertText(text, replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
        reset()
    }

    private func discard(_ client: IMKTextInput) {
        client.setMarkedText("",
                             selectionRange: NSRange(location: 0, length: 0),
                             replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
        reset()
    }

    private func reset() {
        code = ""
        typingEnglish = false
        items = []
        page = 0
        highlight = 0
        closeAssociations()
        Self.panel.hide()
    }

    private func toggleEnglish(_ client: IMKTextInput) {
        if !code.isEmpty {
            if typingEnglish || settings.switchCommitsCode { insert(code, client) } else { discard(client) }
        }
        closeAssociations()
        english.toggle()
        Self.panel.flash(english ? "英文" : "中文", at: caretRect(client))
    }

    // MARK: 联想词语

    private func showAssociations(for text: String, _ client: IMKTextInput) {
        guard settings.associations else { return }
        let words = Associations.shared.lookup(text, limit: pageSize * 3, charset: settings.charset, lexicon: settings.lexicon)
        guard !words.isEmpty else { return }
        assoc = words
        assocBase = text
        assocPage = 0
        assocHighlight = 0
        showAssociationPanel(client)
    }

    private func showAssociationPanel(_ client: IMKTextInput) {
        let pages = max(1, (assoc.count + pageSize - 1) / pageSize)
        let start = min(assocPage * pageSize, assoc.count)
        let end = min(start + pageSize, assoc.count)
        Self.panel.show(items: assoc[start..<end].map { PanelItem(text: $0, hint: "") }, highlight: assocHighlight,
                        hasPrevious: assocPage > 0, hasNext: assocPage + 1 < pages, at: caretRect(client))
    }

    private func closeAssociations() {
        guard !assoc.isEmpty else { return }
        assoc = []
        assocBase = ""
        if code.isEmpty { Self.panel.hide() }
    }

    /// 选用一条联想：补上它比刚上屏的字词多出的部分，再接着联想。
    private func chooseAssociation(at index: Int, _ client: IMKTextInput) {
        guard index < assoc.count else { return }
        let word = assoc[index]
        let rest = String(word.dropFirst(assocBase.count))
        assoc = []
        client.insertText(rest, replacementRange: NSRange(location: NSNotFound, length: NSNotFound))
        Self.panel.hide()
        showAssociations(for: word, client)
    }

    /// 列着联想时的按键。返回 nil 表示联想已收起，按键照常处理。
    private func handleAssociationKey(_ event: NSEvent, _ client: IMKTextInput) -> Bool? {
        let pages = max(1, (assoc.count + pageSize - 1) / pageSize)
        let vertical = settings.orientation == .vertical
        func move(_ delta: Int) {
            let index = min(max(assocPage * pageSize + assocHighlight + delta, 0), assoc.count - 1)
            assocPage = index / pageSize
            assocHighlight = index % pageSize
            showAssociationPanel(client)
        }
        func turn(_ delta: Int) {
            let target = assocPage + delta
            guard target >= 0, target < pages else { return }
            assocPage = target
            assocHighlight = 0
            showAssociationPanel(client)
        }
        switch event.keyCode {
        case 49: // 空格：选用高亮的联想
            chooseAssociation(at: assocPage * pageSize + assocHighlight, client)
            return true
        case 53: // Esc
            closeAssociations()
            return true
        case 36, 76: // 回车：收起联想后照常换行
            closeAssociations()
            return false
        case 123: if vertical { turn(-1) } else { move(-1) }; return true
        case 124: if vertical { turn(1) } else { move(1) }; return true
        case 126: if vertical { move(-1) } else { turn(-1) }; return true
        case 125: if vertical { move(1) } else { turn(1) }; return true
        case 116: turn(-1); return true
        case 121: turn(1); return true
        default:
            break
        }
        if let characters = event.characters, characters.count == 1, let digit = characters.first?.wholeNumberValue,
           digit >= 1, digit <= pageSize {
            let index = assocPage * pageSize + digit - 1
            if index < assoc.count {
                chooseAssociation(at: index, client)
                return true
            }
        }
        closeAssociations()
        return nil
    }

    // MARK: 标点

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
        case "<": return titleMarks.open()
        case ">": return titleMarks.close()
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
