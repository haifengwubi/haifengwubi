# 临时：装上新的安装包，在真的软件里打字。用法：final.ps1 安装包 typetest.exe
param($Setup, $Type, $Dll)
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
if ($Dll) {
  $dst = "$env:ProgramFiles\HaifengWubi\$(if ($Dll -like '*x86*') { 'x86' } else { 'x64' })\HaifengWubi.dll"
  Rename-Item $dst "HaifengWubi-$(Get-Random).dll"; Copy-Item $Dll $dst
  Write-Host "换上 $dst $((Get-FileHash $dst).Hash.Substring(0,16))"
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
$cn = @{ url = 'https://official-package.wpscdn.cn/wps/download/WPS_Setup_30321.exe'; size = 314032464; hash = '72F900ABEB2B4F7B07CB2A33384E0B18652EC558B8109CB6EBA00195C8F1CD61' }
$parts = 32; $chunk = [int][math]::Ceiling($cn.size / $parts)
$t0 = Get-Date
$jobs = 0..($parts - 1) | ForEach-Object {
  $a = [long]$_ * $chunk; $b = [math]::Min([long]$cn.size, $a + $chunk) - 1
  Start-Process curl.exe -ArgumentList "-sSL --retry 5 --speed-limit 5000 --speed-time 30 -r $a-$b -o part$_.bin $($cn.url)" -NoNewWindow -PassThru
}
$jobs | Wait-Process -Timeout 420 -ErrorAction SilentlyContinue
$jobs | Where-Object { -not $_.HasExited } | Stop-Process -Force -ErrorAction SilentlyContinue
cmd /c "copy /b $((0..($parts - 1) | ForEach-Object { "part$_.bin" }) -join '+') wps.exe" | Out-Null
$hash = (Get-FileHash wps.exe).Hash
Write-Host "  $((Get-Item wps.exe).Length) 字节，用时 $([int]((Get-Date) - $t0).TotalSeconds) 秒，校验值$(if ($hash -eq $cn.hash) { '对' } else { '不对' })"
if ($hash -ne $cn.hash) { exit 1 }
Remove-Item part*.bin -ErrorAction SilentlyContinue
$sw = [Diagnostics.Stopwatch]::StartNew()
Start-Process .\wps.exe -ArgumentList '/S', '-agreelicense'
$et = $null
while ($sw.Elapsed.TotalSeconds -lt 900) {
  Start-Sleep -Seconds 10
  $et = Get-Item "$env:LOCALAPPDATA\Kingsoft\WPS Office\*\office6\et.exe", "${env:ProgramFiles(x86)}\Kingsoft\WPS Office\*\office6\et.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($et -and -not (Get-Process wps, WPS_Setup* -ErrorAction SilentlyContinue | Where-Object { $_.Path -like "$PWD*" })) { break }
}
Write-Host "  用时 $([int]$sw.Elapsed.TotalSeconds) 秒，et.exe：$($et.FullName) $($et.VersionInfo.FileVersion)"
Shot 'installed'
if (-not $et) { exit 1 }
Start-Sleep -Seconds 15
python -m pip install -q openpyxl

Write-Host '== WPS 表格：打开就打，不按 Shift'
Get-Process et, wps, wpp, wpscloudsvr, wpscenter -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 3
$book = "$PWD\final.xlsx"
python -c "import openpyxl,sys; w=openpyxl.Workbook(); w.active['A1']='x'; w.save(sys.argv[1])" $book
& $Type session
Start-Process $et.FullName -ArgumentList "`"$book`""
Start-Sleep -Seconds 40
$w = Get-Process | Where-Object { $_.MainWindowTitle -like '*final*' } | Select-Object -First 1
if ($w) { Bring $w.MainWindowHandle }
Write-Host "  前台：$(Front)"
& $Type send '{ESC}{WAIT}{ESC}{WAIT}{DOWN}{WAIT}'
Shot 'wps-front'
$want = [ordered]@{ 'g ' = "'一'"; '19.6' = '19.6'; '{K1}{K9}{K.}{K6}' = '19.6'; '{K.}{K5}' = '0.5'; '1,234.5' = '1234.5'; '5.5' = '5.5'; '12:30' = 'datetime.time(12, 30)'
  'g .' = "'一。'"; 'g 3.5' = "'一3.5'"; 'vb!' = "'好！'"; 'vb/' = "'好/'"; 'vb$' = "'好￥'"; 'iOS ' = "'iOS'"; 'iPhone ' = "'iPhone'"; 'Python ' = "'Python'"; 'GPT4.5' = "'GPT4.5'"; 'xtgxC ' = "'维生素C'"; 'Word,g ' = "'Word，一'"; '{CAPS}abc{CAPS}' = "'ABC'"; '{CAPS}ab,c.!{CAPS}g ,' = "'AB,C.!一，'"; 'vb{CAPS},{CAPS}g ' = "'好,一'"; 'vb7 ' = "'好'" }
foreach ($keys in $want.Keys) { & $Type send "$keys{WAIT}{ENTER}{WAIT}" }
Start-Sleep -Seconds 1
Shot 'wps-typed'
& $Type send '{^S}{WAIT}{WAIT}{WAIT}{WAIT}'
Start-Sleep -Seconds 5
$cells = @(python -X utf8 -c "import openpyxl,sys; s=openpyxl.load_workbook(sys.argv[1]).active; [print(repr(s.cell(r,1).value)) for r in range(2,2+int(sys.argv[2]))]" $book $want.Count)
$i = 0
foreach ($keys in $want.Keys) { Check $cells[$i] $want[$keys] "WPS 表格，打 $keys"; $i++ }
if ($script:bad) { Write-Host "有 $($script:bad) 项不对"; exit 1 }
Write-Host '全部通过'
