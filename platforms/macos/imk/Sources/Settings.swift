// 设置：存在本输入法自己的偏好设置里，改动立即生效。各项含义与 Windows 版相同。

import Foundation

enum CandidateOrientation: String {
    case horizontal
    case vertical
}

enum SwitchKey: String {
    case shift
    case control
    case none
}

enum CandidateTheme: String {
    case system
    case light
    case dark
}

/// 词库档位：无词库（只出单字）、小词库、中词库、大词库，依次完全包含。
/// 原始值是存进设置里的数，沿用旧版（0 无词库、1 中词库即原标准词库、2 大词库），小词库是新加的 3。
enum Lexicon: Int {
    case none = 0
    case medium = 1
    case large = 2
    case small = 3

    /// 设置窗口里的排列顺序
    static let menuOrder: [Lexicon] = [.none, .small, .medium, .large]

    /// 与码表里每条的档位比较的上限：0 单字，1 小词库，2 中词库，3 大词库
    var maxLevel: UInt8 {
        switch self {
        case .none: return 0
        case .small: return 1
        case .medium: return 2
        case .large: return 3
        }
    }

    /// 联想词语列到哪一档：无词库按中词库列（与旧版相同）
    var associationLevel: UInt8 { self == .none ? 2 : maxLevel }
}

enum Charset: String {
    case all       // 全部汉字（十万多字）
    case gbk       // GBK 汉字
    case tghz      // 通用规范汉字（8105 字）
}

final class Settings {
    static let shared = Settings()

    static let fontSizes = [12, 13, 14, 15, 16, 18, 20, 22, 24, 28]
    static let pageSizes = [3, 4, 5, 6, 7, 8, 9]

    private enum Key {
        static let scheme = "scheme"
        static let lexicon = "lexicon"
        static let orientation = "candidateOrientation"
        static let fontSize = "candidateFontSize"
        static let fontName = "candidateFontName"
        static let pageSize = "candidatePageSize"
        static let theme = "candidateTheme"
        static let switchKey = "switchKey"
        static let shiftToggle = "shiftToggle"            // 旧版的“单按 Shift 切换”，只用来迁移
        static let switchCommitsCode = "switchCommitsCode"
        static let enterClears = "enterClears"
        static let halfWidthPunctuation = "halfWidthPunctuation"
        static let semicolonQuoteSelect = "semicolonQuoteSelect"
        static let autoCommitUniqueFourth = "autoCommitUniqueFourth"
        static let topCommitFifth = "topCommitFifth"
        static let emptyAutoClear = "emptyAutoClear"
        static let emptyBeep = "emptyBeep"
        static let codeHints = "codeHints"
        static let wildcardZ = "wildcardZ"
        static let charset = "charset"
        static let adjustFrequency = "adjustFrequency"
        static let associations = "associations"
        static let customPhrases = "customPhrases"
    }

    private let defaults = UserDefaults.standard

    private init() {
        defaults.register(defaults: [
            Key.scheme: "86",
            Key.lexicon: Lexicon.medium.rawValue,
            Key.orientation: CandidateOrientation.horizontal.rawValue,
            Key.fontSize: 16,
            Key.fontName: "",
            Key.pageSize: 5,
            Key.theme: CandidateTheme.system.rawValue,
            Key.switchCommitsCode: true,
            Key.enterClears: false,
            Key.halfWidthPunctuation: false,
            Key.semicolonQuoteSelect: false,
            Key.autoCommitUniqueFourth: true,
            Key.topCommitFifth: true,
            Key.emptyAutoClear: false,
            Key.emptyBeep: false,
            Key.codeHints: false,
            Key.wildcardZ: true,
            Key.charset: Charset.all.rawValue,
            Key.adjustFrequency: true,       // 默认调频：常用的候选往前排，从不改选的词序不受影响
            Key.associations: false,
            Key.customPhrases: true,
        ])
    }

    /// 五笔方案："86" 或 "98"，默认 86。
    var scheme: String {
        get { defaults.string(forKey: Key.scheme) == "98" ? "98" : "86" }
        set { defaults.set(newValue == "98" ? "98" : "86", forKey: Key.scheme) }
    }

    var lexicon: Lexicon {
        get { Lexicon(rawValue: defaults.integer(forKey: Key.lexicon)) ?? .medium }
        set { defaults.set(newValue.rawValue, forKey: Key.lexicon) }
    }

    var orientation: CandidateOrientation {
        get { CandidateOrientation(rawValue: defaults.string(forKey: Key.orientation) ?? "") ?? .horizontal }
        set { defaults.set(newValue.rawValue, forKey: Key.orientation) }
    }

    var fontSize: Int {
        get { Settings.fontSizes.contains(defaults.integer(forKey: Key.fontSize)) ? defaults.integer(forKey: Key.fontSize) : 16 }
        set { defaults.set(newValue, forKey: Key.fontSize) }
    }

