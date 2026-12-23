# 代码签名政策（Code signing policy）

[English](#code-signing-policy)

海峰五笔的 Windows 版正在向 SignPath Foundation 申请代码签名。获准以后，Windows 安装程序的签名由它提供：

> Free code signing provided by [SignPath.io](https://about.signpath.io/), certificate by [SignPath Foundation](https://signpath.org/).

现在发布的 Windows 安装程序还没有签名。下载以后，可以用发布页上的 `SHA256SUMS.txt` 核对文件。

## 签名范围

- 安装程序 `HaifengWubi-Setup.exe`，连同它带的卸载程序。
- 装进系统的三个程序文件：输入法 `HaifengWubi.dll`、设置程序 `hfwb-settings.exe`、安装时把海峰五笔加进键盘列表的 `hfwb-setup.exe`。

只签由本仓库公开的源码、经 GitHub Actions 在 GitHub 托管的机器上构建出的文件，不签别人的程序。签名的文件，产品名一律是“海峰五笔”，产品版本一律与发布的版本相同。

## 团队角色

| 角色 | 成员 |
|---|---|
| 作者（可以直接提交的人） | 孙海峰（[@imsunhaifeng](https://github.com/imsunhaifeng)） |
| 审核 | 孙海峰 |
| 批准签名 | 孙海峰 |

别人提交的改动，审核以后才合并。每次发布，签名请求都由批准人手动批准。团队成员在 GitHub 和 SignPath 上都要启用双重验证。

## 隐私

海峰五笔不联网，不收集、不上传任何数据。设置、自定义短语和调频记录只存在用户自己的电脑上。

## 安装时改动的系统设置

安装程序需要管理员权限，会做三件事：把海峰五笔注册为系统的输入法（TSF 文本服务）；把它加进当前用户的键盘列表，原有的键盘不动；在开始菜单里放“海峰五笔设置”。

在“设置 → 应用”里卸载海峰五笔，以上三项全部撤销。用户自己的设置、自定义短语和调频记录留在 `HKCU\Software\HaifengWubi` 和 `%APPDATA%\HaifengWubi`，不要了可以自己删掉。

---

# Code signing policy

[中文](#代码签名政策code-signing-policy)

Haifeng Wubi (海峰五笔) for Windows is applying to SignPath Foundation for code signing. Once the application is approved, the Windows installer will be signed as follows:

> Free code signing provided by [SignPath.io](https://about.signpath.io/), certificate by [SignPath Foundation](https://signpath.org/).

The Windows installers released so far are not signed. Use `SHA256SUMS.txt` on the release page to check a downloaded file.

## What is signed

- The installer, `HaifengWubi-Setup.exe`, and the uninstaller it contains.
- The three program files it installs: the input method `HaifengWubi.dll`, the settings program `hfwb-settings.exe`, and `hfwb-setup.exe`, which adds Haifeng Wubi to the keyboard list during installation.

Only files built from the public source code in this repository, by GitHub Actions on GitHub-hosted runners, are signed. Third-party programs are not. Every signed file carries the product name “海峰五笔” and the product version of the release.

## Team roles

| Role | Members |
|---|---|
| Authors (trusted to commit directly) | SUN Haifeng, 孙海峰 ([@imsunhaifeng](https://github.com/imsunhaifeng)) |
| Reviewers | SUN Haifeng |
| Approvers | SUN Haifeng |

Changes proposed by others are reviewed before they are merged. For every release, the signing request is approved by hand by an approver. All team members are required to use multi-factor authentication for both GitHub and SignPath.

## Privacy policy

This program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it.

Haifeng Wubi works offline. It does not collect or upload any data. Settings, custom phrases and word-frequency records stay on the user's own computer.

## System changes and uninstallation

The installer needs administrator rights and makes three changes. It registers Haifeng Wubi as an input method (a Text Services Framework text service), adds it to the current user's keyboard list without touching the other keyboards, and puts “海峰五笔设置” (Haifeng Wubi Settings) in the Start menu.

Uninstalling Haifeng Wubi in Settings → Apps undoes all three. The user's own settings, custom phrases and word-frequency records stay in `HKCU\Software\HaifengWubi` and `%APPDATA%\HaifengWubi` and can be deleted by hand.
