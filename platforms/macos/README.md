# macOS

## 正式版（InputMethodKit 输入法模块）

源码在 `imk/`，用 Swift 写成，依靠苹果的 InputMethodKit 框架运行，和系统自带的中文输入法属于同一类模块。

系统要求：macOS 11（Big Sur）及以后；程序是通用二进制，Apple 芯片和 Intel 芯片的 Mac 都能用。按 macOS 11 编译（用到的系统接口 macOS 11 都有）；GitHub Actions 上每次构建都在 macOS 15、26 上跑自检和安装，Apple 芯片、Intel 各测一遍（编译在 Intel 机上）；macOS 11–14 没有实测。

- 程序包 `HaifengWubi.app` 只有一个输入模式“海峰五笔”，归在简体中文下。86 版、98 版是设置里的“五笔方案”（默认 86），换了方案在开始打下一个编码时生效。菜单栏图标是圆角方块里镂空的海峰五笔的标志：直角 S 中间一条略斜的竖线（暗含 S、h、f，即孙海峰 Shf，乍看又像“五”字），与系统的“五”“拼”同样大小（22×16 点）、同一样式，笔画 1.375 点，与系统“五”同样粗（从 Retina 截图量得），作为模板图随菜单栏深浅色变化。
- 码表由 `tools/hfwb.py` 从主码表编成 `haifengwubi86.lex`、`haifengwubi98.lex`（每行“编码、字词、档位”，收大词库的全部条目），首次用到时读入。设置里的“词库”有四档：无词库（只出单字）、小词库、中词库（默认，即原来的中档词库）、大词库，依次完全包含；按档筛出的候选与相应的主码表逐条一致。联想词表、字集取自 `tables/extras/`。
- 规则（括号里是可在设置里改的）：逐码出候选，每页 5 个（3–9）；四码唯一自动上屏、第五码顶字（可关）；空格上屏高亮的候选，空码时空格清除；数字选重（可加分号、引号选第二、三个）；横排时 ← → 移动高亮、↑ ↓ 翻页，竖排时反过来，`-` `=`、PageUp/PageDown 翻页；回车上屏编码字母（或清除）；Esc 清除；四码空码（可自动清除、提示音）；单按 Shift 切换中英文（或单按 Control、不用；切换时已打的编码上屏为字母或清除），也可在系统设置里用大写锁定键切换；默认出全角中文标点，数字后的句号、逗号、冒号保持英文，小键盘的小数点一律出小数点；书名号按层次出，第一层《》，里层〈〉；打编码时按标点、符号，先上屏首选，再出这个字符；按着 Shift 打一个大写字母，就转成英文接着打，大小写、长短不限，如 iPhone、Python，按空格、回车整串上屏，按数字、标点、符号先把整串上屏再出这个字符，退格把大写字母删完了又回到编码，Esc 清除；正打着编码的，编码字母并进这一串，只有打满四码、有候选的先上屏首选，如“维生素C”；大写锁定时，字母直接出大写英文，标点也出英文的。
- 调整词频默认打开：同码候选按用户上屏的次数排序，次数相同的保持码表顺序；一码、二码（简码）不调序。记录在 `~/Library/Application Support/HaifengWubi/`。
- 字符集（全部汉字、GBK 汉字、通用规范汉字 8105 字），逐码提示（打一至三码时列出下一码各编码的首选，并标出还差的那一码），Z 键万能查询（默认开：编码里的 z 代任意一个字母，先列与所打编码完全相同的候选，再按名次列出相配编码的字词，并用小字标出完整编码；不自动上屏，也不记调频），自定义短语（`~/Library/Application Support/HaifengWubi/custom_phrases.txt`，排在候选最前面，改了自动重读），联想词语（上屏后列出以它开头的常用词，按实测词频排列；只在大词库里的词，选用大词库时才列出；数字键或空格选用，Esc 收起）。
- 设置窗口：菜单栏输入法菜单 →“海峰五笔设置…”。分外观（候选窗方向、字体、字号、每页个数、深浅色）、输入、五笔（含五笔方案）、词库（含词库档位）四页，选项与 Windows 版一致，改动即时生效。输入法菜单里还有“编辑自定义短语…”。

