// 码表：程序包里的 haifengwubi86.lex、haifengwubi98.lex，由 tools/hfwb.py 从主码表生成并逐条核对。
// 每行“编码<Tab>字词<Tab>档”，按大词库的上屏顺序排列；档 0 是单字，1 是标准词库的词组，2 是只在大词库里的词组。
// 设置里选无词库只出 0 档，选标准词库出 0、1 档，选大词库全出；同码候选的先后与相应的主码表完全一致。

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
    func candidates(for code: String, lexicon: Lexicon = .standard) -> [String] {
        let maxLevel = UInt8(lexicon.rawValue)
        return (entries[code] ?? []).filter { $0.level <= maxLevel }.map { $0.word }
    }

    /// 各档的条数（自检用）。
    func count(lexicon: Lexicon) -> Int {
        let maxLevel = UInt8(lexicon.rawValue)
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
