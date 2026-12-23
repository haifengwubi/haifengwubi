// 海峰五笔 macOS 输入法：程序入口。
//
// 平时由系统的输入法服务启动，建立 IMKServer 后进入事件循环。
// 从输入法文件夹以外的地方（例如解压在“下载”里）双击打开时，把自己装进 ~/Library/Input Methods，
// 见 SelfInstall.swift。
// 在终端里带参数运行时只做注册工作：
//   --install    向系统注册本输入法，启用输入模式，并尽量切换过去（86、98 方案在设置里选）
//   --status     列出系统里登记的海峰五笔输入模式及其状态
//   --uninstall  停用海峰五笔（删除程序包后注销重新登录即彻底移除）
//   --selftest   读入 86、98 两份码表，核对三档词库的条数并查几个编码，供构建时检查
//   --typetest   造一个假的输入框真的打字，核对上屏的字（构建时用，见 TypeTest.swift）
//   --selftest-upgraded  从旧版升级以后，核对设置、自定义短语、调频记录都还读得出（构建时用，用户数据由 macos.yml 事先放好）
//   --self-install  把这一份装进 ~/Library/Input Methods 并注册（与双击安装相同，只是不弹窗）

import Carbon
import Cocoa
import InputMethodKit

let bundleID = Bundle.main.bundleIdentifier ?? "com.haifengwubi.inputmethod.HaifengWubi"
let modeIDs = ["\(bundleID).wubi"]
/// 早期测试版的两个输入模式（86、98 分开），安装新版时停用。
let legacyModeIDs = ["\(bundleID).86", "\(bundleID).98"]

func sourceID(_ source: TISInputSource) -> String {
    guard let raw = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else { return "" }
    return Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
}

func boolProperty(_ source: TISInputSource, _ key: CFString) -> Bool {
    guard let raw = TISGetInputSourceProperty(source, key) else { return false }
    return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(raw).takeUnretainedValue())
}

/// 系统里登记的海峰五笔输入模式（现在只有一个）。
func modeSources() -> [(String, TISInputSource)] {
    guard let list = TISCreateInputSourceList(nil, true)?.takeRetainedValue() as? [TISInputSource] else { return [] }
    var found: [String: TISInputSource] = [:]
    for source in list {
        let id = sourceID(source)
        if modeIDs.contains(id) { found[id] = source }
    }
    return modeIDs.compactMap { id in found[id].map { (id, $0) } }
}

func describe(_ source: TISInputSource) -> String {
    let enabled = boolProperty(source, kTISPropertyInputSourceIsEnabled) ? "已启用" : "未启用"
    let selected = boolProperty(source, kTISPropertyInputSourceIsSelected) ? "，当前使用中" : ""
    return enabled + selected
}

func status() -> Int32 {
    print("程序位置：\(Bundle.main.bundlePath)")
    let sources = modeSources()
    if sources.isEmpty {
        print("系统里还没有登记海峰五笔的输入模式。")
        return 1
    }
    for (id, source) in sources { print("\(id)：\(describe(source))") }
    return 0
}

/// 海峰五笔的输入模式里，有没有一个正在使用
func modeInUse() -> Bool {
    modeSources().contains { boolProperty($0.1, kTISPropertyInputSourceIsSelected) }
}

/// 切换到海峰五笔。刚注册、刚启用的输入模式，系统有时要过一会儿才肯切换；
/// 从“终端”这类没有窗口的程序里切换，系统也可能不答应。所以多试几次，不成也不算出错。
func selectFirstMode() -> Bool {
    for attempt in 0..<5 {
        if attempt > 0 { Thread.sleep(forTimeInterval: 0.4) }
        guard let (_, source) = modeSources().first,
              boolProperty(source, kTISPropertyInputSourceIsSelectCapable) else { continue }
        if TISSelectInputSource(source) == noErr { return true }
    }
    return false
}

