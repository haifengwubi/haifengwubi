# 临时：看新开的软件里中英文状态怎么变。用法：state.ps1 安装包 typetest.exe 带记录的DLL
param($Setup, $Type, $Dll, $NewType)
$ErrorActionPreference = 'Continue'
$tip = '0804:{88A93C8C-0960-48A2-A4FF-025ED07758B0}{E7DC6532-96BD-46B8-A0A0-56A28F16FF39}'
New-Item -ItemType Directory -Force shots | Out-Null
Add-Type -AssemblyName System.Drawing, System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices; using System.Text;
public static class U {
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int n);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint p);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr p, IntPtr after, string cls, string title);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern IntPtr SendMessage(IntPtr h, uint m, IntPtr w, StringBuilder l);
  [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr x);
  public static string Title(IntPtr h) { var s = new StringBuilder(300); GetWindowText(h, s, 300); return s.ToString(); }
  public static string EditText(IntPtr h) {
    IntPtr e = FindWindowEx(h, IntPtr.Zero, "Edit", null); if (e == IntPtr.Zero) return null;
    var s = new StringBuilder(1000); SendMessage(e, 0x000D, new IntPtr(1000), s); return s.ToString();
  }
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
$script:bad = 0
function Check($got, $want, $what) {
  $ok = "$got" -ceq "$want"
  if (-not $ok) { $script:bad++ }
  Write-Host "$(if ($ok) { '[通过]' } else { '[失败]' }) ${what}：$got$(if (-not $ok) { "，应该是 $want" })"
}
Start-Process $Setup -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-' -Wait
Start-Sleep -Seconds 4
Write-Host "装的是：$((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{88A93C8C-0960-48A2-A4FF-025ED07758B0}_is1').DisplayName) $((Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{88A93C8C-0960-48A2-A4FF-025ED07758B0}_is1').DisplayVersion)，安装包 SHA-256 $((Get-FileHash $Setup).Hash)"
New-Item -ItemType Directory -Force C:\hfwb-trace | Out-Null
icacls C:\hfwb-trace /grant '*S-1-1-0:(OI)(CI)F' /grant '*S-1-15-2-1:(OI)(CI)F' | Out-Null
Write-Host '== 新的打字测试，用还没改的 DLL：第一项应当不过'
& $NewType | Select-Object -First 6 | ForEach-Object { Write-Host "  $_" }
if ($Dll) {
  $dst = "$env:ProgramFiles\HaifengWubi\$(if ($Dll -like '*x86*') { 'x86' } else { 'x64' })\HaifengWubi.dll"
  Rename-Item $dst "HaifengWubi-$(Get-Random).dll"; Copy-Item $Dll $dst
  Write-Host "换上 $dst $((Get-FileHash $dst).Hash.Substring(0,16))"
}
Write-Host '== 新的打字测试，用改过的 DLL'
foreach ($way in 'direct', 'window', 'associate') {
  if ($way -eq 'associate') { $env:HFWB_ASSOCIATE = '1' }
  Write-Host "  --- $way"
  & $NewType $way | Where-Object { $_ -match '失败|全部通过|不算|一开始|前台|关联' } | Select-Object -First 12 | ForEach-Object { Write-Host "  $_" }
  Get-Content C:\hfwb-trace\compartments.log -Encoding utf8 | Where-Object { $_ -match 'typetest' } | Select-Object -First 24 | ForEach-Object { Write-Host "    $_" }
  Remove-Item C:\hfwb-trace\compartments.log
}
$env:HFWB_ASSOCIATE = $null
# 用户的键盘列表：中文排第一，默认海峰五笔
$list = New-WinUserLanguageList zh-Hans-CN
$list[0].InputMethodTips.Clear(); $list[0].InputMethodTips.Add($tip)
$list.Add('en-US')
Set-WinUserLanguageList $list -Force
Set-WinDefaultInputMethodOverride -InputTip $tip
Start-Sleep -Seconds 3
Write-Host "默认输入法：$((Get-WinDefaultInputMethodOverride).InputMethodTip)"

