// 码表：程序包里的 haifengwubi86.lex、haifengwubi98.lex，由 tools/hfwb.py 从主码表生成并逐条核对。
// 每行“编码<Tab>字词<Tab>档”，按大词库的上屏顺序排列；档 0 是单字，1 是小词库的词组，2 是中词库才有的词组，
// 3 是大词库才有的词组。设置里选无词库只出 0 档，小词库出 0、1 档，中词库出 0–2 档，大词库全出；
// 四档依次完全包含，同码候选的先后与相应的主码表完全一致。

import Foundation

final class CodeTable {
    private var entries: [String: [(word: String, level: UInt8)]] = [:]
    private(set) var lineCount = 0

    init(resource name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "lex"),
              let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8)
        else {
            NSLog("海峰五笔：读不到码表 \(name).lex")
            return
        }
        entries.reserveCapacity(90_000)
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            let parts = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard parts.count == 3, let level = UInt8(parts[2]) else { continue }
            entries[String(parts[0]), default: []].append((String(parts[1]), level))
            lineCount += 1
        }
    }

    /// 某编码在某档词库下的候选，按上屏顺序。
    func candidates(for code: String, lexicon: Lexicon = .medium) -> [String] {
        let maxLevel = lexicon.maxLevel
        return (entries[code] ?? []).filter { $0.level <= maxLevel }.map { $0.word }
    }

    /// 各长度的编码，按字母顺序排好（万能查询用，首次用到时建立）。
    private var sortedCodes: [[String]]?

    /// Z 键万能查询：pattern 里的 wildcard 字母可代任意一个字母，只配同样长度的编码。
    /// 按名次排列：先列各编码的首选（编码按字母顺序），再列各编码的第二个候选，依次类推，至多 limit 个。
    func wildcard(_ pattern: String, wildcard: Character = "z", lexicon: Lexicon = .medium, limit: Int = 300)
        -> [(word: String, code: String)] {
        let chars = Array(pattern.lowercased())
        guard (1...4).contains(chars.count) else { return [] }
        if sortedCodes == nil {
            var byLength = [[String]](repeating: [], count: 5)
            for code in entries.keys where code.count <= 4 { byLength[code.count].append(code) }
            sortedCodes = byLength.map { $0.sorted() }
        }
        let matches = sortedCodes![chars.count].filter { code in
            zip(chars, code).allSatisfy { pair in pair.0 == wildcard || pair.0 == pair.1 }
        }
        let maxLevel = lexicon.maxLevel
        var result: [(word: String, code: String)] = []
        var rank = 0
        while result.count < limit {
            var anyLeft = false
            for code in matches {
                guard let list = entries[code], rank < list.count else { continue }
                anyLeft = true
                let entry = list[rank]
                guard entry.level <= maxLevel else { continue }
                result.append((entry.word, code))
                if result.count >= limit { break }
            }
            if !anyLeft { break }
            rank += 1
        }
        return result
    }

    /// 各档的条数（自检用）。
    func count(lexicon: Lexicon) -> Int {
        let maxLevel = lexicon.maxLevel
        return entries.values.reduce(0) { $0 + $1.filter { $0.level <= maxLevel }.count }
    }
}

enum CodeTables {
    private static var loaded: [String: CodeTable] = [:]

    /// version 为 "86" 或 "98"；首次用到时读入。
    static func table(_ version: String) -> CodeTable {
        if let table = loaded[version] { return table }
        let table = CodeTable(resource: "haifengwubi\(version)")
        loaded[version] = table
        return table
    }
}
