# Windows

## 输入法模块（TSF 文本服务）

源码在 `tsf/`，以微软官方示例库 Windows-classic-samples 里的 SampleIME（MIT 许可，见 `tsf/LICENSE-SampleIME.txt`）为底子改写。TSF 文本服务和微软拼音、微软五笔属于同一类系统模块，装好后与它们并列在简体中文的键盘列表里。

在样例基础上的主要改动（代码里都以“海峰五笔”注释标出）：

- 一个文本服务注册两个键盘配置：“海峰五笔86”“海峰五笔98”，各带图标；切换时只换码表。
- 码表改用二进制文件 `haifengwubi86.hfwb`、`haifengwubi98.hfwb`（格式见 `tsf/HfwbTable.h`，由 `tools/hfwb.py` 生成并逐条还原核对），以只读内存映射打开，多个程序共用一份内存；查询一律精确匹配，候选保持码表顺序。
- 规则：逐码出候选，每页 5 个；四码唯一自动上屏，第五码顶字；空格上屏首选，空码时空格清除；数字选重，`-` `=`、上下箭头、PageUp/PageDown 翻页；回车上屏编码字母，Esc 清除；Shift 切换中英文，Shift+空格切换全半角，Ctrl+. 切换中英文标点；英文状态下所有键原样交给程序；数字后的句号、逗号、冒号保持英文；`^` `_` 分别上屏“……”“——”。
- 任务栏的“中/英”图标随任务栏深浅色换用深色或白色。

## 构建

需要 Visual Studio 2022（含 C++ 桌面开发）和 CMake：

```bat
python tools\hfwb.py build
cmake -S platforms\windows\tsf -B build\windows\x64 -A x64
cmake --build build\windows\x64 --config Release
cmake -S platforms\windows\tsf -B build\windows\x86 -A Win32
cmake --build build\windows\x86 --config Release
"%ProgramFiles(x86)%\Inno Setup 6\ISCC.exe" /DAppVersion=10.0.0 platforms\windows\installer.iss
```

生成 `build\windows\HaifengWubi-Setup.exe`。GitHub Actions 的 `Windows` 流程做的就是这几步。图标由 `tools/make_win_icons.py` 生成。

## 安装程序

`installer.iss`（Inno Setup 6.5 及以上，中文界面文字见 `ChineseSimplified.isl`）：

- 装入 32 位、64 位两套 `HaifengWubi.dll` 并注册，两种程序里都能用；
- 以当前用户身份运行 `hfwb-setup.exe /install`，把两个键盘加入用户的键盘列表；
- 卸载时先移出键盘列表，再注销 DLL；正在使用中的文件在重启后删除。

暂不支持 ARM 版 Windows。

## 代码签名

已决定申请 SignPath Foundation 的开源项目免费签名，签名政策见仓库根目录的 `CODE_SIGNING_POLICY.md`。SignPath 要求先有公开发布的版本；获批以前，安装时 SmartScreen 会提示“Windows 已保护你的电脑”，点“更多信息 → 仍要运行”即可。

## 固定标识（不要改动）

- 文本服务 CLSID：`{88A93C8C-0960-48A2-A4FF-025ED07758B0}`
- 键盘配置：86 为 `{E7DC6532-96BD-46B8-A0A0-56A28F16FF39}`，98 为 `{4DCCA463-21AE-4CAF-925A-31803140CD24}`
- 其余 GUID（保留键、隔间、语言栏按钮、显示属性、候选窗）见 `tsf/Globals.cpp`。
