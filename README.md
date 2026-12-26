# 海峰五笔

数码时代，延续华夏文脉。海峰五笔 v10 从头重编：86、98 两版都能输入 Unicode 18.0 的十万余汉字；词库四档，从只出单字到近十七万词组；Windows、macOS、Linux 上都是系统原生的输入法。

主页与下载：<https://okuc.net/haifengwubi/>

作者：孙海峰（SUN Haifeng）　·　English: [README.en.md](README.en.md)

## 特点

- **收字**：按 Unicode 18.0 统计，收录汉字、部首和笔画 102,381 个，分属 16 个区段；另收符号 3,607 个，分属 38 个区段。86 与 98 两版字集完全相同。各区段见下文“收字范围”。
- **词库分四档**：无词库（只出单字）、小词库、中词库、大词库，依次完全包含——较小一档的全部条目按原先后出现在较大一档里，同码候选的先后各档一致。
- **小词库**：词组 18,234 条，收最常用的词。
- **中词库**：词组 72,034 条，为默认词库。收通用词和文史哲、计算机写作中的高频词，兼收古今政区、世界地名、人名等专名。
- **大词库**：在中词库的基础上再加 96,620 条词组，共 168,654 条，含全国乡镇级地名，按现实词频排在同码候选中。
- **符号**：可按类别打（如 oitk“数学符号”、tuud“箭头”），也可按中文名称打，名称照词组规则取码，如“左箭头”←、“小于等于”≤、“不属于”∉、“细左上角”┌、“晴”☀，排在同码字词之后、容错码之前。盲文按点位取码（每行一个字母，无点 l、左点 j、右点 h、两点 k），如 ⠁ jlll、⣿ kkkk；平假名、片假名按罗马字取码，不足四码补 l，小写假名前加 x，如 か/カ kall、っ/ッ xtsu。每个符号都在某个编码的前 100 个候选里。
- **上屏顺序**：一至三级简码在前；常用字（3500）与词组同码时按现实频度排；其后依次是其他 GB2312 字、其他 GBK 字、扩展区及部首和兼容字、符号、容错码。
- **系统原生**：装好后出现在系统自己的输入法列表里，切换方式与系统自带输入法相同。

## 收字范围

按 Unicode 18.0 统计，共收单字和符号 105,988 个，分属 54 个区段。

### 汉字、部首和笔画：16 个区段

| 区段 | Unicode 名称 | 码位（U+） | 收录 |
|---|---|---|---:|
| CJK 统一汉字基本区 | CJK Unified Ideographs | 4E00–9FFF | 20,992 |
| CJK 统一汉字扩展 A 区 | CJK Unified Ideographs Extension A | 3400–4DBF | 6,592 |
| CJK 统一汉字扩展 B 区 | CJK Unified Ideographs Extension B | 20000–2A6DF | 42,720 |
| CJK 统一汉字扩展 C 区 | CJK Unified Ideographs Extension C | 2A700–2B73F | 4,160 |
| CJK 统一汉字扩展 D 区 | CJK Unified Ideographs Extension D | 2B740–2B81F | 223 |
| CJK 统一汉字扩展 E 区 | CJK Unified Ideographs Extension E | 2B820–2CEAF | 5,774 |
| CJK 统一汉字扩展 F 区 | CJK Unified Ideographs Extension F | 2CEB0–2EBEF | 7,473 |
| CJK 统一汉字扩展 G 区 | CJK Unified Ideographs Extension G | 30000–3134F | 4,939 |
| CJK 统一汉字扩展 H 区 | CJK Unified Ideographs Extension H | 31350–323AF | 4,192 |
| CJK 统一汉字扩展 I 区 | CJK Unified Ideographs Extension I | 2EBF0–2EE5F | 622 |
| CJK 统一汉字扩展 J 区 | CJK Unified Ideographs Extension J | 323B0–3347F | 4,298 |
| CJK 兼容汉字 | CJK Compatibility Ideographs | F900–FAFF | 12 |
| 康熙部首 | Kangxi Radicals | 2F00–2FDF | 214 |
| CJK 部首补充 | CJK Radicals Supplement | 2E80–2EFF | 115 |
| CJK 笔画 | CJK Strokes | 31C0–31EF | 39 |
| 表意文字描述字符 | Ideographic Description Characters | 2FF0–2FFF | 16 |
| 合计 | | | 102,381 |

