# Linux

Linux 版直接用系统自带的码表引擎：IBus 的 ibus-table 和 Fcitx5 的码表引擎。码表用中词库。

## 与发行版里的海峰五笔是同一个输入法

各发行版共用的 ibus-table-chinese 里早就有海峰五笔 86，标识是 `wubi-haifeng86`，出自 2005 年公开的源码表；1.8.16（2026 年 12 月 21 日）换成海峰五笔 10.0.0 的中词库，并加入 98 版 `wubi-haifeng98`；1.8.17（12 月 26 日）起是 10.0.1。本项目的 Linux 版用同样的标识：

| | 86 版 | 98 版 |
|---|---|---|
| 码表名（IBus 引擎 `table:` 后面的部分、Fcitx5 输入法名） | `wubi-haifeng86` | `wubi-haifeng98` |
| UUID | `b9ecb257-6d22-46db-9ad2-7e0cebb69df3`（上游原有） | `e5d878d4-ea85-4076-bd72-0b1cfc78bfdc` |
| 显示名 | 海峰五笔86 / 海峰五筆86 | 海峰五笔98 / 海峰五筆98 |
| 状态栏符号 | 海 | 峰（上游 1.8.16 里是“海98”） |
| 图标 | `wubi-haifeng86.svg`，深蓝底 | `wubi-haifeng98.svg`，深红底 |

IBus 码表的格式和编译方法与上游 ibus-table-chinese 相同（`ibus-table-createdb -n … -s …`），所以不论从哪里装，系统里都只有一个“海峰五笔86”，已经添加的输入源、自造词（`~/.local/share/ibus-table/tables/wubi-haifeng86-user.db`）和设置都通用。IBus、Fcitx5 码表都与主码表的中词库逐条相同。主码表不收与统一汉字重复的 1,002 个 CJK 兼容汉字，与上游的规矩一致（见 [ibus-table#76](https://github.com/kaio/ibus-table/issues/76)）；兼容汉字区里 U+FA0E 等 12 个本身就是统一汉字，不与任何字重复，照收。发行版的 Fcitx5 附加码表里，海峰五笔只有 2012 年收入的旧 86 版，名叫“五笔大字集”（`wubi-large`）。

## 本项目的安装包

| 包名 | 依赖 | 装入的文件 |
|---|---|---|
| `ibus-table-wubi-haifeng` | ibus-table 1.16 以上 | `/usr/share/ibus-table/tables/wubi-haifeng86.db`、`wubi-haifeng98.db`，`/usr/share/ibus-table/icons/` 下的图标，`/usr/share/metainfo/` 下的软件信息 |
| `fcitx5-table-wubi-haifeng` | deb 为 fcitx5-table，rpm 为 fcitx5-chinese-addons | `/usr/local/share/fcitx5/table/wubi-haifeng86.main.dict` 等码表、`inputmethod/*.conf`，hicolor 主题里的图标 `fcitx-wubi-haifeng86` 等 |

Fcitx5 的码表和配置与发行版自带的 `/usr/share/fcitx5` 分开放，两个包可以同时装，两边都有的输入法用本包的那份。

IBus 的文件名与发行版自带的海峰五笔相同，装上时这样处理：

- **deb（Debian、Ubuntu 等）**：发行版的海峰五笔与极点五笔同在 `ibus-table-wubi` 包里，不能整包替换。`ibus-table-wubi-haifeng` 安装时用 `dpkg-divert` 把发行版的海峰五笔文件改名挪开（加 `.distrib` 后缀，ibus-table 不会读它），卸载时自动挪回。极点五笔不受影响；发行版的包以后照常升级，新文件也自动落在 `.distrib`，不覆盖本项目的码表。
- **rpm（Fedora、openSUSE 等）**：发行版的海峰五笔单独成包 `ibus-table-chinese-wubi-haifeng`。本包声明取代它（`Obsoletes`、`Provides`），dnf、zypper 安装时自动把它换下，系统升级（包括 `dnf distro-sync`）也不会再装回来。卸载本包后，可以照常装回发行版的那个包。
- **Arch 等其他发行版**：没有本项目的安装包。用 IBus 的，装发行版自己的 ibus-table-chinese 即可，1.8.16 起就有海峰五笔 86、98 两版；Arch Linux 在 extra 仓库里，`sudo pacman -S ibus-table-chinese`。

自动构建（`.github/workflows/ci.yml`）在 Ubuntu 22.04、24.04、26.04，Debian 12、13、sid，Fedora，openSUSE Leap 16.0、Tumbleweed 的容器里逐一实测（`tools/test_linux_packages.sh`）：先装发行版自带的，再装本项目的包，重装、升级发行版的包，卸载本项目的包，再反过来先装本项目的包后装发行版的包，最后全部卸载；每一步核对码表文件归谁、ibus-table 列出的输入法（每个只出现一次）、码表内容（用本机的 ibus-table、libime 读出来与源文件逐条比对）以及包管理器自己的校验。

打包脚本是 `tools/package_linux.sh`，需要 ibus-table、libime-bin、dpkg-deb 和 rpm。Fcitx5 码表要用 libime 1.1.2 以前的 `libime_tabledict` 编成旧格式：之后的版本写 zstd 压缩的新格式，Debian 12、Ubuntu 22.04 的 libime 读不出，旧格式则新旧都能读；CI 里用 Ubuntu 22.04 容器里的 `libime_tabledict`。图标由 `tools/make_linux_icons.py` 生成：与 Windows 版同一画法（底块占满图标，标志字形约占 65%，笔画与系统“五”同样粗，字用浅灰白），86 版深蓝底，98 版深红底；Fcitx5 另装 16 到 128 像素各尺寸单独对齐像素的 PNG。

## 上游格式的码表

`python3 tools/hfwb.py build` 会在 `dist/upstream/ibus-table-chinese/tables/wubi-haifeng/` 下生成上游 ibus-table-chinese 格式的三件套 `wubi-haifeng86.head`、`.UTF-8`、`.tail`，98 版同样三个；Linux 安装包用的码表源文件 `dist/linux/ibus/wubi-haifeng86.txt` 就是三件套按上游的做法拼接而成。图标在 `icons/`，软件信息在 `platforms/linux/metainfo/`，格式与上游相同。

## 默认设置

- 默认按使用频度调整词序（IBus 的 DYNAMIC_ADJUST、Fcitx5 的 OrderPolicy=Freq）：常用的候选往前排，从不改选的词序不受影响；Fcitx5 的一码、二码不调序，也不用系统语言模型（UseSystemLanguageModel=False），免得它按自己的词频重排同码候选。用户可以在输入法设置里关掉。
- IBus 的语言过滤设为显示全部字符、不按简繁重排（cm4），这样才能保住码表设定的上屏顺序。这是码表里的默认值，用户在设置里改过的照旧。
- 自造词按 `tables/zhengma86.txt`、`tables/zhengma98.txt` 里的造词正码取码。
