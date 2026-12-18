// 附加数据：字符集过滤、联想词语、自定义短语。与 Windows 版的规则相同。
//   程序包里   tghz2013.txt、gbk.txt（字集）、assoc.txt（联想词表，按词频排列）
//   用户目录   ~/Library/Application Support/HaifengWubi/custom_phrases.txt

import Cocoa

/// 用户数据目录 ~/Library/Application Support/HaifengWubi。
enum UserData {
    static var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("HaifengWubi", isDirectory: true)
    }
}

/// 读程序包里的文本资源，去掉 # 开头的说明行。
private func resourceLines(_ name: String) -> [Substring] {
    guard let url = Bundle.main.url(forResource: name, withExtension: "txt"),
          let text = try? String(contentsOf: url, encoding: .utf8)
    else {
        NSLog("海峰五笔：读不到 \(name).txt")
        return []
    }
    return text.split(separator: "\n", omittingEmptySubsequences: true).filter { !$0.hasPrefix("#") }
}

// MARK: 字符集过滤

/// 只检查汉字（中日韩统一表意文字及扩展区、兼容表意文字），标点和符号一律放行。字集文件缺失时也放行。
final class CharsetFilter {
    static let shared = CharsetFilter()

    private lazy var gbk: Set<UInt32> = load("gbk")
    private lazy var tghz: Set<UInt32> = load("tghz2013")

    private func load(_ name: String) -> Set<UInt32> {
        var set = Set<UInt32>()
        for line in resourceLines(name) {
            if let scalar = line.unicodeScalars.first { set.insert(scalar.value) }
        }
        return set
    }

    var tghzCount: Int { tghz.count }
    var gbkCount: Int { gbk.count }

    static func isHan(_ v: UInt32) -> Bool {
        (0x3400...0x4DBF).contains(v) || (0x4E00...0x9FFF).contains(v) || (0xF900...0xFAFF).contains(v)
            || (0x20000...0x3FFFF).contains(v)
    }

    func allows(_ text: String, _ charset: Charset) -> Bool {
        guard charset != .all else { return true }
        let set = charset == .gbk ? gbk : tghz
        guard !set.isEmpty else { return true }
        for scalar in text.unicodeScalars where Self.isHan(scalar.value) && !set.contains(scalar.value) {
            return false
        }
        return true
    }
}

// MARK: 联想词语

/// 码表里两字以上的词，按词频从高到低；中词库才有的词标 2，大词库才有的标 3，只列所选词库档位以内的。首次用到时读入。
final class Associations {
    static let shared = Associations()

    private var byFirst: [Character: [(word: String, level: UInt8)]]?

    private func load() -> [Character: [(word: String, level: UInt8)]] {
        var map: [Character: [(word: String, level: UInt8)]] = [:]
        for line in resourceLines("assoc") {
            let parts = line.split(separator: "\t")
            guard let word = parts.first, let first = word.first else { continue }
            map[first, default: []].append((String(word), parts.count > 1 ? UInt8(parts[1]) ?? 3 : 1))
        }
        return map
    }

    var wordCount: Int {
        if byFirst == nil { byFirst = load() }
        return byFirst?.values.reduce(0) { $0 + $1.count } ?? 0
    }

    /// 以 prefix 开头且比它长的词，按词频从高到低，至多 limit 个。
    func lookup(_ prefix: String, limit: Int, charset: Charset, lexicon: Lexicon = .medium) -> [String] {
        guard let first = prefix.first, prefix.count <= 8 else { return [] }
        if byFirst == nil { byFirst = load() }
        var result: [String] = []
        for entry in byFirst?[first] ?? [] where entry.word.count > prefix.count && entry.word.hasPrefix(prefix) {
            guard entry.level <= lexicon.associationLevel, CharsetFilter.shared.allows(entry.word, charset) else { continue }
            result.append(entry.word)
            if result.count >= limit { break }
        }
        return result
    }
}

// MARK: 自定义短语

/// 每行“编码 空白 短语”，编码 1–4 个英文字母，# 开头为说明；短语里 \n、\t、\\ 转义。
/// 文件改动后自动重读（至多每两秒查一次）。
final class CustomPhrases {
    static let shared = CustomPhrases()

