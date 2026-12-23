# 临时：在 WPS 表格里真的打字。用法：apps.ps1 旧版DLL目录 新版DLL目录 typetest.exe
param($Old, $New, $Type)
$ErrorActionPreference = 'Continue'
$app = "$env:ProgramFiles\HaifengWubi"
$tip = '0804:{88A93C8C-0960-48A2-A4FF-025ED07758B0}{E7DC6532-96BD-46B8-A0A0-56A28F16FF39}'
New-Item -ItemType Directory -Force C:\hfwb-trace, shots | Out-Null
icacls C:\hfwb-trace /grant '*S-1-1-0:(OI)(CI)F' /grant '*S-1-15-2-1:(OI)(CI)F' | Out-Null
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices; using System.Text;
public static class U {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr x);
  public static string Title(IntPtr h) { var s = new StringBuilder(300); GetWindowText(h, s, 300); return s.ToString(); }
}
"@
$script:n = 0
function Shot($name) {
  $script:n++
  $b = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds
  $bmp = New-Object System.Drawing.Bitmap $b.Width, $b.Height
  [System.Drawing.Graphics]::FromImage($bmp).CopyFromScreen(0, 0, 0, 0, $bmp.Size)
  $bmp.Save(("$PWD\shots\{0:00}_{1}.png" -f $script:n, $name))
}
function Front { $h = [U]::GetForegroundWindow(); $p = 0; [U]::GetWindowThreadProcessId($h, [ref]$p) | Out-Null; "$((Get-Process -Id $p -ErrorAction SilentlyContinue).ProcessName) <$([U]::Title($h))>" }
function Bring($h) {
  for ($i = 0; $i -lt 10 -and [U]::GetForegroundWindow() -ne $h; $i++) {
    [U]::keybd_event(0x12, 0, 0, [UIntPtr]::Zero); [U]::keybd_event(0x12, 0, 2, [UIntPtr]::Zero)
    [U]::ShowWindow($h, 3) | Out-Null; [U]::SetForegroundWindow($h) | Out-Null; Start-Sleep -Milliseconds 300
  }
}
function Swap($from, $label) {
  foreach ($arch in 'x86', 'x64') {
    $src = "$from\$arch\HaifengWubi.dll"
    if (-not (Test-Path $src)) { continue }
    $dst = "$app\$arch\HaifengWubi.dll"
    Rename-Item $dst "HaifengWubi-$label-$(Get-Random).dll" -ErrorAction SilentlyContinue
    Copy-Item $src $dst
    Write-Host "  换上 $label $arch：$((Get-FileHash $dst).Hash.Substring(0,16))"
  }
}
# 用户的键盘列表：中文排第一，默认海峰五笔
$list = New-WinUserLanguageList zh-Hans-CN
$list[0].InputMethodTips.Clear(); $list[0].InputMethodTips.Add($tip)
$list.Add('en-US')
Set-WinUserLanguageList $list -Force
Set-WinDefaultInputMethodOverride -InputTip $tip
Start-Sleep -Seconds 3
Write-Host "默认输入法：$((Get-WinDefaultInputMethodOverride).InputMethodTip)"

