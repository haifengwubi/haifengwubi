# 海峰五笔

海峰五笔 v10 分 86、98 两版，收全 Unicode 汉字，配中档词库，以系统原生输入法的形式装在 Linux、macOS、Windows 上。

主页与下载：<https://haifengwubi.github.io>

## 特点

- **收字全**：覆盖 Unicode 已定稿的全部汉字区，包括基本区、扩展 A 至 J、部首和兼容字。单字（含符号）106,994 个，86 与 98 两版字集完全相同。
- **中档词库**：词组 70,218 条。9.5.1 中档词库原有的 65,494 条词组全部保留，再按现实词频增补 4,724 条通用词和文史哲、计算机写作中的高频词。
- **上屏顺序**：一至三级简码在前；常用字（3500）与词组同码时按现实频度排；其后依次是其他 GB2312 字、其他 GBK 字、扩展区及部首和兼容字、符号、容错码。
- **系统原生**：装好后出现在系统自己的输入法列表里，切换方式与系统自带输入法相同。

## 安装

| 系统 | 现状 | 安装包 |
|---|---|---|
| Linux（IBus） | 可用 | `haifengwubi-ibus` 的 deb、rpm |
| Linux（Fcitx5） | 可用 | `haifengwubi-fcitx5` 的 deb、rpm |
| macOS | 轻量版可用，正式版开发中 | `haifengwubi86.inputplugin`、`haifengwubi98.inputplugin` |
| Windows | 开发中 | — |

安装包在 [Releases](https://github.com/haifengwubi/haifengwubi/releases) 页面下载。

**Linux（IBus，GNOME 等桌面）**：安装 `haifengwubi-ibus` 后注销重新登录，在“设置 → 键盘 → 输入源”里添加“汉语（海峰五笔86 v10）”或“汉语（海峰五笔98 v10）”。

**Linux（Fcitx5，KDE 等桌面）**：安装 `haifengwubi-fcitx5` 后重启 Fcitx5，在 Fcitx5 配置的输入法列表里添加“海峰五笔86”或“海峰五笔98”。

**macOS 轻量版**：双击 `.inputplugin` 文件，再到“系统设置 → 键盘 → 文字输入 → 编辑”里启用。轻量版用的是 macOS 自带的码表引擎，没有专属图标，在设置里归入“Unicode”类。带图标、归在简体中文下的正式版正在开发。

发行版自带的“海峰五笔86”是 9.x 旧版。新旧两版可以并存，建议在输入源里删掉旧版。

## 码表

`tables/` 下的主码表是唯一的数据源，每行“编码<Tab>字词”，同一编码的候选按上屏顺序排列。各平台的码表都由脚本生成：

```sh
python3 tools/hfwb.py check
```

这条命令先校验主码表（编码合法、无重复、同码候选连续、86 与 98 字集一致），再生成 IBus、Fcitx5、macOS 用的码表，最后把它们逐条还原，与主码表比对。生成的文件在 `dist/`，不要手改。

## 版本

版本号为 10.x.y：

- y：纠错，包括错码、词序和程序修补；
- x：增字增词或增加功能，例如跟进 Unicode 新版；
- 编码体系大改才升主版本号。

每个版本打一个标签，各系统、两个版本的安装包同号同发。改动记录见 [CHANGELOG.md](CHANGELOG.md)。

## 反馈

错码、漏字、词序问题和程序问题，请在 [Issues](https://github.com/haifengwubi/haifengwubi/issues) 里提出。

## 许可

码表和程序均以 [0BSD](LICENSE) 许可发布，可自由使用、修改和再发布。
