# 照主页上现在写着的命令，原样贴进 Windows PowerShell，看安装程序能不能直接打开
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

"系统：$((Get-CimInstance Win32_OperatingSystem).Caption) $([Environment]::OSVersion.Version) $env:PROCESSOR_ARCHITECTURE"
$po = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'
New-Item $po -Force -ErrorAction SilentlyContinue | Out-Null
Set-ItemProperty $po EnableSmartScreen 1 -Type DWord
Set-ItemProperty $po ShellSmartScreenLevel 'Warn'
Set-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' SmartScreenEnabled 'Warn'
$bad = 0
foreach ($x in @(@('haifengwubi', 'HaifengWubi-Setup.exe', '海峰五笔'), @('haifengbihua', 'HaifengBihua-Setup.exe', '海峰笔画'))) {
  $page = "https://okuc.net/$($x[0])/"
  $cmd = $null
  for ($i = 0; $i -lt 60 -and -not $cmd; $i++) {
    $html = (Invoke-WebRequest $page -UseBasicParsing -Headers @{ 'Cache-Control' = 'no-cache' }).Content
    if ($html -match '<div class="cmd"><code>(\$f=.*?)</code>') { $cmd = [Net.WebUtility]::HtmlDecode($Matches[1]) } else { Start-Sleep 12 }
  }
  "`n$($x[2])：$cmd"
  if (-not $cmd) { '  主页上没有命令'; $bad++; continue }
  $f = "$env:TEMP\$($x[1])"
  Remove-Item $f -Force -ErrorAction SilentlyContinue
  $cmd | & powershell -NoLogo -NoProfile -Command -
  $w = $null
  for ($i = 0; $i -lt 60 -and -not $w; $i += 3) { Start-Sleep 3; $w = [W]::All() | Where-Object { $_ -match 'TWizardForm' -and $_ -match $x[2] } }
  Start-Sleep 2; Shot $x[0]
  $want = ((Invoke-WebRequest "https://okuc.net/$($x[0])/download/SHA256SUMS.txt" -UseBasicParsing).Content -split "`n" | Where-Object { $_ -match "  $($x[1])" }) -replace ' .*'
  $got = (Get-FileHash $f).Hash.ToLower()
  $blue = Get-Process CHXSmartScreen -ErrorAction SilentlyContinue
  $mark = Get-Item $f -Stream Zone.Identifier -ErrorAction SilentlyContinue
  "  安装窗口：$w"
  "  校验值相符：$($want -eq $got)　来自互联网的标记：$(if ($mark) { '有' } else { '没有' })　蓝色提示：$(if ($blue) { '有' } else { '没有' })"
  if (-not $w -or $want -ne $got -or $blue) { $bad++ }
  Get-Process | Where-Object { $_.ProcessName -match '^Haifeng' } | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep 3
}
"`n$(if ($bad) { "$bad 项不对" } else { '全部通过' })"
exit $bad
