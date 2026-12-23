// 打字测试（--typetest）：造一个假的输入框，把按键一个一个交给输入控制，核对最后的文字。
// 用例与 Windows 版的打字测试（platforms/windows/tsf/test/typetest.cpp）相同，两边打出来的字应当一样。
//
// 按键的写法：直接写字符；{K1} 是小键盘的数字，{K.} 是小键盘的小数点；
// 另有 {BS} {ENTER} {ESC}，{SHIFT} 是单按一下，{CAPS} 是按一下大写锁定。

import Cocoa
import InputMethodKit

/// 假的输入框。text 是文章里的字；marked 是正在打的编码，不算上屏。
private final class FakeClient: NSObject, IMKTextInput {
    var text = ""
    var marked = ""

    private func plain(_ string: Any!) -> String {
        (string as? NSAttributedString)?.string ?? (string as? String) ?? ""
    }

    func insertText(_ string: Any!, replacementRange: NSRange) {
        text += plain(string)
        marked = ""
    }

    func setMarkedText(_ string: Any!, selectionRange: NSRange, replacementRange: NSRange) {
        marked = plain(string)
    }

    func selectedRange() -> NSRange { NSRange(location: text.utf16.count, length: 0) }
    func markedRange() -> NSRange { NSRange(location: marked.isEmpty ? NSNotFound : text.utf16.count, length: marked.utf16.count) }
    func attributedSubstring(from range: NSRange) -> NSAttributedString! { nil }
    func length() -> Int { text.utf16.count }
    func characterIndex(for point: NSPoint, tracking mappingMode: IMKLocationToOffsetMappingMode,
                        inMarkedRange: UnsafeMutablePointer<ObjCBool>!) -> Int { 0 }
    func attributes(forCharacterIndex index: Int, lineHeightRectangle lineRect: UnsafeMutablePointer<NSRect>!) -> [AnyHashable: Any]! {
        lineRect?.pointee = NSRect(x: 300, y: 300, width: 1, height: 20)
        return [:]
    }
    func validAttributesForMarkedText() -> [Any]! { [] }
    func overrideKeyboard(withKeyboardNamed keyboardUniqueName: String!) {}
    func selectMode(_ modeIdentifier: String!) {}
    func supportsUnicode() -> Bool { true }
    func bundleIdentifier() -> String! { "com.haifengwubi.typetest" }
    func windowLevel() -> CGWindowLevel { CGWindowLevelForKey(.normalWindow) }
    func supportsProperty(_ property: TSMDocumentPropertyTag) -> Bool { false }
    func uniqueClientIdentifierString() -> String! { "typetest" }
    func string(from range: NSRange, actualRange: NSRangePointer!) -> String! { "" }
    func firstRect(forCharacterRange aRange: NSRange, actualRange: NSRangePointer!) -> NSRect {
        NSRect(x: 300, y: 300, width: 1, height: 20)
    }
}

/// 美式键盘上的键码：不按 Shift 的字符、按着 Shift 的字符。
private let keyCodes: [(Character, Character, UInt16)] = [
    ("a", "A", 0), ("s", "S", 1), ("d", "D", 2), ("f", "F", 3), ("h", "H", 4), ("g", "G", 5), ("z", "Z", 6), ("x", "X", 7),
    ("c", "C", 8), ("v", "V", 9), ("b", "B", 11), ("q", "Q", 12), ("w", "W", 13), ("e", "E", 14), ("r", "R", 15), ("y", "Y", 16),
    ("t", "T", 17), ("o", "O", 31), ("u", "U", 32), ("i", "I", 34), ("p", "P", 35), ("l", "L", 37), ("j", "J", 38), ("k", "K", 40),
    ("n", "N", 45), ("m", "M", 46),
    ("1", "!", 18), ("2", "@", 19), ("3", "#", 20), ("4", "$", 21), ("6", "^", 22), ("5", "%", 23), ("9", "(", 25), ("7", "&", 26),
    ("8", "*", 28), ("0", ")", 29), ("=", "+", 24), ("-", "_", 27), ("]", "}", 30), ("[", "{", 33), ("'", "\"", 39), (";", ":", 41),
    ("\\", "|", 42), (",", "<", 43), ("/", "?", 44), (".", ">", 47), ("`", "~", 50), (" ", " ", 49),
]
private let keypad: [Character: UInt16] = [
    ".": 65, "0": 82, "1": 83, "2": 84, "3": 85, "4": 86, "5": 87, "6": 88, "7": 89, "8": 91, "9": 92,
]