### 安装

没有苹果开发者证书，程序只做临时签名。两种装法任选，都只装到当前用户名下（`~/Library/Input Methods`），不需要管理员权限：

- **双击安装**：下载 `HaifengWubi-macOS.zip`，解压后双击“海峰五笔”。程序发现自己不在输入法文件夹里，就会问一句，然后把自己装进 `~/Library/Input Methods`（有旧版的先停掉、替换，系统要用时启动的就是新版，升级不用重启），去掉“来自互联网”的隔离标记，向系统注册、启用并切换到“海峰五笔”，最后弹窗告知结果。经浏览器下载的文件第一次打开会被系统拦下：到“系统设置 → 隐私与安全性”，在页面下方点“仍要打开”，再打开一次即可（macOS 14 及以前也可以按住 Control 点按，选“打开”）。
- **终端一行命令**：用终端下载的文件不带隔离标记，不会被拦：

```sh
curl -fsSL https://okuc.net/haifengwubi/mac.sh | bash
```

脚本即本目录的 `install.sh`：先从 okuc.net 下载最新版 `HaifengWubi-macOS.zip`，下不到再从 GitHub 下载，核对 SHA-256 无误后装到 `~/Library/Input Methods`，再运行 `HaifengWubi --install` 向系统注册并启用“海峰五笔”（同时停用早期测试版分开的 86、98 两个输入模式）。

程序本身还支持：

- `HaifengWubi --status`：列出系统里登记的海峰五笔输入模式及其状态；
- `HaifengWubi --uninstall`：停用海峰五笔，之后删除程序包、注销重新登录即彻底移除；
- `HaifengWubi --selftest`：读入两份码表，核对四档词库的条数并抽查编码，再核对字集、联想词表、自定义短语解析、书名号的层次和调频的次序，构建时用；
- `HaifengWubi --typetest`：造一个假的输入框，照实际的按键处理打一遍字，核对上屏的字，用例与 Windows 版的打字测试相同，构建时用；
- `HaifengWubi --selftest-upgraded`：从最新的正式版升级以后，核对设置、自定义短语、调频记录都还读得出，GitHub Actions 里用；
- `HaifengWubi --self-install`：与双击安装相同，只是不弹窗，构建时用来核对。

### 构建

在装有 Xcode 命令行工具的 Mac 上运行 `platforms/macos/build.sh`，生成 `build/macos/HaifengWubi-macOS.zip`（Apple 芯片与 Intel 通用）。GitHub Actions 的 `macOS` 流程做的就是这一步。

菜单栏图标由 `tools/make_mac_icons.py` 生成（标志字形见 `tools/shf_glyph.py`）；程序包在 Finder 里的图标 `imk/Resources/HaifengWubi.icns` 由 `tools/make_brand_icon.py` 生成，与 Windows 的 `hf.ico` 同一画法（`tools/brand_raster.py`：底块左深蓝、右深红，以斜竖的中线为界；字约占底块的 65%，笔画为底块边长的 9%，各尺寸对齐整像素），字用纯白。

### 固定标识（不要改动）

- 程序包标识：`com.haifengwubi.inputmethod.HaifengWubi`
- 输入模式：`com.haifengwubi.inputmethod.HaifengWubi.wubi`（早期测试版的 `.86`、`.98` 只在安装、卸载时停用）
- 连接名：`HaifengWubi_1_Connection`

## 轻量版（系统码表引擎）

`haifengwubi86.inputplugin`、`haifengwubi98.inputplugin`（UTF-16）以及 `.cin`（UTF-8），由 `tools/hfwb.py` 生成。格式见苹果《Mac 使用手册》“在 Mac 上创建和使用你自己的输入法”。双击安装；从网上下载的文件要先在“系统设置 → 隐私与安全性”里点“仍要打开”，或在终端里去掉隔离标记：

```sh
xattr -d com.apple.quarantine haifengwubi86.inputplugin
```

局限：没有图标，在键盘设置里归入“Unicode”类，上屏规则不可调。
