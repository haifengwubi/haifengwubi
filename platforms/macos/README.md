# macOS

## 轻量版（已可用）

用的是 macOS 自带的码表引擎。苹果的《Mac 使用手册》里“在 Mac 上创建和使用你自己的输入法”一节写明了这种规则文件的格式。

- `haifengwubi86.inputplugin`、`haifengwubi98.inputplugin`：UTF-16 编码，双击安装。
- `haifengwubi86.cin`、`haifengwubi98.cin`：UTF-8 编码，macOS 也支持。

局限：规则文件里没有图标这一项；装好后在键盘设置里归入“Unicode”类，而不在简体中文下；也没有可调的上屏规则。

## 正式版（开发中）

用苹果的 InputMethodKit 框架写一个输入法模块：

- 带 86、98 图标，归在简体中文下；
- 候选窗用系统自带的那一个，外观与系统输入法一致；
- 支持四码唯一自动上屏等五笔常用行为。

正式版需要用苹果开发者账号签名、公证。
