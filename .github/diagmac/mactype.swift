// 临时：在真的 macOS 上，用真的输入法服务打字。查完就删，不并进 main。
// mactype self            开一个自己的窗口（系统的文本框），切到海峰五笔，逐项打字核对
// mactype keys "按键"     把按键交给最前面的程序
// mactype current|select  看现在的输入法；切到海峰五笔
import Carbon
import Cocoa
import IOKit
import IOKit.hidsystem

var modeID = "com.haifengwubi.inputmethod.HaifengWubi.wubi"

func sourceID(_ s: TISInputSource) -> String {
    guard let raw = TISGetInputSourceProperty(s, kTISPropertyInputSourceID) else { return "?" }
    return Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
}
func current() -> String { sourceID(TISCopyCurrentKeyboardInputSource().takeRetainedValue()) }
func find(_ id: String, all: Bool) -> TISInputSource? {
    let filter = [kTISPropertyInputSourceID as String: id] as CFDictionary
    return (TISCreateInputSourceList(filter, all)?.takeRetainedValue() as? [TISInputSource])?.first
}
func enabled(_ s: TISInputSource) -> Bool {
    guard let raw = TISGetInputSourceProperty(s, kTISPropertyInputSourceIsEnabled) else { return false }
    return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(raw).takeUnretainedValue())
}
func select() -> OSStatus {
    guard let s = find(modeID, all: true) else { return -1 }
    if !enabled(s) { print("启用：\(TISEnableInputSource(s))，现在\(enabled(s) ? "已" : "未")启用") }
    return TISSelectInputSource(s)
}
/// 启用系统自带的输入法：先启用它所属的程序，再启用输入模式
func enable(_ id: String) {
    let parent = id.split(separator: ".").dropLast().joined(separator: ".")
    for one in [parent, id] {
        guard let s = find(one, all: true) else { print("没有 \(one)"); continue }
        print("启用 \(one)：\(TISEnableInputSource(s))")
        usleep(300_000)
    }
}
/// 逐键记下文本框里的字；正在打、还没有上屏的部分放在 [ ] 里
let probes = [
    "g{BS}",
    "g{SP}", "khlg", "iOS", "iOS{SP}", "iOS{ENTER}", "macOS", "macOS{SP}", "mRNA{ENTER}", "iPhone", "iPhone{SP}", "iPhone{ENTER}", "iPgg{SP}",
    "khlgC", "khlgC{SP}", "khlgC{ENTER}", "vbA", "vbA{SP}", "vbA{ENTER}", "gO{SP}", "Abc", "Abc{SP}", "Abc{ENTER}", "ABC", "Python{SP}", "Word{SP}g{SP}",
    "{CAPS}abc{CAPS}g{SP}", "m{CAPS}rna{CAPS}g{SP}", "khlg{CAPS}c{CAPS}", "iOS,", "iOS1", "iO{BS}", "iO{BS}{BS}", "vb!", "vb/", "vb@", "vb+", "19.6", "g{SP}.", "vb9",
]

let keyCodes: [(Character, Character, UInt16)] = [
    ("a", "A", 0), ("s", "S", 1), ("d", "D", 2), ("f", "F", 3), ("h", "H", 4), ("g", "G", 5), ("z", "Z", 6), ("x", "X", 7),
    ("c", "C", 8), ("v", "V", 9), ("b", "B", 11), ("q", "Q", 12), ("w", "W", 13), ("e", "E", 14), ("r", "R", 15), ("y", "Y", 16),
    ("t", "T", 17), ("o", "O", 31), ("u", "U", 32), ("i", "I", 34), ("p", "P", 35), ("l", "L", 37), ("j", "J", 38), ("k", "K", 40),
    ("n", "N", 45), ("m", "M", 46),
    ("1", "!", 18), ("2", "@", 19), ("3", "#", 20), ("4", "$", 21), ("6", "^", 22), ("5", "%", 23), ("9", "(", 25), ("7", "&", 26),
    ("8", "*", 28), ("0", ")", 29), ("=", "+", 24), ("-", "_", 27), ("]", "}", 30), ("[", "{", 33), ("'", "\"", 39), (";", ":", 41),
    ("\\", "|", 42), (",", "<", 43), ("/", "?", 44), (".", ">", 47), ("`", "~", 50), (" ", " ", 49),
]
let keypad: [Character: UInt16] = [".": 65, "0": 82, "1": 83, "2": 84, "3": 85, "4": 86, "5": 87, "6": 88, "7": 89, "8": 91, "9": 92]

let source = CGEventSource(stateID: .hidSystemState)
var caps = false
let gap: UInt32 = 25_000

