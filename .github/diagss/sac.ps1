# 打开“智能应用控制”，看没有签名的安装程序还能不能运行
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$k = 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy'
$url = 'https://okuc.net/haifengwubi/download/HaifengWubi-Setup.exe'
$f = "$env:TEMP\HaifengWubi-Setup.exe"
$ProgressPreference = 'SilentlyContinue'
irm $url -OutFile $f
# 先看关着的时候
$p = Start-Process $f '/VERYSILENT', '/NORESTART', "/LOG=$env:TEMP\a.log" -PassThru -ErrorAction SilentlyContinue
"关着：$(if ($p) { $p.WaitForExit(240000) | Out-Null; "运行了，返回 $($p.ExitCode)" } else { "没有运行：$($Error[0])" })"
$u = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' | Where-Object DisplayName -match '海峰五笔'
"装上的：$($u.DisplayName) $($u.DisplayVersion)"
"原来 $((Get-ItemProperty $k).VerifiedAndReputablePolicyState)，改成 1"
Set-ItemProperty $k VerifiedAndReputablePolicyState 1 -Type DWord
CiTool.exe -r -json 2>&1 | Select-Object -First 5
Start-Sleep 15
(CiTool.exe -lp -json | ConvertFrom-Json).Policies | Where-Object { $_.IsEnforced } | ForEach-Object { "  生效的策略：$($_.FriendlyName) 强制=$($_.IsEnforced)" }
$Error.Clear()
$p = $null
try { $p = Start-Process $f '/VERYSILENT', '/NORESTART', "/LOG=$env:TEMP\b.log" -PassThru -ErrorAction Stop } catch { "开着：没有运行：$($_.Exception.Message)" }
if ($p) { $p.WaitForExit(240000) | Out-Null; "开着：运行了，返回 $($p.ExitCode)" }
Get-WinEvent -LogName 'Microsoft-Windows-CodeIntegrity/Operational' -MaxEvents 40 -ErrorAction SilentlyContinue | Where-Object { $_.Id -in 3077, 3033, 3076, 3118 -and $_.Message -match 'Haifeng' } | Select-Object -First 4 | ForEach-Object { "  事件 $($_.Id)：$($_.Message.Substring(0, [math]::Min(260, $_.Message.Length)))" }
Set-ItemProperty $k VerifiedAndReputablePolicyState 0 -Type DWord
CiTool.exe -r -json 2>&1 | Out-Null
