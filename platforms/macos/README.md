# macOS

## 正式版（InputMethodKit 输入法模块）

源码在 `imk/`，用 Swift 写成，依靠苹果的 InputMethodKit 框架运行，和系统自带的中文输入法属于同一类模块。

- 一个程序包 `HaifengWubi.app` 里有两个输入模式：“海峰五笔86”“海峰五笔98”，归在简体中文下，菜单栏显示 86、98 模板图标（随菜单栏深浅色变化）。
- 码表就是主码表原文件（`haifengwubi86.txt`、`haifengwubi98.txt`），首次用到时读入。
- 规则：逐码出候选，每页 5 个；四码唯一自动上屏，第五码顶字；空格上屏高亮的候选（默认首选），空码时空格清除；数字选重，方向键移动高亮，`-` `=`、PageUp/PageDown 翻页；回车上屏编码字母，Esc 清除；单按 Shift 或大写锁定键切换中英文；默认出全角中文标点，数字后的句号、逗号、冒号保持英文。
- 调整词频默认打开：同码候选按用户上屏的次数排序，次数相同的保持码表顺序；一码、二码（简码）不调序。记录在 `~/Library/Application Support/HaifengWubi/`。
- 设置窗口：菜单栏输入法菜单 →“海峰五笔设置…”。可调候选窗方向（水平、垂直）、字体大小、每页个数，调整词频（可清除记录），半角标点，单按 Shift 切换，四码唯一自动上屏，第五码顶字。改动即时生效。

### 安装

没有苹果开发者证书，程序只做临时签名，所以不经浏览器分发，而是在终端里用一行命令安装（终端下载的文件不带“来自互联网”的标记，不会被拦）：

```sh
curl -fsSL https://haifengwubi.github.io/mac.sh | bash
```

脚本即本目录的 `install.sh`：从最新版下载 `HaifengWubi-macOS.zip`，装到 `~/Library/Input Methods`，再运行 `HaifengWubi --install` 向系统注册并启用两个输入模式。

程序本身还支持：

- `HaifengWubi --status`：列出系统里登记的海峰五笔输入模式及其状态；
- `HaifengWubi --uninstall`：停用两个输入模式，之后删除程序包、注销重新登录即彻底移除；
- `HaifengWubi --selftest`：读入两份码表并抽查编码，构建时用。

### 构建

在装有 Xcode 命令行工具的 Mac 上运行 `platforms/macos/build.sh`，生成 `build/macos/HaifengWubi-macOS.zip`（Apple 芯片与 Intel 通用）。GitHub Actions 的 `macOS` 流程做的就是这一步。

菜单栏图标由 `tools/make_mac_icons.py` 生成。

### 固定标识（不要改动）

- 程序包标识：`com.haifengwubi.inputmethod.HaifengWubi`
- 输入模式：`com.haifengwubi.inputmethod.HaifengWubi.86`、`com.haifengwubi.inputmethod.HaifengWubi.98`
- 连接名：`HaifengWubi_1_Connection`

## 轻量版（系统码表引擎）

`haifengwubi86.inputplugin`、`haifengwubi98.inputplugin`（UTF-16）以及 `.cin`（UTF-8），由 `tools/hfwb.py` 生成。格式见苹果《Mac 使用手册》“在 Mac 上创建和使用你自己的输入法”。双击安装；从网上下载的文件要先在“系统设置 → 隐私与安全性”里点“仍要打开”，或在终端里去掉隔离标记：

```sh
xattr -d com.apple.quarantine haifengwubi86.inputplugin
```

局限：没有图标，在键盘设置里归入“Unicode”类，上屏规则不可调。
