// 海峰五笔 macOS 输入法：程序入口。
//
// 平时由系统的输入法服务启动，建立 IMKServer 后进入事件循环。
// 在终端里带参数运行时只做注册工作：
//   --install    向系统注册本输入法，并启用 86、98 两个输入模式
//   --uninstall  停用两个输入模式（删除程序包后注销重新登录即彻底移除）
//   --selftest   读入两份码表并查几个编码，供构建时检查

import Carbon
import Cocoa
import InputMethodKit

let bundleID = Bundle.main.bundleIdentifier ?? "com.haifengwubi.inputmethod.HaifengWubi"
let modeIDs = ["\(bundleID).86", "\(bundleID).98"]

func installedSources() -> [TISInputSource] {
    let filter = [kTISPropertyBundleID as String: bundleID] as CFDictionary
    guard let list = TISCreateInputSourceList(filter, true)?.takeRetainedValue() else { return [] }
    return list as! [TISInputSource]
}

func sourceID(_ source: TISInputSource) -> String {
    guard let raw = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else { return "" }
    return Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
}

func install() -> Int32 {
    let status = TISRegisterInputSource(Bundle.main.bundleURL as CFURL)
    if status != noErr {
        print("注册失败，错误码 \(status)。")
        return 1
    }
    var enabled = 0
    for source in installedSources() where modeIDs.contains(sourceID(source)) {
        if TISEnableInputSource(source) == noErr { enabled += 1 }
    }
    if enabled == modeIDs.count {
        print("已注册，并启用了“海峰五笔86”“海峰五笔98”。可在菜单栏的输入法菜单里选用。")
    } else {
        print("已注册。如果输入法菜单里还没有海峰五笔，请注销后重新登录，再到“系统设置 → 键盘 → 文字输入 → 编辑”里添加。")
    }
    return 0
}

func uninstall() -> Int32 {
    for source in installedSources() {
        TISDisableInputSource(source)
    }
    print("已停用海峰五笔。删除 ~/Library/Input Methods/HaifengWubi.app 后注销重新登录，即可彻底移除。")
    return 0
}

func selftest() -> Int32 {
    let probes = [("86", "itxu", "海"), ("86", "ggtt", "五笔"), ("98", "itxy", "海"), ("98", "ggte", "五笔")]
    var failed = false
    for version in ["86", "98"] {
        print("\(version) 版：\(CodeTables.table(version).lineCount) 行")
    }
    for (version, code, word) in probes {
        let found = CodeTables.table(version).candidates(for: code)
        let ok = found.contains(word)
        if !ok { failed = true }
        print("\(version) \(code) → \(found.prefix(5).joined(separator: " "))\(ok ? "" : "（缺 \(word)）")")
    }
    return failed ? 1 : 0
}

let arguments = CommandLine.arguments
if arguments.contains("--selftest") { exit(selftest()) }
if arguments.contains("--install") { exit(install()) }
if arguments.contains("--uninstall") { exit(uninstall()) }

let connectionName = Bundle.main.infoDictionary?["InputMethodConnectionName"] as? String
    ?? "HaifengWubi_1_Connection"
guard let server = IMKServer(name: connectionName, bundleIdentifier: bundleID) else {
    NSLog("海峰五笔：无法建立输入法服务")
    exit(1)
}

let application = NSApplication.shared
withExtendedLifetime(server) {
    application.run()
}