Write-Host '== 记事本、Chrome、Edge、Firefox：打开就打，不按 Shift'
$page = "$PWD\page.html"
'<html><head><meta charset="utf-8"><title>hfwb</title></head><body><textarea id="t" autofocus rows="4" cols="60"></textarea><script>t.oninput=()=>{document.title="hfwb "+t.value};onload=()=>t.focus()</script></body></html>' | Set-Content $page -Encoding utf8
$others = @(
  @{ name = 'notepad'; exe = "$env:windir\System32\notepad.exe"; args = '' },
  @{ name = 'chrome'; exe = "$env:ProgramFiles\Google\Chrome\Application\chrome.exe"; args = "--no-first-run --no-default-browser-check --user-data-dir=$PWD\cd `"file:///$($page -replace '\\','/')`"" },
  @{ name = 'msedge'; exe = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"; args = "--no-first-run --no-default-browser-check --user-data-dir=$PWD\ed `"file:///$($page -replace '\\','/')`"" }
)
New-Item -ItemType Directory -Force ff | Out-Null
@('datareporting.policy.dataSubmissionPolicyBypassNotification', 'trailhead.firstrun.didSeeAboutWelcome', 'termsofuse.bypassNotification') | ForEach-Object { "user_pref(`"$_`", true);" } | Set-Content ff\user.js
@('browser.aboutwelcome.enabled', 'browser.shell.checkDefaultBrowser', 'browser.sessionstore.resume_from_crash') | ForEach-Object { "user_pref(`"$_`", false);" } | Add-Content ff\user.js
'user_pref("browser.startup.homepage_override.mstone", "ignore");' | Add-Content ff\user.js
$others += @{ name = 'firefox'; exe = "$env:ProgramFiles\Mozilla Firefox\firefox.exe"; args = "-no-remote -profile $PWD\ff `"file:///$($page -replace '\\','/')`"" }
foreach ($o in $others) {
  & $Type session
  if ($o.args) { Start-Process $o.exe -ArgumentList $o.args } else { Start-Process $o.exe }
  Start-Sleep -Seconds 12
  $w = Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $_.ProcessName -like "$($o.name)*" } | Select-Object -First 1
  if (-not $w) { Write-Host "  没有 $($o.name) 的窗口"; continue }
  $h = $w.MainWindowHandle
  Bring $h
  Write-Host "  前台：$(Front)"
  & $Type send '{WAIT}g {WAIT}19.6,{K1}{K9}{K.}{K6}{WAIT}g .{WAIT}vb!vb/vb$vb7 {WAIT}{WAIT}'
  Start-Sleep -Seconds 1
  $text = if ($o.name -eq 'notepad') { [U]::EditText($h) } else { ([U]::Title($h) -replace '^hfwb ', '') -replace ' [-–—] .*$', '' }
  Check $text '一19.6,19.6一。好！好/好￥好' $o.name
  Shot $o.name
  # 再按一下 Shift，换到别的窗口又回来，开新标签页，各打一个字
  & $Type send '{SHIFT}{WAIT}g {WAIT}'
  Write-Host "  按过 Shift：$([U]::Title($h))"
  if ($o.name -ne 'notepad') {
    $np = Start-Process notepad.exe -PassThru; Start-Sleep -Seconds 4
    Write-Host "  前台：$(Front)"
    & $Type send 'g {WAIT}'
    Bring $h; Start-Sleep -Seconds 1
    Write-Host "  前台：$(Front)"
    & $Type send '{WAIT}g {WAIT}'
    Write-Host "  换回来：$([U]::Title($h))"
    & $Type send '{^T}{WAIT}{WAIT}{WAIT}g {WAIT}{WAIT}'
    Shot "$($o.name)-newtab"
    & $Type send '{^W}{WAIT}{WAIT}'
    Stop-Process -Id $np.Id -Force -ErrorAction SilentlyContinue
  }
  Get-Content C:\hfwb-trace\compartments.log -Encoding utf8 | Where-Object { $_ -match " $($o.name)" } | Select-Object -First 90 | ForEach-Object { Write-Host "    $_" }
  Get-Process $o.name -ErrorAction SilentlyContinue | Stop-Process -Force
  Start-Sleep -Seconds 2
}
Copy-Item C:\hfwb-trace trace -Recurse
if ($script:bad) { Write-Host "有 $($script:bad) 项不对"; exit 1 }
Write-Host '全部通过'
