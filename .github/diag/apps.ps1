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
# 国内版的下载点在国外很慢（每条连接不到 100 KB/s），分 32 段同时取，校验值对了才装；取不到就用国际版
$cn = @{ url = 'https://official-package.wpscdn.cn/wps/download/WPS_Setup_30321.exe'; size = 314032464; hash = '72F900ABEB2B4F7B07CB2A33384E0B18652EC558B8109CB6EBA00195C8F1CD61'; args = @('/S', '-agreelicense') }
$intl = @{ url = 'https://wdl1.pcfg.cache.wpscdn.com/wpsdl/wpsoffice/download/12.2.0.23196/500.1001/WPSOffice_23196.exe'; hash = '12417429E8A02E43CB089AB4A2CB449A9F15AD428AF69F1F2F5277571046DDBD'; args = @('-S', '-agreelicense') }
$parts = 32; $chunk = [int][math]::Ceiling($cn.size / $parts)
$t0 = Get-Date
$jobs = 0..($parts - 1) | ForEach-Object {
  $a = [long]$_ * $chunk; $b = [math]::Min([long]$cn.size, $a + $chunk) - 1
  Start-Process curl.exe -ArgumentList "-sSL --retry 5 --speed-limit 5000 --speed-time 30 -r $a-$b -o part$_.bin $($cn.url)" -NoNewWindow -PassThru
}
$jobs | Wait-Process -Timeout 420 -ErrorAction SilentlyContinue
$jobs | Where-Object { -not $_.HasExited } | Stop-Process -Force -ErrorAction SilentlyContinue
cmd /c "copy /b $((0..($parts - 1) | ForEach-Object { "part$_.bin" }) -join '+') wps.exe" | Out-Null
$use = $cn
$hash = (Get-FileHash wps.exe).Hash
Write-Host "  国内版 $((Get-Item wps.exe).Length) 字节，用时 $([int]((Get-Date) - $t0).TotalSeconds) 秒，校验值$(if ($hash -eq $cn.hash) { '对' } else { '不对' })"
if ($hash -ne $cn.hash) {
  $use = $intl
  curl.exe -sSL --retry 3 -o wps.exe $intl.url
  $hash = (Get-FileHash wps.exe).Hash
  Write-Host "  国际版 $((Get-Item wps.exe).Length) 字节，校验值$(if ($hash -eq $intl.hash) { '对' } else { '不对' })"
  if ($hash -ne $intl.hash) { exit 1 }
}
Remove-Item part*.bin -ErrorAction SilentlyContinue
$sw = [Diagnostics.Stopwatch]::StartNew()
Start-Process .\wps.exe -ArgumentList $use.args
$et = $null
while ($sw.Elapsed.TotalSeconds -lt 300) {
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
Start-Sleep -Seconds 2
Write-Host '== 别的软件（旧版），看它们怎么交键'
Swap $Old 'old2'
$page = "$PWD\page.html"
'<html><head><meta charset="utf-8"><title>hfwb</title></head><body><textarea id="t" autofocus rows="4" cols="60"></textarea><script>t.oninput=()=>{document.title="hfwb "+t.value};onload=()=>t.focus()</script></body></html>' | Set-Content $page -Encoding utf8
$others = @(
  @{ name = 'notepad'; exe = "$env:windir\System32\notepad.exe"; args = '' },
  @{ name = 'chrome'; exe = "$env:ProgramFiles\Google\Chrome\Application\chrome.exe"; args = "--no-first-run --no-default-browser-check --user-data-dir=$PWD\cd `"file:///$($page -replace '\\','/')`"" },
  @{ name = 'msedge'; exe = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"; args = "--no-first-run --no-default-browser-check --user-data-dir=$PWD\ed `"file:///$($page -replace '\\','/')`"" },
  @{ name = 'firefox'; exe = "$env:ProgramFiles\Mozilla Firefox\firefox.exe"; args = "-no-remote `"file:///$($page -replace '\\','/')`"" }
)
foreach ($o in $others) {
  if (-not (Test-Path $o.exe)) { Write-Host "  没有 $($o.name)"; continue }
  if ($o.args) { Start-Process $o.exe -ArgumentList $o.args } else { Start-Process $o.exe }
  Start-Sleep -Seconds 12
  $w = Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $_.ProcessName -like "$($o.name)*" } | Select-Object -First 1
  if ($w) { Bring $w.MainWindowHandle }
  Write-Host "  前台：$(Front)"
  & $Type send '{WAIT}g{WAIT}'
  $log = Get-ChildItem "C:\hfwb-trace\$($o.name)*.log" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime | Select-Object -Last 1
  $last = if ($log) { Get-Content $log.FullName | Where-Object { $_ -match 'down vk=47' } | Select-Object -Last 1 }
  if ($last -notmatch 'eaten=1') { & $Type send '{BS}{WAIT}{SHIFT}{WAIT}' } else { & $Type send '{ESC}{WAIT}' }
  & $Type send '19.6{WAIT} {WAIT}{K1}{K9}{K.}{K6}{WAIT} {WAIT}g .{WAIT}'
  Start-Sleep -Seconds 1
  Write-Host "  打完：$(Front)"
  Shot $o.name
  Get-Process $o.name -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep -Seconds 2
}
Get-ChildItem C:\hfwb-trace | ForEach-Object { Write-Host "$($_.Name) $($_.Length)" }
Copy-Item C:\hfwb-trace trace -Recurse