“CJK 兼容汉字”区只收 U+FA0E 等 12 个本身就是统一汉字的字（如“﨑”）。其余 1,002 个兼容汉字（含补充区的全部 542 个）都与某个统一汉字规范等价，一经 Unicode 规范化就被换成那个字，录入时用不着，所以不收；对应的统一汉字都已收录。

### 符号：38 个区段

| 区段 | Unicode 名称 | 码位（U+） | 收录 |
|---|---|---|---:|
| 拉丁文补充-1 | Latin-1 Supplement | 0080–00FF | 93 |
| 拉丁文扩展-A | Latin Extended-A | 0100–017F | 128 |
| 拉丁文扩展-B | Latin Extended-B | 0180–024F | 125 |
| 国际音标扩展 | IPA Extensions | 0250–02AF | 42 |
| 占位修饰符号 | Spacing Modifier Letters | 02B0–02FF | 14 |
| 希腊字母及科普特字母 | Greek and Coptic | 0370–03FF | 49 |
| 西里尔字母 | Cyrillic | 0400–04FF | 66 |
| 常用标点 | General Punctuation | 2000–206F | 35 |
| 上标及下标 | Superscripts and Subscripts | 2070–209F | 30 |
| 货币符号 | Currency Symbols | 20A0–20CF | 22 |
| 类字母符号 | Letterlike Symbols | 2100–214F | 7 |
| 数字形式 | Number Forms | 2150–218F | 39 |
| 箭头 | Arrows | 2190–21FF | 112 |
| 数学运算符 | Mathematical Operators | 2200–22FF | 256 |
| 杂项工业符号 | Miscellaneous Technical | 2300–23FF | 207 |
| 带圈或括号的字母数字 | Enclosed Alphanumerics | 2460–24FF | 160 |
| 制表符 | Box Drawing | 2500–257F | 128 |
| 方块元素 | Block Elements | 2580–259F | 32 |
| 几何图形 | Geometric Shapes | 25A0–25FF | 96 |
| 杂项符号 | Miscellaneous Symbols | 2600–26FF | 146 |
| 装饰符号 | Dingbats | 2700–27BF | 174 |
| 杂项数学符号-A | Miscellaneous Mathematical Symbols-A | 27C0–27EF | 28 |
| 盲文点字模型 | Braille Patterns | 2800–28FF | 256 |
| 补充箭头-B | Supplemental Arrows-B | 2900–297F | 128 |
| 杂项数学符号-B | Miscellaneous Mathematical Symbols-B | 2980–29FF | 128 |
| 补充数学运算符 | Supplemental Mathematical Operators | 2A00–2AFF | 253 |
| CJK 符号和标点 | CJK Symbols and Punctuation | 3000–303F | 37 |
| 平假名 | Hiragana | 3040–309F | 87 |
| 片假名 | Katakana | 30A0–30FF | 89 |
| 注音符号 | Bopomofo | 3100–312F | 40 |
| 带圈 CJK 字母和月份 | Enclosed CJK Letters and Months | 3200–32FF | 127 |
| CJK 兼容字符 | CJK Compatibility | 3300–33FF | 161 |
| 易经六十四卦符号 | Yijing Hexagram Symbols | 4DC0–4DFF | 64 |
| 字母表达形式 | Alphabetic Presentation Forms | FB00–FB4F | 2 |
| CJK 兼容形式 | CJK Compatibility Forms | FE30–FE4F | 27 |
| 小写变体形式 | Small Form Variants | FE50–FE6F | 25 |
| 半角及全角形式 | Halfwidth and Fullwidth Forms | FF00–FFEF | 107 |
| 太玄经符号 | Tai Xuan Jing Symbols | 1D300–1D35F | 87 |