func post(_ code: UInt16, _ down: Bool, _ flags: CGEventFlags) {
    guard let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down) else { return }
    e.flags = flags
    e.post(tap: .cghidEventTap)
    usleep(gap)
}
func setCaps(_ on: Bool) {
    var connect: io_connect_t = 0
    let service = IOServiceGetMatchingService(kIOMasterPortDefault, IOServiceMatching(kIOHIDSystemClass))
    if IOServiceOpen(service, mach_task_self_, UInt32(kIOHIDParamConnectType), &connect) == KERN_SUCCESS {
        IOHIDSetModifierLockState(connect, Int32(kIOHIDCapsLockState), on)
        IOServiceClose(connect)
    }
    IOObjectRelease(service)
    usleep(gap)
    post(57, true, on ? .maskAlphaShift : [])
    caps = on
}
func type(_ keys: String) {
    var rest = Substring(keys)
    while let ch = rest.popFirst() {
        let base: CGEventFlags = caps ? .maskAlphaShift : []
        if ch == "{", let end = rest.firstIndex(of: "}"), end != rest.startIndex {
            let name = String(rest[..<end])
            rest = rest[rest.index(after: end)...]
            switch name {
            case "SP": post(49, true, base); post(49, false, base)
            case "BS": post(51, true, base); post(51, false, base)
            case "ENTER": post(36, true, base); post(36, false, base)
            case "ESC": post(53, true, base); post(53, false, base)
            case "SHIFT": post(56, true, base.union(.maskShift)); post(56, false, base)
            case "CAPS": setCaps(!caps)
            default:
                if name.count == 2, let d = name.last, let code = keypad[d] {
                    post(code, true, base.union(.maskNumericPad)); post(code, false, base.union(.maskNumericPad))
                }
            }
            continue
        }
        guard let key = keyCodes.first(where: { $0.0 == ch || $0.1 == ch }) else { continue }
        let shifted = ch != key.0
        if shifted { post(56, true, base.union(.maskShift)) }
        let flags = shifted ? base.union(.maskShift) : base
        post(key.2, true, flags); post(key.2, false, flags)
        if shifted { post(56, false, base) }
    }
}

let cases: [(String, String)] = [
    ("g ", "一"), ("khlgg ", "中国一"), ("ylyi", "为"), ("g{BS}", ""), ("g{ESC}", ""), ("g{ENTER}", "g"),
    ("{SHIFT}abc,.{SHIFT}g ", "abc,.一"), ("{CAPS}abc{CAPS}g ", "ABC一"), ("{CAPS}ab,cd.{CAPS}g ,", "AB,CD.一，"),
    ("{CAPS}a!?:;\"'<>$^_\\/[]{CAPS}vb!", "A!?:;\"'<>$^_\\/[]好！"), ("vb{CAPS},{CAPS}g ", "好,一"), ("vb{CAPS};'{CAPS}g ", "好;'一"),
    ("vb{CAPS}1{CAPS}g ", "好一"), ("iP{CAPS}ad.{CAPS}g ", "iPAD.一"),
    ("iOS", "[iOS]"), ("iOS g ", "iOS一"), ("iPhone g ", "iPhone一"), ("Python g ", "Python一"), ("macOS{ENTER}g ", "macOS一"),
    ("iPhone15", "iPhone15"), ("iOS{K1}{K7}{K.}{K2}", "iOS17.2"), ("GPT4.5", "GPT4.5"), ("Word,g ", "Word，一"), ("Wi-Fi g ", "Wi-Fi一"),
    ("gO{BS} ", "一"), ("aabqG{BS}{BS}{BS}{BS}{BS}g ", "一"), ("G{BS}g ", "一"), ("iPhone{ESC}g ", "一"), ("iPad{SHIFT}pro{SHIFT}g ", "iPadpro一"),
    ("m{CAPS}rna{CAPS}g ", "mRNA一"), ("xtgxC g ", "维生素C一"), ("xtgx{CAPS}c{CAPS}g ", "维生素C一"), ("aabqG g ", "aabqG一"),
    ("19.6", "19.6"), ("{K1}{K9}{K.}{K6}", "19.6"), ("{K.}{K5}", ".5"), ("12:30", "12:30"), ("g .", "一。"),
    ("vb!", "好！"), ("vb$", "好￥"), ("vb/", "好/"), ("vb@", "好@"), ("vb{K.}", "好."), ("<<>>", "《〈〉》"),
]

var probing = false
/// 把一串按键拆成一个一个的键
func split(_ keys: String) -> [String] {
    var out: [String] = [], rest = Substring(keys)
    while let ch = rest.popFirst() {
        if ch == "{", let end = rest.firstIndex(of: "}"), end != rest.startIndex {
            out.append("{" + rest[..<end] + "}")
            rest = rest[rest.index(after: end)...]
        } else { out.append(String(ch)) }
    }
    return out
}

