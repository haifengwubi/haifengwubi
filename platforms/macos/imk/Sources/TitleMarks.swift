// 书名号按层次出：第一层《》，里层〈〉。没有打过左边的，右书名号照第一层出，层数仍是零。
// Windows 版的 CPunctuationNestPair 与此相同，两边的自检用同一组用例。

struct TitleMarks {
    private var depth = 0   // 已打开、还没有收的书名号有几层

    /// Shift+逗号
    mutating func open() -> String {
        depth += 1
        return depth == 1 ? "《" : "〈"
    }

    /// Shift+句号
    mutating func close() -> String {
        depth = max(depth - 1, 0)
        return depth == 0 ? "》" : "〉"
    }
}
