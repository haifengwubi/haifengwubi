; 海峰五笔 Windows 安装程序（Inno Setup 6.5 及以上）
; 由 GitHub Actions 调用：ISCC /DAppVersion=10.0.0 platforms\windows\installer.iss
; 装入 32 位、64 位两套输入法 DLL 并注册，再把“海峰五笔86”“海峰五笔98”加进当前用户的键盘列表。

#ifndef AppVersion
  #define AppVersion "0.0.0"
#endif
#define Root "..\.."

[Setup]
AppId={{88A93C8C-0960-48A2-A4FF-025ED07758B0}
AppName=海峰五笔
AppVersion={#AppVersion}
AppVerName=海峰五笔 {#AppVersion}
AppPublisher=孙海峰
AppPublisherURL=https://haifengwubi.github.io
AppSupportURL=https://github.com/haifengwubi/haifengwubi/issues
DefaultDirName={autopf}\HaifengWubi
DisableProgramGroupPage=yes
DisableDirPage=auto
OutputDir={#Root}\build\windows
OutputBaseFilename=HaifengWubi-Setup
SetupIconFile=tsf\image\hf86.ico
UninstallDisplayName=海峰五笔
UninstallDisplayIcon={app}\hf86.ico
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
PrivilegesRequired=admin
ArchitecturesAllowed=x86compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
CloseApplications=no
ShowLanguageDialog=no
VersionInfoVersion={#AppVersion}
VersionInfoCompany=孙海峰
VersionInfoDescription=海峰五笔安装程序
VersionInfoCopyright=© 孙海峰，以 0BSD 许可发布

[Languages]
Name: "chs"; MessagesFile: "ChineseSimplified.isl"

[Messages]
FinishedLabel=海峰五笔已经装好。按 Win+空格 切换输入法，选“海峰五笔86”或“海峰五笔98”。%n%n如果列表里没有，请到“设置 → 时间和语言 → 语言和区域 → 中文（简体）→ 语言选项 → 键盘 → 添加键盘”里添加。

[Files]
Source: "{#Root}\build\windows\x64\Release\HaifengWubi.dll"; DestDir: "{app}\x64"; Flags: ignoreversion regserver restartreplace uninsrestartdelete 64bit; Check: Is64BitInstallMode
Source: "{#Root}\build\windows\x86\Release\HaifengWubi.dll"; DestDir: "{app}\x86"; Flags: ignoreversion regserver restartreplace uninsrestartdelete 32bit
Source: "{#Root}\build\windows\x64\Release\hfwb-setup.exe"; DestDir: "{app}"; Flags: ignoreversion; Check: Is64BitInstallMode
Source: "{#Root}\build\windows\x86\Release\hfwb-setup.exe"; DestDir: "{app}"; Flags: ignoreversion; Check: not Is64BitInstallMode
Source: "{#Root}\dist\windows\haifengwubi86.hfwb"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Root}\dist\windows\haifengwubi98.hfwb"; DestDir: "{app}"; Flags: ignoreversion
Source: "tsf\image\hf86.ico"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#Root}\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
Source: "tsf\LICENSE-SampleIME.txt"; DestDir: "{app}"; Flags: ignoreversion

[Run]
Filename: "{app}\hfwb-setup.exe"; Parameters: "/install"; Flags: runhidden runasoriginaluser waituntilterminated; StatusMsg: "正在把海峰五笔加入键盘列表……"

[UninstallRun]
Filename: "{app}\hfwb-setup.exe"; Parameters: "/uninstall"; Flags: runhidden waituntilterminated; RunOnceId: "RemoveKeyboards"
