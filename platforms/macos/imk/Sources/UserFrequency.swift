// 调整词频：记下用户上屏过的候选及次数，同码候选按次数从多到少排，次数相同的保持码表顺序。
// 一码、二码（简码）不调序。设置里的“调整词频”默认打开。记录存放在 ~/Library/Application Support/HaifengWubi/。

import Foundation

final class UserFrequency {
    static let shared = UserFrequency()

    private var counts: [String: [String: Int]] = [:]   // 版本 → “编码<Tab>字词” → 次数
    private var pendingSave: DispatchWorkItem?

    private var directory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        return base.appendingPathComponent("HaifengWubi", isDirectory: true)
    }

    private func fileURL(_ version: String) -> URL {
        directory.appendingPathComponent("userfreq-\(version).json")
    }

    private func table(_ version: String) -> [String: Int] {
        if let table = counts[version] { return table }
        var table: [String: Int] = [:]
        if let data = try? Data(contentsOf: fileURL(version)),
           let saved = try? JSONSerialization.jsonObject(with: data) as? [String: Int] {
            table = saved
        }
        counts[version] = table
        return table
    }

    func reorder(_ words: [String], code: String, version: String) -> [String] {
        Self.reorder(words, code: code, counts: table(version))
    }

    /// 只排传进来的候选。记录里有而码表里已经没有的词（换了新版、词库去掉的）用不上，也不会冒出来；记录原样留着。
    static func reorder(_ words: [String], code: String, counts table: [String: Int]) -> [String] {
        if table.isEmpty || words.count < 2 || code.count <= 2 { return words }
        return words.enumerated()
            .sorted { a, b in
                let ca = table["\(code)\t\(a.element)"] ?? 0
                let cb = table["\(code)\t\(b.element)"] ?? 0
                return ca != cb ? ca > cb : a.offset < b.offset
            }
            .map { $0.element }
    }

    func bump(_ word: String, code: String, version: String) {
        var table = self.table(version)
        table["\(code)\t\(word)", default: 0] += 1
        counts[version] = table
        scheduleSave(version)
    }

    func reset() {
        pendingSave?.cancel()
        counts = [:]
        for version in ["86", "98"] {
            try? FileManager.default.removeItem(at: fileURL(version))
        }
    }

    private func scheduleSave(_ version: String) {
        pendingSave?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.save(version) }
        pendingSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: work)
    }

    private func save(_ version: String) {
        guard let table = counts[version],
              let data = try? JSONSerialization.data(withJSONObject: table) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: fileURL(version), options: .atomic)
    }
}
