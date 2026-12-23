; 海峰五笔 Windows 安装程序（Inno Setup 6.5 及以上）
; 由 GitHub Actions 调用：ISCC /DAppVersion=10.0.1 platforms\windows\installer.iss
; 版本不变、只重打安装包时，另加 /DRespin=打包号（取自 RESPIN，见 RELEASING.md），版本显示成 10.0.1-2
; 装入并注册输入法 DLL，再把“海峰五笔”加进当前用户的键盘列表（86、98 方案在设置里选）：
;   x64 版 Windows：x64 版 DLL 供 64 位程序用，x86 版供 32 位程序用；
;   Arm 版 Windows：Arm64X 版 DLL 一个文件同时供 Arm64 程序和 x64 程序用，x86 版供 32 位程序用。

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#ifdef Respin
  #define FullVersion AppVersion + "-" + Str(Respin)
  #define FileVersion AppVersion + "." + Str(Respin)
#else
  #define FullVersion AppVersion
  #define FileVersion AppVersion
#endif
#define Root "..\.."

[Setup]
AppId={{88A93C8C-0960-48A2-A4FF-025ED07758B0}
AppName=海峰五笔
AppVersion={#FullVersion}
AppVerName=海峰五笔 {#FullVersion}
AppPublisher=孙海峰
AppPublisherURL=https://okuc.net/haifengwubi/
AppSupportURL=https://github.com/haifengwubi/haifengwubi/issues
DefaultDirName={autopf}\HaifengWubi
DisableProgramGroupPage=yes
DisableDirPage=auto
OutputDir={#Root}\build\windows
OutputBaseFilename=HaifengWubi-Setup
SetupIconFile=tsf\image\hf.ico
UninstallDisplayName=海峰五笔
UninstallDisplayIcon={app}\hf.ico
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesAllowed=x86compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
CloseApplications=no
ShowLanguageDialog=no
VersionInfoVersion={#FileVersion}
VersionInfoCompany=孙海峰
VersionInfoDescription=海峰五笔安装程序
VersionInfoCopyright=© 孙海峰，以 BSD 三条款许可发布

[Languages]
Name: "chs"; MessagesFile: "ChineseSimplified.isl"

[Messages]
FinishedLabel=海峰五笔已经装好。按 Win+空格 切换输入法，选“海峰五笔”。%n%n86 版、98 版方案和词库（无词库、小词库、中词库、大词库）在设置里选：右键单击任务栏上的“中/英”图标，或在开始菜单里打开“海峰五笔设置”。%n%n如果输入法列表里没有，请到“设置 → 时间和语言”里添加：Windows 11 在“语言和区域 → 中文（简体）→ 语言选项 → 键盘 → 添加键盘”，Windows 10 在“语言 → 中文（中华人民共和国）→ 选项 → 添加键盘”。

[InstallDelete]
; 早期测试版在 Arm 版 Windows 上装的是 x64 版 DLL，Arm64 程序载入不了，换成 Arm64X 版后删掉
Type: files; Name: "{app}\x64\HaifengWubi.dll"; Check: IsArm64

[Files]
Source: "{#Root}\build\windows\x64\Release\HaifengWubi.dll"; DestDir: "{app}\x64"; Flags: ignoreversion regserver restartreplace uninsrestartdelete 64bit; Check: Is64BitInstallMode and not IsArm64
Source: "{#Root}\build\windows\arm64ec\Release\HaifengWubi.dll"; DestDir: "{app}\arm64x"; Flags: ignoreversion regserver restartreplace uninsrestartdelete 64bit; Check: Is64BitInstallMode and IsArm64
Source: "{#Root}\build\windows\x86\Release\HaifengWubi.dll"; DestDir: "{app}\x86"; Flags: ignoreversion regserver restartreplace uninsrestartdelete 32bit
Source: "{#Root}\build\windows\x64\Release\hfwb-setup.exe"; DestDir: "{app}"; Flags: ignoreversion; Check: Is64BitInstallMode and not IsArm64
Source: "{#Root}\build\windows\arm64\Release\hfwb-setup.exe"; DestDir: "{app}"; Flags: ignoreversion; Check: Is64BitInstallMode and IsArm64
Source: "{#Root}\build\windows\x86\Release\hfwb-setup.exe"; DestDir: "{app}"; Flags: ignoreversion; Check: not Is64BitInstallMode
Source: "{#Root}\build\windows\x64\Release\hfwb-settings.exe"; DestDir: "{app}"; Flags: ignoreversion; Check: Is64BitInstallMode and not IsArm64
Source: "{#Root}\build\windows\arm64\Release\hfwb-settings.exe"; DestDir: "{app}"; Flags: ignoreversion; Check: Is64BitInstallMode and IsArm64
Source: "{#Root}\build\windows\x86\Release\hfwb-settings.exe"; DestDir: "{app}"; Flags: ignoreversion; Check: not Is64BitInstallMode
; 码表和联想词表由正在打字的程序以内存映射打开，升级时可能占用，届时重启后替换
Source: "{#Root}\dist\windows\haifengwubi86.hfwb"; DestDir: "{app}"; Flags: ignoreversion restartreplace uninsrestartdelete
Source: "{#Root}\dist\windows\haifengwubi98.hfwb"; DestDir: "{app}"; Flags: ignoreversion restartreplace uninsrestartdelete
Source: "{#Root}\dist\windows\haifengwubi.hfwa"; DestDir: "{app}"; Flags: ignoreversion restartreplace uninsrestartdelete
Source: "{#Root}\dist\windows\tghz2013.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Root}\dist\windows\gbk.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "tsf\image\hf.ico"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Root}\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
Source: "tsf\LICENSE-SampleIME.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "LICENSE-ChineseSimplified.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\海峰五笔设置"; Filename: "{app}\hfwb-settings.exe"; IconFilename: "{app}\hf.ico"; Comment: "五笔方案、词库、候选窗、切换键等设置"

[Run]
Filename: "{app}\hfwb-setup.exe"; Parameters: "/install"; Flags: runhidden runasoriginaluser waituntilterminated; StatusMsg: "正在把海峰五笔加入键盘列表……"

[UninstallRun]
Filename: "{app}\hfwb-setup.exe"; Parameters: "/uninstall"; Flags: runhidden waituntilterminated; RunOnceId: "RemoveKeyboards"
