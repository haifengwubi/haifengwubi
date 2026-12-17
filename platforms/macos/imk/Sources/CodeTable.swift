// 码表：程序包里的 haifengwubi86.txt、haifengwubi98.txt，与主码表逐字相同。
// 每行“编码<Tab>字词”，同一编码的候选按上屏顺序排列。

import Foundation

final class CodeTable {
    private var entries: [String: [String]] = [:]
    private(set) var lineCount = 0

    init(resource name: String) {
        guard let url = Bundle.main.url(forResource: name, withExtension: "txt"),
              let data = try? Data(contentsOf: url),
              let text = String(data: data, encoding: .utf8)
        else {
            NSLog("海峰五笔：读不到码表 \(name).txt")
            return
        }
        entries.reserveCapacity(80_000)
        for line in text.split(separator: "\n", omittingEmptySubsequences: true) {
            guard let tab = line.firstIndex(of: "\t") else { continue }
            let code = String(line[line.startIndex..<tab])
            let word = String(line[line.index(after: tab)...])
            entries[code, default: []].append(word)
            lineCount += 1
        }
    }

    func candidates(for code: String) -> [String] {
        entries[code] ?? []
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
