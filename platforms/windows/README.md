# Windows

## 输入法模块（TSF 文本服务）

源码在 `tsf/`，以微软官方示例库 Windows-classic-samples 里的 SampleIME（MIT 许可，见 `tsf/LICENSE-SampleIME.txt`）为底子改写。TSF 文本服务和微软拼音、微软五笔属于同一类系统模块，装好后与它们并列在简体中文的键盘列表里。

系统要求：Windows 10 或 Windows 11，x64、Arm64 和 32 位（x86）版都能装；安装程序最低要求 Windows 10，Windows 7、8.1 装不上。GitHub Actions 上每次构建都在 Windows Server 2022、2025（输入法框架与 Windows 10、11 相同）和 Arm 版 Windows 11 上真装一遍；32 位版 Windows 和 Arm 版 Windows 10 没有实测。

在样例基础上的主要改动（代码里都以“海峰五笔”注释标出）：

- 只注册一个键盘配置“海峰五笔”，图标是圆角方块上的海峰五笔的标志：直角 S 中间一条略斜的竖线（暗含 S、h、f，即孙海峰 Shf，乍看又像“五”字）；底块左深蓝（#183C78）、右深红（#8B1E1E），以斜竖的中线为界；浅灰白（#E8E8E8）的字约占底块的 65%，四周留出空当；笔画与键盘列表里系统“五”同样粗（按屏幕实际发出的光折算，150% 缩放下约 2.7 像素，即图标边长的 9%）。86 版、98 版是设置里的“五笔方案”（默认 86），换了方案在开始打下一个编码时换码表。早期测试版单独的“海峰五笔98”键盘配置在注册和安装时自动注销、移出键盘列表。
- 码表改用二进制文件 `haifengwubi86.hfwb`、`haifengwubi98.hfwb`（格式见 `tsf/HfwbTable.h`，由 `tools/hfwb.py` 生成并逐条还原核对），以只读内存映射打开，多个程序共用一份内存；查询一律精确匹配，候选保持码表顺序。每个文件收大词库的全部条目，每条带档位（单字、小词库、中词库才有、大词库才有），设置里的“词库”（无词库、小词库、中词库、大词库，默认中词库）决定查到哪一档；按档筛出的结果与四份主码表逐条一致。
- 候选窗重写（`tsf/CandidateWindow.cpp`、`tsf/CandidateRenderer.cpp`），样式仿照 Windows 11 自带的拼音、五笔：默认横排，可改竖排；Direct2D、DirectWrite 绘制，生僻字自动换用别的字体；跟随系统深浅色和强调色（也可固定深色或浅色），高对比度时用系统配色；Windows 11 上由系统画圆角、细边框和阴影；序号、翻页箭头、鼠标悬停与点选；没有候选时自动隐藏；贴近屏幕边缘时改到编码上方。
- 正在打的编码用程序自己的文字颜色，下面加点线。
- 设置程序 `hfwb-settings.exe`（`tsf/settings/`）：外观、输入、五笔（含五笔方案）、词库（含词库档位）四页，选项与 macOS 版一致。设置存于 `HKCU\Software\HaifengWubi`，只写改动过的项；输入法至多每秒重读一次，改了马上生效。开始菜单有“海峰五笔设置”，右键单击任务栏的“中/英”图标也能打开，系统的键盘“选项”按钮（`ITfFnConfigure`）同样会打开它。
- 右键菜单：中文输入、全角字符、中文标点三个开关，以及设置、编辑自定义短语、打开主页。
- 规则（括号里是可在设置里改的）：逐码出候选，每页 5 个（3–9）；四码唯一自动上屏、第五码顶字（可关）；空格上屏高亮的候选，空码时空格清除；数字选重（可加分号、引号选第二、三个）；`-` `=`、PageUp/PageDown 翻页，横排时 ← → 移动高亮、↑ ↓ 翻页，竖排时反过来；回车上屏编码字母（或清除）；Esc 清除；四码空码（可自动清除、提示音）；新打开的程序里，一开始是中文状态；单按 Shift 切换中英文（或单按 Ctrl、不用；切换时已打的编码上屏为字母或清除）；Shift+空格切换全半角；Ctrl+. 切换中英文标点（改的是设置，所有程序一致）；英文状态下所有键原样交给程序；打编码时按标点、符号，先上屏首选，再出这个字符；按着 Shift 打一个大写字母，就转成英文接着打，大小写、长短不限，如 iPhone、Python，按空格、回车整串上屏，按数字、标点、符号先把整串上屏再出这个字符，退格把大写字母删完了又回到编码，Esc 清除；正打着编码的，编码字母并进这一串，只有打满四码、有候选的先上屏首选，如“维生素C”；大写锁定时，字母直接出大写英文，按着 Shift 出小写，标点也出英文的；数字后的句号、逗号、冒号保持英文，小键盘的小数点一律出小数点；`^` `_` 分别上屏“……”“——”；书名号按层次出，第一层《》，里层〈〉。
- 调整词频（默认开）：同码候选按上屏次数排，次数相同的保持码表顺序，一码、二码不调序。记录在 `%APPDATA%\HaifengWubi\freq86.*`、`freq98.*`：汇总文件加流水文件，在具名互斥量里读写，多个程序同时打字也互相可见、不会覆盖。
- 字符集（全部汉字、GBK 汉字、通用规范汉字 8105 字）、逐码提示（打一至三码时列出下一码各编码的首选并标出还差的那一码）、Z 键万能查询（默认开：编码里的 z 代任意一个字母，先列与所打编码完全相同的候选，再按名次列出相配编码的字词，并用小字标出完整编码；不自动上屏，也不记调频）、自定义短语（`%APPDATA%\HaifengWubi\custom_phrases.txt`，排在候选最前面，改了自动重读）、联想词语（上屏后列出以它开头的常用词，按实测词频排列；只在大词库里的词，选用大词库时才列出；数字键或空格选用，Esc 收起）。附加数据随安装程序装在码表旁边：`tghz2013.txt`、`gbk.txt`、`haifengwubi.hfwa`（联想词表，格式见 `tsf/HfwbData.cpp`）。
- 任务栏的“中/英”图标随任务栏深浅色换用深色或白色。