码表只收 NFC 规范化后保持不变的字符：欧姆符号和尖括号收的是规范化后的 Ω（U+03A9）、〈〉（U+3008、U+3009）；⫝̸ 收的是规范化后的 ⫝（U+2ADD）加组合长斜线（U+0338），作为词组收在小词库及以上，编码 oitk、wvcy（“分叉”）。

## 安装

| 系统 | 安装包 |
|---|---|
| Windows 10、11（x64、Arm64） | `HaifengWubi-Setup.exe` |
| macOS 11 及以后（Apple 芯片、Intel） | `HaifengWubi-macOS.zip`；轻量版 `haifengwubi86.inputplugin`、`haifengwubi98.inputplugin` |
| Linux（IBus） | `ibus-table-wubi-haifeng` 的 deb、rpm |
| Linux（Fcitx5） | `fcitx5-table-wubi-haifeng` 的 deb、rpm |

安装包可从主页 <https://okuc.net/haifengwubi/> 下载，也可从 [GitHub 发布页](https://github.com/haifengwubi/haifengwubi/releases) 下载，两处文件相同，各文件的 SHA-256 见 `SHA256SUMS.txt`。

**Windows**：运行 `HaifengWubi-Setup.exe`，装好后按 Win+空格 切换到“海峰五笔”；86、98 方案和词库在设置里选。安装程序没有代码签名，出现“Windows 已保护你的电脑”时点“更多信息 → 仍要运行”。升级或卸载时，若输入法正被程序使用，安装程序会要求重启电脑；卸载以后要重装，也请先重启。如果切换列表里没有，到“设置 → 时间和语言 → 语言和区域 → 中文（简体）→ 语言选项 → 键盘”里添加。

也可以用终端安装，不会出现这个提示：右键单击“开始”按钮，打开“终端”（Windows 10 是“Windows PowerShell”），粘贴下面这一行，按回车。

```powershell
$f="$env:TEMP\HaifengWubi-Setup.exe"; irm https://okuc.net/haifengwubi/download/HaifengWubi-Setup.exe -OutFile $f; if($?){start $f}
```

Windows 11 的“智能应用控制”开着时，没有签名的程序不能安装，也不能运行，已经装好的也会失效；要用海峰五笔，只能关掉它。

**macOS**：在“终端”里运行 `curl -fsSL https://okuc.net/haifengwubi/mac.sh | bash`；或下载 `HaifengWubi-macOS.zip`，解压后双击“海峰五笔”安装。两种都只装在当前账户下，不需要管理员密码。装好后在菜单栏的输入法菜单里选“海峰五笔”；如果没有出现，注销后重新登录一次。安装包没有苹果开发者签名，第一次双击会被系统拦下：到“系统设置 → 隐私与安全性”，点“仍要打开”。用终端命令安装不会被拦。

**macOS 轻量版**：双击 `.inputplugin` 文件，再到“系统设置 → 键盘 → 文字输入 → 编辑”里启用。轻量版用 macOS 自带的码表引擎，没有专属图标，在设置里归入“Unicode”类。

**Linux（IBus，GNOME 等桌面）**：安装 `ibus-table-wubi-haifeng` 后注销重新登录，在“设置 → 键盘 → 输入源”里添加“汉语（海峰五笔86）”或“汉语（海峰五笔98）”。

**Linux（Fcitx5，KDE 等桌面）**：安装 `fcitx5-table-wubi-haifeng` 后重启 Fcitx5，在 Fcitx5 配置的输入法列表里添加“海峰五笔86”或“海峰五笔98”。