/// 打一串键，交回文章里的字；还有没上屏的，放在 [ ] 里接在后面。
private func type(_ keys: String) -> String {
    let client = FakeClient()
    let controller = HFInputController()
    var capsLock = false

    func press(_ keyCode: UInt16, _ characters: String, _ flags: NSEvent.ModifierFlags) {
        guard let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
                                           context: nil, characters: characters, charactersIgnoringModifiers: characters,
                                           isARepeat: false, keyCode: keyCode) else { return }
        if controller.handle(event, client: client) { return }
        // 输入法不收的键，程序自己处理
        switch keyCode {
        case 51: _ = client.text.popLast()
        case 53: break
        default: client.text += characters
        }
    }

    func changeFlags(_ flags: NSEvent.ModifierFlags, _ keyCode: UInt16) {
        guard let event = NSEvent.keyEvent(with: .flagsChanged, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0,
                                           context: nil, characters: "", charactersIgnoringModifiers: "",
                                           isARepeat: false, keyCode: keyCode) else { return }
        _ = controller.handle(event, client: client)
    }

    var rest = Substring(keys)
    while let ch = rest.popFirst() {
        if ch == "{", let end = rest.firstIndex(of: "}"), end != rest.startIndex {
            let name = String(rest[..<end])
            rest = rest[rest.index(after: end)...]
            switch name {
            case "BS": press(51, "\u{7F}", [])
            case "ENTER": press(36, "\r", [])
            case "ESC": press(53, "\u{1B}", [])
            case "SHIFT":
                changeFlags(.shift, 56)
                changeFlags([], 56)
            case "CAPS":
                capsLock.toggle()
                changeFlags(capsLock ? .capsLock : [], 57)
            default:
                if name.count == 2, let digit = name.last, let code = keypad[digit] { press(code, String(digit), .numericPad) }
            }
            continue
        }
        guard let key = keyCodes.first(where: { $0.0 == ch || $0.1 == ch }) else { continue }
        let shifted = ch != key.0
        var flags: NSEvent.ModifierFlags = shifted ? .shift : []
        if capsLock { flags.insert(.capsLock) }
        press(key.2, capsLock ? String(ch).uppercased() : String(ch), flags)
    }
    return client.marked.isEmpty ? client.text : "\(client.text)[\(client.marked)]"
}