Write-Host '== 装 WPS'
$url = 'https://official-package.wpscdn.cn/wps/download/WPS_Setup_30321.exe'
Invoke-WebRequest $url -OutFile wps.exe -MaximumRetryCount 3 -RetryIntervalSec 10
$hash = (Get-FileHash wps.exe).Hash
Write-Host "  $((Get-Item wps.exe).Length) 字节，$hash"
if ($hash -ne '72F900ABEB2B4F7B07CB2A33384E0B18652EC558B8109CB6EBA00195C8F1CD61') { Write-Host '校验值不对，不装'; exit 1 }
$sw = [Diagnostics.Stopwatch]::StartNew()
Start-Process .\wps.exe -ArgumentList '/S', '-agreelicense'
$et = $null
while ($sw.Elapsed.TotalSeconds -lt 420) {
  Start-Sleep -Seconds 10
  $et = Get-ChildItem "$env:LOCALAPPDATA\Kingsoft", "${env:ProgramFiles(x86)}\Kingsoft", "$env:ProgramFiles\Kingsoft", "$env:LOCALAPPDATA\kingsoft" -Recurse -Filter et.exe -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($et -and -not (Get-Process wps, WPS_Setup* -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$PWD*" })) { break }
}
Write-Host "  用时 $([int]$sw.Elapsed.TotalSeconds) 秒，et.exe：$($et.FullName) $($et.VersionInfo.FileVersion)"
Start-Sleep -Seconds 15
Shot 'installed'
Get-Process | Where-Object { $_.MainWindowHandle -ne 0 } | ForEach-Object { Write-Host "  窗口：$($_.ProcessName) <$($_.MainWindowTitle)>" }
if (-not $et) { exit 1 }

python -m pip install -q openpyxl
foreach ($turn in @(@('old', $Old), @('new', $New))) {
  $label = $turn[0]
  Write-Host "== WPS 表格：$label"
  Get-Process et, wps, wpp, wpscloudsvr, wpscenter -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep -Seconds 3
  Swap $turn[1] $label
  $book = "$PWD\$label.xlsx"
  python -c "import openpyxl,sys; w=openpyxl.Workbook(); w.active['A1']='x'; w.save(sys.argv[1])" $book
  & $Type session
  Start-Process $et.FullName -ArgumentList "`"$book`""
  Start-Sleep -Seconds 40
  Shot "$label-open"
  Get-Process | Where-Object { $_.MainWindowHandle -ne 0 } | ForEach-Object { Write-Host "  窗口：$($_.ProcessName) $($_.Id) <$($_.MainWindowTitle)>" }
  $w = Get-Process | Where-Object { $_.MainWindowTitle -like "*$label*" } | Select-Object -First 1
  if ($w) { Bring $w.MainWindowHandle }
  Write-Host "  前台：$(Front)"
  & $Type send '{ESC}{WAIT}{ESC}{WAIT}'
  Shot "$label-front"
  # 切到中文：打一个 g，看输入法收没收
  & $Type send '{DOWN}{WAIT}g{WAIT}{WAIT}'
  Shot "$label-g"
  $log = Get-ChildItem C:\hfwb-trace\*.log | Sort-Object LastWriteTime | Select-Object -Last 1
  $last = if ($log) { Get-Content $log.FullName | Where-Object { $_ -match 'down vk=47' } | Select-Object -Last 1 }
  Write-Host "  记录 $($log.Name)：$last"
  if ($last -notmatch 'eaten=1') { & $Type send '{ESC}{WAIT}{SHIFT}{WAIT}g{WAIT}'; Shot "$label-g2" }
  & $Type send '{ESC}{WAIT}{ESC}{WAIT}'
  foreach ($keys in '19.6{ENTER}', '{K1}{K9}{K.}{K6}{ENTER}', '{K.}{K5}{ENTER}', '1,234.5{ENTER}', '12:30{ENTER}', '5.5{ENTER}', 'g .{ENTER}', 'g 3.5{ENTER}') {
    & $Type send "$keys{WAIT}"
  }
  Start-Sleep -Seconds 1
  Shot "$label-typed"
  & $Type send '{^S}{WAIT}{WAIT}{WAIT}{WAIT}'
  Start-Sleep -Seconds 5
  Shot "$label-saved"
  python -X utf8 -c "import openpyxl,sys; s=openpyxl.load_workbook(sys.argv[1]).active; [print('   ',c.coordinate,repr(c.value)) for r in s.iter_rows() for c in r if c.value is not None]" $book
}
Get-Process et, wps -ErrorAction SilentlyContinue | Stop-Process -Force
Get-ChildItem C:\hfwb-trace | ForEach-Object { Write-Host "$($_.Name) $($_.Length)" }
Copy-Item C:\hfwb-trace trace -Recurse