func install() -> Int32 {
    print("程序位置：\(Bundle.main.bundlePath)")
    let status = TISRegisterInputSource(Bundle.main.bundleURL as CFURL)
    print(status == noErr ? "向系统注册：成功" : "向系统注册：失败，错误码 \(status)")
    if status != noErr { return 1 }

    let sources = modeSources()
    if sources.isEmpty {
        print("系统暂时还没列出海峰五笔的输入模式。请注销后重新登录，再到“\(inputSourcesSettingsPath)”里点“+”，在简体中文下添加。")
        return 0
    }
    for (id, source) in sources where !boolProperty(source, kTISPropertyInputSourceIsEnabled) {
        let result = TISEnableInputSource(source)
        print("启用 \(id)：\(result == noErr ? "成功" : "失败，错误码 \(result)")")
    }
    if !modeInUse() { _ = selectFirstMode() }
    if let list = TISCreateInputSourceList(nil, true)?.takeRetainedValue() as? [TISInputSource] {
        for source in list where legacyModeIDs.contains(sourceID(source)) && boolProperty(source, kTISPropertyInputSourceIsEnabled) {
            let result = TISDisableInputSource(source)
            print("停用旧版的 \(sourceID(source))：\(result == noErr ? "成功" : "失败，错误码 \(result)")")
        }
    }
    for (id, source) in modeSources() { print("\(id)：\(describe(source))") }
    if modeInUse() {
        print("装好了，现在用的就是“海峰五笔”。86、98 方案和词库在“海峰五笔设置…”里选。")
    } else {
        print("装好了。请在菜单栏的输入法菜单里选“海峰五笔”；86、98 方案和词库在“海峰五笔设置…”里选。如果菜单里没有，请注销后重新登录。")
    }
    return 0
}

func uninstall() -> Int32 {
    for (id, source) in modeSources() {
        let result = TISDisableInputSource(source)
        print("停用 \(id)：\(result == noErr ? "成功" : "失败，错误码 \(result)")")
    }
    if let list = TISCreateInputSourceList(nil, true)?.takeRetainedValue() as? [TISInputSource] {
        for source in list where legacyModeIDs.contains(sourceID(source)) && boolProperty(source, kTISPropertyInputSourceIsEnabled) {
            let result = TISDisableInputSource(source)
            print("停用旧版的 \(sourceID(source))：\(result == noErr ? "成功" : "失败，错误码 \(result)")")
        }
    }
    print("删除 ~/Library/Input Methods/HaifengWubi.app 后注销重新登录，即可彻底移除。")
    return 0
}