    private var byCode: [String: [String]] = [:]
    private var stamp: Date?
    private var size = -1
    private var checkedAt = Date.distantPast

    var fileURL: URL { UserData.directory.appendingPathComponent("custom_phrases.txt") }

    func phrases(for code: String) -> [String] {
        refresh()
        return byCode[code] ?? []
    }

    private func refresh() {
        let now = Date()
        guard now.timeIntervalSince(checkedAt) >= 2 else { return }
        checkedAt = now
        let attributes = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
        let modified = attributes?[.modificationDate] as? Date
        let length = (attributes?[.size] as? NSNumber)?.intValue ?? -1
        if modified == stamp && length == size { return }
        stamp = modified
        size = length
        guard let data = try? Data(contentsOf: fileURL) else {
            byCode = [:]
            return
        }
        let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .utf16) ?? ""
        byCode = Self.parse(text)
    }

    static func parse(_ text: String) -> [String: [String]] {
        var result: [String: [String]] = [:]
        for rawLine in text.components(separatedBy: "\n") {
            var line = Substring(rawLine)
            while let last = line.last, last == "\r" || last == " " || last == "\t" { line.removeLast() }
            while let first = line.first, first == " " || first == "\t" || first == "\u{FEFF}" { line.removeFirst() }
            guard let first = line.first, first != "#" else { continue }
            var code = ""
            var index = line.startIndex
            while index < line.endIndex, let ascii = line[index].asciiValue,
                  (ascii >= 97 && ascii <= 122) || (ascii >= 65 && ascii <= 90) {
                code.append(Character(UnicodeScalar(ascii | 0x20)))
                index = line.index(after: index)
            }
            guard (1...4).contains(code.count), index < line.endIndex, line[index] == " " || line[index] == "\t" else { continue }
            while index < line.endIndex, line[index] == " " || line[index] == "\t" { index = line.index(after: index) }
            var phrase = ""
            var escaping = false
            for ch in line[index...] {
                if escaping {
                    switch ch {
                    case "n": phrase.append("\n")
                    case "t": phrase.append("\t")
                    case "\\": phrase.append("\\")
                    default: phrase.append("\\"); phrase.append(ch)
                    }
                    escaping = false
                } else if ch == "\\" {
                    escaping = true
                } else {
                    phrase.append(ch)
                }
            }
            if escaping { phrase.append("\\") }
            if !phrase.isEmpty { result[code, default: []].append(phrase) }
        }
        return result
    }

    private static let template = """
    # 海峰五笔自定义短语
    #
    # 每行一条：编码、空格（或 Tab）、短语。编码是 1 到 4 个英文字母。
    # 同一编码可以写好几条，按先后排在候选的最前面。以 # 开头的行是说明，不起作用。
    # 短语里写 \\n 表示换行，\\t 表示 Tab，\\\\ 表示反斜杠。
    # 保存后马上生效，不用重新启动。
    #
    # 例（去掉行首的 # 就能用）：
    # hfwb 海峰五笔
    # dz 广东省深圳市南山区
    # qm 孙海峰\\n深圳大学传播学院

    """

    @discardableResult
    func ensureFile() -> Bool {
        if FileManager.default.fileExists(atPath: fileURL.path) { return true }
        do {
            try FileManager.default.createDirectory(at: UserData.directory, withIntermediateDirectories: true)
            try Self.template.write(to: fileURL, atomically: true, encoding: .utf8)
            return true
        } catch {
            NSLog("海峰五笔：写不了自定义短语文件：\(error)")
            return false
        }
    }

    /// 用“文本编辑”打开短语文件，没有就先建一个带说明的。
    func open() {
        guard ensureFile() else { return }
        let textEdit = URL(fileURLWithPath: "/System/Applications/TextEdit.app")
        if FileManager.default.fileExists(atPath: textEdit.path) {
            NSWorkspace.shared.open([fileURL], withApplicationAt: textEdit, configuration: NSWorkspace.OpenConfiguration())
        } else {
            NSWorkspace.shared.open(fileURL)
        }
    }
}
