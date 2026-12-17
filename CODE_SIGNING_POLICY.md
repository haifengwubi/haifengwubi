# 代码签名政策（Code signing policy）

海峰五笔的 Windows 安装程序已向 SignPath Foundation 申请开源项目免费代码签名（审核中）。获批之后，签名说明如下：

Free code signing provided by [SignPath.io](https://about.signpath.io/), certificate by [SignPath Foundation](https://signpath.org/).

## 签名范围

- `HaifengWubi-Setup.exe`（Windows 安装程序），以及其中的 `HaifengWubi.dll`、`hfwb-setup.exe`。
- 只签由本仓库公开源码、经 GitHub Actions 在 GitHub 托管的机器上构建出的文件，不签任何第三方程序。

## 团队角色（Team roles）

| 角色 | 成员 |
|---|---|
| 作者（Authors，可直接提交的人） | 孙海峰（[@imsunhaifeng](https://github.com/imsunhaifeng)） |
| 审核（Reviewers） | 孙海峰 |
| 批准签名（Approvers） | 孙海峰 |

外部贡献的改动须经审核才能合并。部分改动由维护者借助 AI 助手 Claude 编写并提交，同样经维护者审核。每一次签名请求都由批准人逐次手动批准。团队成员在 GitHub 和 SignPath 上都启用双重验证。

## 隐私（Privacy）

This program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it.

海峰五笔不联网，不收集、不上传任何数据。

## 安装与卸载

安装程序会注册输入法组件，并把“海峰五笔86”“海峰五笔98”加入当前用户的键盘列表；在“设置 → 应用”里卸载海峰五笔，会把这些改动全部撤销。
