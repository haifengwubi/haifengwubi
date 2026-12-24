# 比较：浏览器下载的安装程序（带“来自互联网”的标记）双击运行，和用一行命令下载运行
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
New-Item -ItemType Directory shots -Force | Out-Null
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices; using System.Text;
public static class W {
  delegate bool P(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(P p, IntPtr l);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  public static List<string> All() {
    var r = new List<string>();
    EnumWindows((h, l) => { if (IsWindowVisible(h)) { var t = new StringBuilder(300); var c = new StringBuilder(300); GetWindowText(h, t, 300); GetClassName(h, c, 300); uint p; GetWindowThreadProcessId(h, out p);
      string n = ""; try { n = System.Diagnostics.Process.GetProcessById((int)p).ProcessName; } catch {} if (t.Length > 0) r.Add(n + " | " + c + " | " + t); } return true; }, IntPtr.Zero);
    return r;
  }
}
'@
function Shot($name) {
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  [System.Drawing.Graphics]::FromImage($bmp).CopyFromScreen(0, 0, 0, 0, $bmp.Size)
  $bmp.Save("$PWD\shots\$name.png")
}
function Reg($p, $n) { (Get-ItemProperty $p -Name $n -ErrorAction SilentlyContinue).$n }
"系统：$((Get-CimInstance Win32_OperatingSystem).Caption) $([Environment]::OSVersion.Version) $env:PROCESSOR_ARCHITECTURE"
$ex = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer'; $po = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
"原来的设置：SmartScreenEnabled=$(Reg $ex SmartScreenEnabled) 策略=$(Reg $po EnableSmartScreen)/$(Reg $po ShellSmartScreenLevel) 智能应用控制=$(Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy' VerifiedAndReputablePolicyState) UAC=$(Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' EnableLUA)/$(Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' ConsentPromptBehaviorAdmin)"
New-Item $po -Force -ErrorAction SilentlyContinue | Out-Null
Set-ItemProperty $po EnableSmartScreen 1 -Type DWord
Set-ItemProperty $po ShellSmartScreenLevel 'Warn'
Set-ItemProperty $ex SmartScreenEnabled 'Warn'
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer; Start-Sleep 8 }
$url = 'https://okuc.net/haifengwubi/download/HaifengWubi-Setup.exe'
Remove-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender' -Recurse -Force -ErrorAction SilentlyContinue
Set-MpPreference -DisableRealtimeMonitoring $false -DisableBehaviorMonitoring $false -DisableScriptScanning $false -DisableIOAVProtection $false -MAPSReporting Advanced -SubmitSamplesConsent SendSafeSamples -ErrorAction SilentlyContinue
Get-MpPreference | ForEach-Object { $_.ExclusionPath } | Where-Object { $_ } | ForEach-Object { Remove-MpPreference -ExclusionPath $_ -ErrorAction SilentlyContinue }
Update-MpSignature -ErrorAction SilentlyContinue; Start-Sleep 10
$mp = Get-MpComputerStatus
"Defender：实时防护=$($mp.RealTimeProtectionEnabled) 行为监视=$($mp.BehaviorMonitorEnabled) 下载扫描=$($mp.IoavProtectionEnabled) 病毒库=$($mp.AntivirusSignatureVersion)"
Get-Process WWAHost, UserOOBEBroker -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
function Clean { Get-Process | Where-Object { $_.ProcessName -match '^(HaifengWubi|is-|hfwb)' -or $_.MainWindowTitle -match '海峰五笔' } | Stop-Process -Force -ErrorAction SilentlyContinue; Get-Process smartscreen, CHXSmartScreen, WWAHost, UserOOBEBroker -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep 2 }
function Watch($name, $sec) {
  for ($i = 0; $i -lt $sec; $i += 3) {
    Start-Sleep 3
    $w = [W]::All() | Where-Object { $_ -match '海峰五笔|HaifengWubi|smartscreen|SmartScreen|Windows protected|保护' }
    if ($w) { break }
  }
  Start-Sleep 3; Shot $name
  "  窗口：$(([W]::All()) -join ' ;; ')"
  "  进程：$((Get-Process | Where-Object { $_.ProcessName -match 'HaifengWubi|smartscreen|consent' } | ForEach-Object ProcessName | Sort-Object -Unique) -join '、')"
}

foreach ($sh in 'powershell', 'pwsh') {
  "`n一、一行命令（$sh）"
  $f = "$env:TEMP\HaifengWubi-Setup.exe"
  Remove-Item $f -Force -ErrorAction SilentlyContinue
  $line = '$f="$env:TEMP\HaifengWubi-Setup.exe"; irm https://okuc.net/haifengwubi/download/HaifengWubi-Setup.exe -OutFile $f; if($?){start $f}'
  # 从标准输入送进去，等于在窗口里粘贴一行再回车
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $line | & $sh -NoLogo -NoProfile -Command -
  "  下载并启动用了 $([math]::Round($sw.Elapsed.TotalSeconds, 1)) 秒，$sh 版本 $(& $sh -NoProfile -Command '$PSVersionTable.PSVersion.ToString()')"
  "  文件 $((Get-Item $f -ErrorAction SilentlyContinue).Length) 字节，SHA-256 $((Get-FileHash $f).Hash.ToLower())"
  "  标记：$(if (Get-Item $f -Stream Zone.Identifier -ErrorAction SilentlyContinue) { '有' } else { '没有' })"
  Watch "b_$sh" 45
  Clean
}

"`n二、双击浏览器下载的安装程序"
$a = "$env:USERPROFILE\Downloads\HaifengWubi-Setup.exe"
New-Item -ItemType Directory (Split-Path $a) -Force | Out-Null
$ProgressPreference = 'SilentlyContinue'
Invoke-WebRequest $url -OutFile $a
Set-Content $a -Stream Zone.Identifier -Value "[ZoneTransfer]`r`nZoneId=3`r`nReferrerUrl=https://okuc.net/haifengwubi/`r`nHostUrl=$url"
"  标记：$((Get-Content $a -Stream Zone.Identifier) -join ' ')"
explorer.exe $a
Watch 'a_browser' 45
Clean

"`n三、网址不对时，不应当启动任何东西"
Remove-Item "$env:TEMP\HaifengWubi-Setup.exe" -Force -ErrorAction SilentlyContinue
'$f="$env:TEMP\HaifengWubi-Setup.exe"; irm https://okuc.net/haifengwubi/download/no-such-file.exe -OutFile $f; if($?){start $f; "启动了"}else{"没有启动"}' | powershell -NoLogo -NoProfile -Command - 2>&1 | Select-Object -Last 3

"`n四、Defender 有没有报过什么"
$d = Get-MpThreatDetection -ErrorAction SilentlyContinue
if ($d) { $d | ForEach-Object { "  $($_.ThreatID) $($_.Resources -join ',')" } } else { '  没有' }
