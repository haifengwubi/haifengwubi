# 关着“智能应用控制”装好海峰五笔，再把它打开，看输入法还能不能用
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$ProgressPreference = 'SilentlyContinue'
Add-Type @'
using System; using System.Runtime.InteropServices; using System.ComponentModel;
public static class L {
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryEx(string f, IntPtr h, uint x);
  [DllImport("kernel32.dll")] static extern bool FreeLibrary(IntPtr h);
  public static string Try(string f) { var h = LoadLibraryEx(f, IntPtr.Zero, 8); if (h == IntPtr.Zero) { int e = Marshal.GetLastWin32Error(); return "载入不了，错误 " + e + "：" + new Win32Exception(e).Message; } FreeLibrary(h); return "能载入"; }
}
'@
$k = 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy'
$f = "$env:TEMP\HaifengWubi-Setup.exe"
irm https://okuc.net/haifengwubi/download/HaifengWubi-Setup.exe -OutFile $f
Start-Process $f '/VERYSILENT', '/NORESTART' -Wait
$dir = 'C:\Program Files\HaifengWubi'
$dll = Get-ChildItem $dir -Recurse -Filter HaifengWubi*.dll
$set = Get-ChildItem $dir -Recurse -Filter hfwb-settings.exe | Select-Object -First 1
"装好的文件：$(($dll.FullName + $set.FullName) -join '、')"
function Look($label) {
  "`n$label（VerifiedAndReputablePolicyState=$((Get-ItemProperty $k).VerifiedAndReputablePolicyState)）"
  foreach ($d in $dll) {
    # 每次换一个新名字之外的办法：直接载入装好的那个文件
    "  $($d.FullName.Replace($dir, ''))：$([L]::Try($d.FullName))"
  }
  try { $p = Start-Process $set.FullName -PassThru -ErrorAction Stop; Start-Sleep 4; "  设置程序：$(if ($p.HasExited) { "退出了，返回 $($p.ExitCode)" } else { '能运行' })"; Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { "  设置程序：运行不了：$($_.Exception.Message)" }
}
Look '一、关着'
Set-ItemProperty $k VerifiedAndReputablePolicyState 1 -Type DWord
CiTool.exe -r -json 2>&1 | Select-Object -First 3
Start-Sleep 20
Look '二、装好以后重新打开'
Get-WinEvent -LogName 'Microsoft-Windows-CodeIntegrity/Operational' -MaxEvents 200 -ErrorAction SilentlyContinue | Where-Object { $_.Id -in 3033, 3076, 3077 -and $_.Message -match 'Haifeng|hfwb' } | Select-Object -First 5 | ForEach-Object { "  事件 $($_.Id)：$($_.Message.Substring(0, [math]::Min(300, $_.Message.Length)))" }
Set-ItemProperty $k VerifiedAndReputablePolicyState 0 -Type DWord
CiTool.exe -r -json 2>&1 | Out-Null
Start-Sleep 15
Look '三、再关掉'