final class Delegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var view: NSTextView!
    func applicationDidFinishLaunching(_ n: Notification) {
        window = NSWindow(contentRect: NSRect(x: 200, y: 300, width: 600, height: 300), styleMask: [.titled], backing: .buffered, defer: false)
        window.title = "打字测试"
        let scroll = NSTextView.scrollableTextView()
        view = (scroll.documentView as! NSTextView)
        view.isRichText = false
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticSpellingCorrectionEnabled = false
        view.isAutomaticTextReplacementEnabled = false
        view.isAutomaticTextCompletionEnabled = false
        view.font = NSFont.systemFont(ofSize: 24)
        window.contentView = scroll
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(view)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.global().async { self.run() }
    }
    /// 文本框里的字，还没有上屏的放在 [ ] 里
    func shown() -> String {
        DispatchQueue.main.sync {
            let all = view.string as NSString, m = view.markedRange()
            guard m.location != NSNotFound, m.length > 0 else { return all as String }
            return all.substring(to: m.location) + "[" + all.substring(with: m) + "]" + all.substring(from: NSMaxRange(m))
        }
    }
    func run() {
        sleep(2)
        print("可以发按键：\(CGPreflightPostEventAccess())")
        for i in 0..<10 {
            let state = DispatchQueue.main.sync { () -> String in
                if current() != modeID { return "切换 \(select())" }
                return "已切换"
            }
            sleep(1)
            let now = DispatchQueue.main.sync { "\(current()) 前台 \(NSApp.isActive) 窗口 \(self.window.isKeyWindow)" }
            print("第 \(i + 1) 次：\(state)，现在 \(now)")
            if now.hasPrefix(modeID) { break }
        }
        if probing {
            for keys in probes {
                DispatchQueue.main.sync { self.view.string = "" }
                var trace: [String] = []
                for key in split(keys) {
                    type(key)
                    usleep(250_000)
                    trace.append(shown())
                }
                print("\(keys)　\(trace.joined(separator: " → "))")
                if trace.last?.contains("[") == true {
                    let name = keys.replacingOccurrences(of: "{", with: "_").replacingOccurrences(of: "}", with: "_").replacingOccurrences(of: "/", with: "slash")
                    let p = Process()
                    p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                    p.arguments = ["-x", "shots/\(modeID.split(separator: ".").last!)-\(name).png"]
                    try? p.run(); p.waitUntilExit()
                }
                if caps { setCaps(false) }
                type("{ESC}{ESC}")
                usleep(150_000)
            }
            fflush(stdout)
            exit(0)
        }
        var failed = 0
        for (keys, expected) in cases {
            DispatchQueue.main.sync { self.view.string = "" }
            type(keys)
            usleep(500_000)
            let got = shown()
            if got != expected { failed += 1 }
            print("\(got == expected ? "通过" : "失败")　\(keys) 出“\(got)”\(got == expected ? "" : "，应该是“\(expected)”")")
            if caps { setCaps(false) }
            type("{ESC}")
        }
        print("失败 \(failed) 项")
        fflush(stdout)
        exit(failed == 0 ? 0 : 1)
    }
}

setvbuf(stdout, nil, _IOLBF, 0)
let args = CommandLine.arguments
switch args.count > 1 ? args[1] : "" {
case "current": print(current())
case "select": print("切换：\(select())"); usleep(500_000); print(current())
case "keys": type(args[2]); usleep(300_000); if caps { setCaps(false) }
case "enable": enable(args[2]); if args.count > 3 { sleep(UInt32(args[3])!) }
case "click":
    let at = CGPoint(x: Double(args[2])!, y: Double(args[3])!)
    for t in [CGEventType.mouseMoved, .leftMouseDown, .leftMouseUp] {
        CGEvent(mouseEventSource: source, mouseType: t, mouseCursorPosition: at, mouseButton: .left)?.post(tap: .cghidEventTap)
        usleep(200_000)
    }
case "save": post(1, true, .maskCommand); post(1, false, .maskCommand)
case "list":
    func flag(_ s: TISInputSource, _ k: CFString) -> String {
        guard let raw = TISGetInputSourceProperty(s, k) else { return "无" }
        return CFBooleanGetValue(Unmanaged<CFBoolean>.fromOpaque(raw).takeUnretainedValue()) ? "是" : "否"
    }
    for s in (TISCreateInputSourceList(nil, true)?.takeRetainedValue() as? [TISInputSource]) ?? [] where sourceID(s).contains("aifeng") {
        print(sourceID(s), "可启用", flag(s, kTISPropertyInputSourceIsEnableCapable), "已启用", flag(s, kTISPropertyInputSourceIsEnabled),
              "可选用", flag(s, kTISPropertyInputSourceIsSelectCapable), "在用", flag(s, kTISPropertyInputSourceIsSelected))
    }
case "self", "probe":
    if args[1] == "probe" { probing = true; modeID = args[2] }
    let app = NSApplication.shared
    let delegate = Delegate()
    app.setActivationPolicy(.regular)
    app.delegate = delegate
    app.run()
default: print("用法见文件开头"); exit(2)
}