## 构建

需要 Visual Studio 2022（含 C++ 桌面开发）和 CMake：

```bat
python tools\hfwb.py build
cmake -S platforms\windows\tsf -B build\windows\x64 -A x64
cmake --build build\windows\x64 --config Release
cmake -S platforms\windows\tsf -B build\windows\x86 -A Win32
cmake --build build\windows\x86 --config Release
"%ProgramFiles(x86)%\Inno Setup 6\ISCC.exe" /DAppVersion=10.0.1 platforms\windows\installer.iss
```

生成 `build\windows\HaifengWubi-Setup.exe`。GitHub Actions 的 `Windows` 流程做的就是这几步。Windows 用的 .ico 由 `tools/make_win_icons.py` 生成：键盘图标 `hf.ico` 各尺寸单独绘制，笔画与系统“五”同样粗，各笔画的上边、左边对齐整像素（画法见 `tools/brand_raster.py`，标志字形见 `tools/shf_glyph.py`）。macOS 程序包的图标和主页的图标 `icons/haifengwubi.svg` 是同一画法，只是字用纯白，由 `tools/make_brand_icon.py` 生成；它另生成一份黑白的 `icons/haifengwubi-mono.svg`，供只能用单色的地方用。

## 安装程序

`installer.iss`（Inno Setup 6.5 及以上，中文界面文字见 `ChineseSimplified.isl`，来源和许可见仓库根目录的 NOTICE.md）：

- 装入并注册输入法 DLL，各类程序里都能用：x64 版 Windows 装 x64 版（`x64\`）和 x86 版（`x86\`）；Arm 版 Windows 装 Arm64X 版（`arm64x\`，一个文件同时供 Arm64 程序和 x64 程序载入）和 x86 版，设置程序等也换成 Arm64 原生版。码表、联想词表、字集装在安装目录；
- 在开始菜单放“海峰五笔设置”；
- 以当前用户身份运行 `hfwb-setup.exe /install`：“海峰五笔”不在用户的键盘列表里才加入；已经在的（升级安装）不再调用系统的 `InstallLayoutOrTip`，以免重新套用键盘列表时惊动别的键盘（例如远程桌面会话临时带进来的英文键盘）；顺带删掉早期测试版留下的“海峰五笔98”空条目；
- 卸载时先移出键盘列表，再注销 DLL；
- 正在使用中的文件（输入法 DLL、码表、联想词表），升级时重启后才换上，卸载时重启后删除，安装程序会在最后要求重启；刚卸载过、还没有重启的机器上要重装，安装程序会先要求重启。

Arm 版 Windows（如 Apple 芯片 Mac 上的 Windows 11 虚拟机、骁龙笔记本）上，系统自带的程序多是 Arm64 原生程序，载入不了 x64 版 DLL，所以用 Arm64X 版：先以 `-A ARM64 -DBUILD_AS_ARM64X=ARM64` 构建，再以 `-A ARM64EC -DBUILD_AS_ARM64X=ARM64EC` 构建，第二次得到的 `HaifengWubi.dll` 即 Arm64X 文件（见 `tsf/arm64x.cmake`，需 Visual Studio 17.11 及以上）。

GitHub Actions 的 `Windows` 流程构建后，在 x64 版和 Arm 版 Windows 上各真装一遍：核对键盘列表原有的键盘一个不少；用 `hfwb-loadtest`（`tsf/test/loadtest.cpp`）分别以 x86、x64、Arm64 程序载入输入法、调用 `ActivateEx` 并像按 Win+空格 那样切换到海峰五笔；用 `hfwb-typetest`（`tsf/test/typetest.cpp`）真的打字，核对上屏的字；再核对升级安装不改动键盘列表，卸载后注册信息清除。另在干净的机器上装最新的正式版，写好设置、自定义短语和调频记录，再升级到这一次编的，核对三样都原样留着、新版也读得出。

## 代码签名

安装程序没有代码签名，安装时 SmartScreen 会提示“Windows 已保护你的电脑”，点“更多信息 → 仍要运行”即可。签名办法见仓库根目录的 `CODE_SIGNING_POLICY.md`。

## 固定标识（不要改动）

- 文本服务 CLSID：`{88A93C8C-0960-48A2-A4FF-025ED07758B0}`
- 键盘配置“海峰五笔”：`{E7DC6532-96BD-46B8-A0A0-56A28F16FF39}`（原 86 的配置沿用下来）；早期测试版的 98 配置 `{4DCCA463-21AE-4CAF-925A-31803140CD24}` 只用来注销，不要拿作他用
- 其余 GUID（保留键、隔间、语言栏按钮、显示属性、候选窗）见 `tsf/Globals.cpp`；单按 Ctrl 切换用的保留键为 `{E473651F-55D7-4B0F-ACDC-2B3D4F03827A}`。