    /// 候选字体的字族名，空串表示系统字体。
    var fontName: String {
        get { defaults.string(forKey: Key.fontName) ?? "" }
        set { defaults.set(newValue, forKey: Key.fontName) }
    }

    var pageSize: Int {
        get { Settings.pageSizes.contains(defaults.integer(forKey: Key.pageSize)) ? defaults.integer(forKey: Key.pageSize) : 5 }
        set { defaults.set(newValue, forKey: Key.pageSize) }
    }

    var theme: CandidateTheme {
        get { CandidateTheme(rawValue: defaults.string(forKey: Key.theme) ?? "") ?? .system }
        set { defaults.set(newValue.rawValue, forKey: Key.theme) }
    }

    /// 中英切换键。旧版只有“单按 Shift 切换”开关，关掉过的用户迁移为“不用”。
    var switchKey: SwitchKey {
        get {
            if let raw = defaults.string(forKey: Key.switchKey), let key = SwitchKey(rawValue: raw) { return key }
            if defaults.object(forKey: Key.shiftToggle) != nil, !defaults.bool(forKey: Key.shiftToggle) { return .none }
            return .shift
        }
        set { defaults.set(newValue.rawValue, forKey: Key.switchKey) }
    }

    /// 切换中英文时，已打的编码作为英文字母上屏（否则清除）。
    var switchCommitsCode: Bool {
        get { defaults.bool(forKey: Key.switchCommitsCode) }
        set { defaults.set(newValue, forKey: Key.switchCommitsCode) }
    }

    /// 回车清除编码（否则上屏所打的编码字母）。
    var enterClears: Bool {
        get { defaults.bool(forKey: Key.enterClears) }
        set { defaults.set(newValue, forKey: Key.enterClears) }
    }

    var halfWidthPunctuation: Bool {
        get { defaults.bool(forKey: Key.halfWidthPunctuation) }
        set { defaults.set(newValue, forKey: Key.halfWidthPunctuation) }
    }

    /// 分号选第二个候选、引号选第三个。
    var semicolonQuoteSelect: Bool {
        get { defaults.bool(forKey: Key.semicolonQuoteSelect) }
        set { defaults.set(newValue, forKey: Key.semicolonQuoteSelect) }
    }

    var autoCommitUniqueFourth: Bool {
        get { defaults.bool(forKey: Key.autoCommitUniqueFourth) }
        set { defaults.set(newValue, forKey: Key.autoCommitUniqueFourth) }
    }

    var topCommitFifth: Bool {
        get { defaults.bool(forKey: Key.topCommitFifth) }
        set { defaults.set(newValue, forKey: Key.topCommitFifth) }
    }

    var emptyAutoClear: Bool {
        get { defaults.bool(forKey: Key.emptyAutoClear) }
        set { defaults.set(newValue, forKey: Key.emptyAutoClear) }
    }

    var emptyBeep: Bool {
        get { defaults.bool(forKey: Key.emptyBeep) }
        set { defaults.set(newValue, forKey: Key.emptyBeep) }
    }

    /// 逐码提示：打一至三码时接着列出再打一码能出的字词，并标出还差的那一码。
    var codeHints: Bool {
        get { defaults.bool(forKey: Key.codeHints) }
        set { defaults.set(newValue, forKey: Key.codeHints) }
    }

    /// Z 键万能查询：编码里的 z 代任意一个字母，列出相配的字词并标出完整编码。
    var wildcardZ: Bool {
        get { defaults.bool(forKey: Key.wildcardZ) }
        set { defaults.set(newValue, forKey: Key.wildcardZ) }
    }

    var charset: Charset {
        get { Charset(rawValue: defaults.string(forKey: Key.charset) ?? "") ?? .all }
        set { defaults.set(newValue.rawValue, forKey: Key.charset) }
    }

    var adjustFrequency: Bool {
        get { defaults.bool(forKey: Key.adjustFrequency) }
        set { defaults.set(newValue, forKey: Key.adjustFrequency) }
    }

    /// 联想词语：上屏后列出以它开头的常用词。
    var associations: Bool {
        get { defaults.bool(forKey: Key.associations) }
        set { defaults.set(newValue, forKey: Key.associations) }
    }

    var customPhrases: Bool {
        get { defaults.bool(forKey: Key.customPhrases) }
        set { defaults.set(newValue, forKey: Key.customPhrases) }
    }
}

/// 系统里管理输入法的地方：macOS 13 起是“系统设置”，以前叫“系统偏好设置”，页面也不同。
var inputSourcesSettingsPath: String {
    if #available(macOS 13, *) { return "系统设置 → 键盘 → 文字输入 → 编辑" }
    return "系统偏好设置 → 键盘 → 输入法"
}