func typetest() -> Int32 {
    _ = NSApplication.shared    // 候选窗要用
    let cases: [(String, String, String)] = [
        ("g ", "一", "空格上屏"),
        ("ylyi", "为", "四码唯一，自动上屏"),
        ("khlgg ", "中国一", "第五码顶字"),
        ("gg2", "环", "数字选字"),
        ("gg{BS} ", "一", "退格去掉一码"),
        ("g{BS}", "", "退格删到空"),
        ("g{ESC}", "", "Esc 清除"),
        ("g{ENTER}", "g", "回车上屏编码字母"),
        ("{SHIFT}abc,.{SHIFT}g ", "abc,.一", "单按 Shift 切换中英文"),
        ("{CAPS}abc{CAPS}g ", "ABC一", "大写锁定时，字母直接出大写英文"),
        ("{CAPS}ab,cd.{CAPS}g ,", "AB,CD.一，", "大写锁定时，标点出英文的，关掉又出中文的"),
        ("{CAPS}a!?:;\"'<>$^_\\/[]{CAPS}vb!", "A!?:;\"'<>$^_\\/[]好！", "大写锁定时，各种标点都出英文的"),
        ("vb{CAPS},{CAPS}g ", "好,一", "大写锁定时，打着编码按标点，先上屏首选"),
        ("vb{CAPS};'{CAPS}g ", "好;'一", "大写锁定时，分号、引号也是标点，不选候选"),
        ("vb{CAPS}1{CAPS}g ", "好一", "大写锁定时，数字照旧选候选"),
        ("iP{CAPS}ad.{CAPS}g ", "iPAD.一", "英文串打到一半按大写锁定，也接着打"),
        ("iOS", "[iOS]", "打着编码按大写字母，转成英文接着打"),
        ("iOS g ", "iOS一", "空格整串上屏"),
        ("iPhone g ", "iPhone一", "英文串大小写、长短不限"),
        ("Python g ", "Python一", "大写字母开头的也一样"),
        ("macOS{ENTER}g ", "macOS一", "回车也是整串上屏"),
        ("iPhone15", "iPhone15", "按数字，先把整串上屏"),
        ("iOS{K1}{K7}{K.}{K2}", "iOS17.2", "按小键盘的数字也一样"),
        ("GPT4.5", "GPT4.5", "英文串后面打小数"),
        ("Word,g ", "Word，一", "按标点，先把整串上屏"),
        ("Wi-Fi g ", "Wi-Fi一", "按减号，先把整串上屏"),
        ("gO{BS} ", "一", "大写字母删完了，又回到编码"),
        ("aabqG{BS}{BS}{BS}{BS}{BS}g ", "一", "回到没有候选的编码，再一直删到空"),
        ("G{BS}g ", "一", "英文串删到空"),
        ("iPhone{ESC}g ", "一", "Esc 清除整串"),
        ("iPad{SHIFT}pro{SHIFT}g ", "iPadpro一", "单按 Shift，整串上屏，再切换"),
        ("m{CAPS}rna{CAPS}g ", "mRNA一", "大写锁定时，编码字母原样上屏，字母直接出"),
        ("xtgxC g ", "维生素C一", "打满四码接着打大写字母，先上屏首选，字母另起一串"),
        ("xtgx{CAPS}c{CAPS}g ", "维生素C一", "用大写锁定打也一样"),
        ("aabqG g ", "aabqG一", "打满四码、没有候选的，编码字母并进英文串"),
        ("19.6", "19.6", "数字后的句点出小数点"),
        ("{K1}{K9}{K.}{K6}", "19.6", "小键盘的数字、小数点"),
        ("{K.}{K5}", ".5", "小键盘的小数点打头"),
        ("19{K.}6", "19.6", "主键盘的数字，小键盘的小数点"),
        ("{K1}{K9}.{K6}", "19.6", "小键盘的数字，主键盘的句点"),
        ("1,234.50", "1,234.50", "数字后的逗号、句点保持英文"),
        ("12:30", "12:30", "数字后的冒号保持英文"),
        ("3..", "3.。", "小数点后面再打句点，出句号"),
        ("g .", "一。", "汉字后的句点出句号"),
        ("g1.", "一。", "数字用来选字时，后面的句点出句号"),
        ("5{BS}.", "。", "数字删掉以后，句点出句号"),
        ("g 3.5", "一3.5", "汉字后面打小数"),
        ("<<>>", "《〈〉》", "书名号按层次出"),
        ("vb7{K2}", "婀", "没有这么多候选的数字键不理会，小键盘的数字也能选字"),
    ]
    // 打着编码按标点、符号：先上屏首选，再出标点；没有中文形式的，或者标点设成了半角的，原样出
    let symbols: [(String, String)] = [
        ("!", "！"), ("@", "@"), ("#", "#"), ("$", "￥"), ("%", "%"), ("^", "……"), ("&", "&"), ("*", "*"), ("(", "（"), (")", "）"),
        ("_", "——"), ("+", "+"), ("[", "【"), ("]", "】"), ("{", "「"), ("}", "」"), ("\\", "、"), ("|", "|"), (";", "；"), (":", "："),
        ("''", "‘’"), ("\"\"", "“”"), ("`", "·"), ("~", "～"), (",", "，"), (".", "。"), ("<>", "《》"), ("/", "/"), ("?", "？"), ("{K.}", "."),
    ]
    var failed = 0
    func check(_ keys: String, _ expected: String, _ what: String) {
        let got = type(keys)
        if got != expected { failed += 1 }
        print("\(got == expected ? "通过" : "失败")　\(what)：\(keys) 出“\(got)”\(got == expected ? "" : "，应该是“\(expected)”")")
    }
    for (keys, expected, what) in cases { check(keys, expected, what) }
    for (symbol, chinese) in symbols { check("vb" + symbol, "好" + chinese, "打着编码按标点、符号") }
    // 改了设置再打
    let settings = Settings.shared
    settings.halfWidthPunctuation = true
    for (symbol, _) in symbols { check("vb" + symbol, "好" + (symbol == "{K.}" ? "." : symbol), "标点设成半角，打着编码按标点、符号") }
    settings.halfWidthPunctuation = false
    settings.wildcardZ = false
    check("g z{BS}g ", "一一", "关掉 Z 键万能查询，z 没有候选")
    settings.wildcardZ = true
    settings.topCommitFifth = false
    check("xtgxC g ", "xtgxC一", "关掉第五码顶字，满四码的编码字母也并进英文串")
    settings.topCommitFifth = true
    settings.enterClears = true
    check("g{ENTER}iPhone{ENTER}g ", "iPhone一", "回车设成清除编码，英文串仍然上屏")
    settings.enterClears = false
    settings.switchCommitsCode = false
    check("g{SHIFT}a{SHIFT}iPad{SHIFT}{SHIFT}g ", "aiPad一", "切换时设成清除编码，英文串仍然上屏")
    settings.switchCommitsCode = true
    print(failed == 0 ? "打字测试全部通过" : "打字测试有 \(failed) 项失败")
    return failed == 0 ? 0 : 1
}