func selftest() -> Int32 {
    let probes = [("86", "itxu", "海"), ("86", "ggtt", "五笔"), ("98", "itxy", "海"), ("98", "ggte", "五笔"),
                  ("86", "wvcy", "\u{2ADD}\u{0338}"), ("98", "wvcy", "\u{2ADD}\u{0338}")]
    var failed = false
    // 各档条数须与主码表一致：无词库只留单字，小词库 18,234 条词组，中词库 72,034 条，大词库 168,654 条；小词库起另有符号词组 ⫝̸ 两条（oitk、wvcy）
    let expected: [String: [Int]] = ["86": [121_680, 139_916, 193_716, 290_336], "98": [126_867, 145_103, 198_903, 295_523]]
    for version in ["86", "98"] {
        let table = CodeTables.table(version)
        let counts = Lexicon.menuOrder.map { table.count(lexicon: $0) }
        let ok = counts == expected[version]!
        if !ok { failed = true }
        print("\(version) 版：\(table.lineCount) 行；无词库、小词库、中词库、大词库各 \(counts.map(String.init).joined(separator: "、")) 条\(ok ? "" : "（不对）")")
    }
    for (version, code, word) in probes {
        let found = CodeTables.table(version).candidates(for: code)
        let ok = found.contains(word)
        if !ok { failed = true }
        print("\(version) \(code) → \(found.prefix(5).joined(separator: " "))\(ok ? "" : "（缺 \(word)）")")
    }
    for version in ["86", "98"] {
        let table = CodeTables.table(version)
        let none = table.candidates(for: "ggtt", lexicon: .none)
        let small = table.candidates(for: "aaaa", lexicon: .small)
        let medium = table.candidates(for: "aaaa", lexicon: .medium)
        let large = table.candidates(for: "aaaa", lexicon: .large)
        // 四档依次完全包含：较小一档的候选按原先后出现在较大一档里
        let ok = none.allSatisfy { $0.count == 1 } && !small.contains("恭恭敬敬") && medium.contains("恭恭敬敬")
            && !medium.contains("茉莉花茶") && large.contains("茉莉花茶")
            && Array(medium.filter { small.contains($0) }) == small && Array(large.filter { medium.contains($0) }) == medium
        if !ok { failed = true }
        print("\(version) 分档：无词库 ggtt → \(none.prefix(3).joined(separator: " "))；大词库 aaaa → \(large.prefix(4).joined(separator: " "))\(ok ? "" : "（不对）")")
    }
    // Z 键万能查询
    for version in ["86", "98"] {
        let table = CodeTables.table(version)
        let hai = table.wildcard("itzu").contains { $0.word == "海" && $0.code == "itxu" }
        let first = table.wildcard("z").first
        let capped = table.wildcard("zzzz").count
        let ok = hai && first?.word == "工" && first?.code == "a" && capped == 300
        if !ok { failed = true }
        let firstText = first.map { "\($0.word)（\($0.code)）" } ?? "无"
        let verdict = ok ? "" : "（不对）"
        print("\(version) 万能键：itzu 查到海（itxu）\(hai)；单打 z 首个 \(firstText)；zzzz 列 \(capped) 个\(verdict)")
    }
    // 附加数据：字集、联想词表、自定义短语解析
    let tghz = CharsetFilter.shared.tghzCount, gbk = CharsetFilter.shared.gbkCount, words = Associations.shared.wordCount
    print("通用规范汉字 \(tghz) 字，GBK 汉字 \(gbk) 字，联想词 \(words) 个")
    if tghz != 8105 || gbk < 20000 || words != 168_654 { failed = true }
    let filterOK = CharsetFilter.shared.allows("中国", .tghz) && !CharsetFilter.shared.allows("\u{20000}", .tghz)
        && CharsetFilter.shared.allows("\u{20000}", .all) && CharsetFilter.shared.allows("，", .gbk)
    print("字符集过滤：\(filterOK ? "正常" : "出错")")
    if !filterOK { failed = true }
    let assoc = Associations.shared.lookup("中", limit: 5, charset: .all)
    let assocLarge = Associations.shared.lookup("茉莉", limit: 20, charset: .all, lexicon: .large)
    let assocMedium = Associations.shared.lookup("茉莉", limit: 20, charset: .all, lexicon: .medium)
    print("联想 茉莉 → 中词库 \(assocMedium.joined(separator: " "))；大词库 \(assocLarge.joined(separator: " "))")
    if !assocLarge.contains("茉莉花茶") || assocMedium.contains("茉莉花茶") { failed = true }
    let assocSmall = Associations.shared.lookup("中", limit: 5000, charset: .all, lexicon: .small)
    let assocMediumAll = Associations.shared.lookup("中", limit: 5000, charset: .all, lexicon: .medium)
    print("联想 中：小词库 \(assocSmall.count) 个，中词库 \(assocMediumAll.count) 个")
    if assocSmall.isEmpty || assocSmall.count >= assocMediumAll.count { failed = true }
    print("联想 中 → \(assoc.joined(separator: " "))")
    if assoc.isEmpty || !assoc.allSatisfy({ $0.hasPrefix("中") && $0.count > 1 }) { failed = true }
    let parsed = CustomPhrases.parse("# 说明\nhfwb 海峰五笔\nqm\t孙\\n海峰\nbad\nTOOLONG x\n")
    let parseOK = parsed.count == 2 && parsed["hfwb"] == ["海峰五笔"] && parsed["qm"] == ["孙\n海峰"]
    print("自定义短语解析：\(parseOK ? "正常" : "出错 \(parsed)")")
    if !parseOK { failed = true }
    // 书名号的层次：与 Windows 版的自检用同一组用例
    func marks(_ keys: String) -> String {
        var titles = TitleMarks()
        return keys.map { $0 == "<" ? titles.open() : titles.close() }.joined()
    }
    let titles = ["<>", "<<>>", "<<<>>>", "><<>>", "<><>"].map(marks)
    let titlesOK = titles == ["《》", "《〈〉》", "《〈〈〉〉》", "》《〈〉》", "《》《》"]
    print("书名号的层次：\(titles.joined(separator: " "))\(titlesOK ? "" : "（不对）")")
    if !titlesOK { failed = true }
    // 从 10.0.0 升级：调频记录里有大词库已经去掉的词（薄型气缸）时，平安跳过，别的词照样按次数排
    let agrr = CodeTables.table("86").candidates(for: "agrr", lexicon: .large)
    let oldCounts = ["agrr\t薄型气缸": 9, "agrr\t菌斑控制": 3]
    let reordered = UserFrequency.reorder(agrr, code: "agrr", counts: oldCounts)
    let skipped = !agrr.contains("薄型气缸") && !reordered.contains("薄型气缸")
    let expectedOrder = ["菌斑控制"] + agrr.filter { $0 != "菌斑控制" }
    let skipOK = skipped && Array(agrr.prefix(3)) == ["七折", "牙列缺损", "菌斑控制"] && reordered == expectedOrder
    print("调频记录里有已去掉的词：agrr → \(reordered.prefix(4).joined(separator: " "))\(skipOK ? "" : "（不对）")")
    if !skipOK { failed = true }
    return failed ? 1 : 0
}

