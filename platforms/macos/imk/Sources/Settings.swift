// 设置：存在本输入法自己的偏好设置里，改动立即生效。

import Foundation

enum CandidateOrientation: String {
    case horizontal
    case vertical
}

final class Settings {
    static let shared = Settings()

    static let fontSizes = [12, 13, 14, 15, 16, 18, 20, 22, 24, 28]
    static let pageSizes = [3, 4, 5, 6, 7, 8, 9]

    private enum Key {
        static let orientation = "candidateOrientation"
        static let fontSize = "candidateFontSize"
        static let pageSize = "candidatePageSize"
        static let adjustFrequency = "adjustFrequency"
        static let halfWidthPunctuation = "halfWidthPunctuation"
        static let autoCommitUniqueFourth = "autoCommitUniqueFourth"
        static let topCommitFifth = "topCommitFifth"
        static let shiftToggle = "shiftToggle"
    }

    private let defaults = UserDefaults.standard

    private init() {
        defaults.register(defaults: [
            Key.orientation: CandidateOrientation.horizontal.rawValue,
            Key.fontSize: 16,
            Key.pageSize: 5,
            Key.adjustFrequency: true,       // 默认调频：常用的候选往前排，从不改选的词序不受影响
            Key.halfWidthPunctuation: false,
            Key.autoCommitUniqueFourth: true,
            Key.topCommitFifth: true,
            Key.shiftToggle: true,
        ])
    }

    var orientation: CandidateOrientation {
        get { CandidateOrientation(rawValue: defaults.string(forKey: Key.orientation) ?? "") ?? .horizontal }
        set { defaults.set(newValue.rawValue, forKey: Key.orientation) }
    }

    var fontSize: Int {
        get { Settings.fontSizes.contains(defaults.integer(forKey: Key.fontSize)) ? defaults.integer(forKey: Key.fontSize) : 16 }
        set { defaults.set(newValue, forKey: Key.fontSize) }
    }

    var pageSize: Int {
        get { Settings.pageSizes.contains(defaults.integer(forKey: Key.pageSize)) ? defaults.integer(forKey: Key.pageSize) : 5 }
        set { defaults.set(newValue, forKey: Key.pageSize) }
    }

    var adjustFrequency: Bool {
        get { defaults.bool(forKey: Key.adjustFrequency) }
        set { defaults.set(newValue, forKey: Key.adjustFrequency) }
    }

    var halfWidthPunctuation: Bool {
        get { defaults.bool(forKey: Key.halfWidthPunctuation) }
        set { defaults.set(newValue, forKey: Key.halfWidthPunctuation) }
    }

    var autoCommitUniqueFourth: Bool {
        get { defaults.bool(forKey: Key.autoCommitUniqueFourth) }
        set { defaults.set(newValue, forKey: Key.autoCommitUniqueFourth) }
    }

    var topCommitFifth: Bool {
        get { defaults.bool(forKey: Key.topCommitFifth) }
        set { defaults.set(newValue, forKey: Key.topCommitFifth) }
    }

    var shiftToggle: Bool {
        get { defaults.bool(forKey: Key.shiftToggle) }
        set { defaults.set(newValue, forKey: Key.shiftToggle) }
    }
}