**Arch Linux**：没有本项目的安装包。用 IBus 的，运行 `sudo pacman -S ibus-table-chinese` 即可，里面就有 86、98 两版。

各发行版共用的 ibus-table-chinese 里也有海峰五笔：1.8.17（2026 年 12 月 26 日）起是海峰五笔 10.0.1，1.8.16 是 10.0.0，86、98 两版都有；更早的只有 86 版，出自 2005 年公开的源码表。本项目的 Linux 安装包与它是同一个输入法，标识都是 `wubi-haifeng86`、`wubi-haifeng98`，装上即换成这里的版本：输入法列表里不会多出一个，已经添加的输入源、自造词和设置照用；卸载后可换回发行版自带的版本，极点五笔等其他码表不受影响。Linux 版用中词库。

## 代码签名（Code signing policy）

Windows 安装程序目前没有代码签名。签名范围、团队角色、隐私和安装时改动的系统设置，见 [CODE_SIGNING_POLICY.md](CODE_SIGNING_POLICY.md)。

## 码表

`tables/` 下的八个主码表是唯一的数据源：86、98 两版各分四档，`haifengwubi86-none.txt`（无词库）、`haifengwubi86-small.txt`（小词库）、`haifengwubi86-medium.txt`（中词库）、`haifengwubi86-large.txt`（大词库），98 版同样四个。每行“编码<Tab>字词”，同一编码的候选按上屏顺序排列。各平台的码表都由脚本生成：

```sh
python3 tools/hfwb.py check
```

这条命令先校验主码表（编码合法、无重复、同码候选连续、86 与 98 字集一致，四档依次完全包含：较小一档的全部条目按原先后出现在较大一档里，多出来的全是词组），再生成 IBus、Fcitx5、macOS、Windows 用的码表（IBus、Fcitx5 和 macOS 轻量版用中词库；macOS、Windows 正式版的码表一份收齐四档），最后把它们逐条还原，与主码表比对。生成的文件在 `dist/`，不要手改。

编词库时用到的语料、词典和名单，各自的出处、许可和用处，见 [SOURCES.md](SOURCES.md)。

## 全汉字笔画码表

`bihua/` 下是《全汉字笔画码表》1.1 的全表和简化版：Unicode 18.0 全部汉字、部首和笔画，连同符号区的 15 个汉字类字符，共 102,379 个字符的笔顺编码。全表按横竖撇点折记 1 至 5，与别的笔画相交穿过的记 6 至 0；简化版只记 1 至 5。与输入法码表分开发布。格式与依据见 [bihua/README.md](bihua/README.md)，编码规范见[海峰笔画](https://github.com/haifengwubi/haifengbihua)。

## 版本

版本号为 10.x.y：

- y：纠错，包括错码、词序和程序修补；
- x：增字增词或增加功能，例如跟进 Unicode 新版；
- 编码体系大改才升主版本号。

每个版本打一个标签，各系统、两个版本的安装包同号同发。改动记录见 [CHANGELOG.md](CHANGELOG.md)。

## 反馈

错码、漏字、词序问题和程序问题，请在 [Issues](https://github.com/haifengwubi/haifengwubi/issues) 里提出。

## 许可

码表和程序以 [BSD 三条款许可](LICENSE)（BSD-3-Clause）发布：可以自由使用、修改和再发布，包括用于商业产品；再发布时要保留版权声明和许可全文，并且不得未经许可借作者的名义为衍生品背书。Windows 版的 TSF 部分源自微软 SampleIME，安装程序的中文界面文字取自 kira-96/Inno-Setup-Chinese-Simplified-Translation，两者都是 MIT 许可。用到的别人的代码和数据见 [NOTICE.md](NOTICE.md)。

“海峰五笔”“海峰笔画”的名称和标志不在上述许可之内。原样再发布可以沿用原名；改动了码表或程序的版本，请改用别的名称，或者注明“基于海峰五笔修改”。