/// 从旧版升级以后，用户的东西都还读得出。
func selftestUpgraded() -> Int32 {
    let s = Settings.shared
    let settingsOK = s.scheme == "98" && s.lexicon == .large && s.pageSize == 7 && s.associations
    print("设置：方案 \(s.scheme)，词库 \(s.lexicon)，每页 \(s.pageSize) 个，联想词语 \(s.associations)\(settingsOK ? "" : "（不对）")")
    let phrases = CustomPhrases.shared.phrases(for: "hfwb")
    let phrasesOK = phrases == ["海峰五笔"]
    print("自定义短语 hfwb：\(phrases.joined(separator: " "))\(phrasesOK ? "" : "（不对）")")
    // 记录里薄型气缸 9 次（大词库已经去掉），菌斑控制 3 次
    let agrr = CodeTables.table("86").candidates(for: "agrr", lexicon: .large)
    let reordered = UserFrequency.shared.reorder(agrr, code: "agrr", version: "86")
    let frequencyOK = reordered == ["菌斑控制"] + agrr.filter { $0 != "菌斑控制" } && !reordered.contains("薄型气缸")
    print("调频记录 agrr：\(reordered.prefix(4).joined(separator: " "))\(frequencyOK ? "" : "（不对）")")
    return settingsOK && phrasesOK && frequencyOK ? 0 : 1
}

let arguments = CommandLine.arguments
if arguments.contains("--selftest-upgraded") { exit(selftestUpgraded()) }
if arguments.contains("--selftest") { exit(selftest()) }
if arguments.contains("--typetest") { exit(typetest()) }
if arguments.contains("--install") { exit(install()) }
if arguments.contains("--status") { exit(status()) }
if arguments.contains("--uninstall") { exit(uninstall()) }
if arguments.contains("--self-install") { exit(selfInstall(interactive: false)) }
// 从“下载”等文件夹双击打开：不当输入法运行，而是安装
if !runningFromInputMethodsFolder() { exit(selfInstall(interactive: true)) }

let connectionName = Bundle.main.infoDictionary?["InputMethodConnectionName"] as? String
    ?? "HaifengWubi_1_Connection"
guard let server = IMKServer(name: connectionName, bundleIdentifier: bundleID) else {
    NSLog("海峰五笔：无法建立输入法服务")
    exit(1)
}

let application = NSApplication.shared
application.setActivationPolicy(.accessory)
withExtendedLifetime(server) {
    application.run()
}
