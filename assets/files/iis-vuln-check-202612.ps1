# IIS vulnerability check - December 2026 (NemesIIS / CVE-2026-105519 / IIS2Bleed)
# READ ONLY. Makes no changes and prints no secret values.
# Works on Windows Server 2008 R2 through 2025 (PowerShell 2.0 compatible).
# Run in elevated PowerShell:
#   powershell -ExecutionPolicy Bypass -File .\iis-vuln-check-202612.ps1
# Output: iis-vuln-check-<hostname>-<date>.txt in the current folder.
# The first section, [VERDICT], is the summary. Details follow below it.
$ErrorActionPreference = 'SilentlyContinue'
$out = "iis-vuln-check-$env:COMPUTERNAME-$(Get-Date -Format yyyyMMdd-HHmm).txt"
$log = New-Object System.Collections.ArrayList
function Add-Line($s) { [void]$log.Add([string]$s) }

$os = Get-WmiObject Win32_OperatingSystem
$build = [int]$os.BuildNumber
$osName = $os.Caption
# KB map: build -> @(.NET KBs for CVE-2026-142748, Windows KB for CVE-2026-105519/145705)
$kbMap = @{
  14393 = @(@('KB5137295','KB5134786'), @('KB5143581'))   # Server 2016
  17763 = @(@('KB5137289','KB5137290'), @('KB5143582'))   # Server 2019
  20348 = @(@('KB5137284','KB5137287'), @('KB5143584'))   # Server 2022
  26100 = @(@('KB5137282'),             @('KB5143580'))   # Server 2025
}
$legacyOs = ($build -le 9600)  # 2008 R2 / 2012 / 2012 R2: no Microsoft fix
$hotfixes = @()
Get-HotFix | ForEach-Object { $hotfixes += $_.HotFixID }
function Test-Kb($list) {
  foreach ($kb in $list) { if ($hotfixes -contains $kb) { return $kb } }
  return $null
}
$netKb = $null; $winKb = $null
if ($kbMap.ContainsKey($build)) {
  $netKb = Test-Kb $kbMap[$build][0]
  $winKb = Test-Kb $kbMap[$build][1]
}
$rebootPending = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') -or `
                 (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')

$iisReg = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\InetStp'
$iisVer = "$($iisReg.MajorVersion).$($iisReg.MinorVersion)"
$w3svc = Get-Service W3SVC
$appcmd = "$env:windir\system32\inetsrv\appcmd.exe"
$poolLines = @()
if (Test-Path $appcmd) {
  $poolLines = & $appcmd list apppool /text:name,managedRuntimeVersion
}
$hasV2Pool = [bool]($poolLines | Select-String 'v2\.0')
$hasV4Pool = [bool]($poolLines | Select-String 'v4\.0')
$ahc = "$env:windir\system32\inetsrv\config\applicationHost.config"
$handlerCount = 0
if (Test-Path $ahc) {
  $handlerCount = (Select-String -Path $ahc -Pattern 'aspnet_isapi|PageHandlerFactory').Count
}
$aspnetPresent = $hasV2Pool -or $hasV4Pool -or ($handlerCount -gt 0)

# Scan web.config files under inetpub (presence flags only, never values)
$configs = @()
$root = "$env:SystemDrive\inetpub"
if (Test-Path $root) {
  Get-ChildItem $root -Recurse -Filter web.config | Where-Object { -not $_.PSIsContainer } |
    ForEach-Object {
      $c = (Get-Content $_.FullName) -join "`n"
      $tf = [regex]::Match($c, 'httpRuntime[^>]*targetFramework\s*=\s*"([0-9.]+)"').Groups[1].Value
      $configs += New-Object PSObject -Property @{
        Path = $_.FullName
        TargetFramework = $tf
        LegacySwitchFalse = [bool]($c -match 'UseLegacyPathHandling\s*=\s*false')
        LegacySwitchTrue  = [bool]($c -match 'UseLegacyPathHandling\s*=\s*true')
        UrlLinePragmasTrue = [bool]($c -match 'urlLinePragmas\s*=\s*"true"')
        FormsAuth = [bool]($c -match 'authentication\s+mode\s*=\s*"Forms"')
        Authorization = [bool]($c -match '<authorization')
        MachineKeyPresent = [bool]($c -match '<machineKey')
      }
    }
}
$formsRisk = [bool]($configs | Where-Object { $_.FormsAuth -and $_.Authorization })
$machineKeyRisk = [bool]($configs | Where-Object { $_.FormsAuth -and $_.MachineKeyPresent })
function Test-LegacyOff($cfg) {
  if ($cfg.LegacySwitchTrue) { return $false }
  if ($cfg.LegacySwitchFalse) { return $true }
  if ($cfg.TargetFramework -and ([version]$cfg.TargetFramework -ge [version]'4.6.2')) { return $true }
  return $false
}
$legacyOffAll = $true
if ($configs.Count -eq 0) { $legacyOffAll = $false }
foreach ($cfg in $configs) { if (-not (Test-LegacyOff $cfg)) { $legacyOffAll = $false } }

Add-Line "[VERDICT] Indication only - confirm against the details below and vendor advisories."
if (-not $aspnetPresent) {
  Add-Line "CVE-2026-142748 NemesIIS : LOW - no ASP.NET pool/handler found."
} elseif ($netKb) {
  Add-Line "CVE-2026-142748 NemesIIS : PATCHED ($netKb installed). Reboot pending: $rebootPending"
} elseif ($legacyOs -and $hasV2Pool) {
  Add-Line "CVE-2026-142748 NemesIIS : EXPOSED - legacy OS, CLR v2.0 pool, no patch and no config fix. Isolate / WAF / migrate."
} elseif ($legacyOs) {
  Add-Line "CVE-2026-142748 NemesIIS : EXPOSED - legacy OS has no Microsoft patch. Legacy path handling off in all scanned apps: $legacyOffAll"
} elseif ($hasV4Pool -and $legacyOffAll) {
  Add-Line "CVE-2026-142748 NemesIIS : MITIGATED BY CONFIG, still install the .NET update and reboot."
} else {
  Add-Line "CVE-2026-142748 NemesIIS : EXPOSED - install the .NET Framework update and reboot."
}
if ($winKb) {
  Add-Line "CVE-2026-105519          : PATCHED ($winKb installed). Reboot pending: $rebootPending"
} elseif ($formsRisk) {
  Add-Line "CVE-2026-105519          : AT RISK - Forms auth + authorization rules found. Fixed machineKey present: $machineKeyRisk"
} else {
  Add-Line "CVE-2026-105519          : LOWER - no Forms auth + authorization combination found in scanned configs."
}
if ($build -ge 17763) {
  if ($winKb) { Add-Line "CVE-2026-145705 IIS2Bleed: PATCHED ($winKb installed)." }
  else { Add-Line "CVE-2026-145705 IIS2Bleed: EXPOSED if HTTP/2 or HTTP/3 reaches IIS - install the Windows update." }
} else {
  Add-Line "CVE-2026-145705 IIS2Bleed: NOT APPLICABLE - this IIS version has no HTTP/2/HTTP/3 path."
}
Add-Line ""
Add-Line "=== Host / OS ==="
Add-Line "Hostname: $env:COMPUTERNAME  Time: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
Add-Line "OS: $osName  Build: $build  LastBoot: $($os.ConvertToDateTime($os.LastBootUpTime))"
Add-Line "PowerShell: $($PSVersionTable.PSVersion)  RebootPending: $rebootPending"
Add-Line "IIS version: $iisVer  W3SVC: $($w3svc.Status)"
$rel = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full').Release
Add-Line ".NET 4.x Release value: $rel (394802=4.6.2, 461808=4.7.2, 528040=4.8 approx; blank = no 4.x)"
Add-Line "ASP.NET handler references in applicationHost.config: $handlerCount"
Add-Line ""
Add-Line "=== Patch KBs ==="
if ($legacyOs) {
  Add-Line "Legacy OS: Microsoft issued no fix for CVE-2026-142748 / CVE-2026-105519 on this version."
} elseif ($kbMap.ContainsKey($build)) {
  Add-Line ".NET KB candidates: $($kbMap[$build][0] -join ', ')  installed: $netKb"
  Add-Line "Windows KB candidate: $($kbMap[$build][1] -join ', ')  installed: $winKb"
} else {
  Add-Line "Unknown build $build - check the Microsoft advisory for the applicable KBs."
}
Add-Line ""
Add-Line "=== Listening ports 80/443 ==="
netstat -ano -p TCP | Select-String ':80\s|:443\s' | ForEach-Object { Add-Line $_.Line.Trim() }
Add-Line ""
Add-Line "=== Sites / app pools ==="
if (Test-Path $appcmd) {
  & $appcmd list site | ForEach-Object { Add-Line "SITE: $_" }
  $poolLines | ForEach-Object { Add-Line "POOL: $_" }
} else { Add-Line "appcmd.exe not found (IIS may not be installed)." }
Add-Line ""
Add-Line "=== web.config scan (inetpub only; check other site roots manually) ==="
foreach ($cfg in $configs) {
  Add-Line "CFG: $($cfg.Path)"
  Add-Line "     httpRuntime targetFramework=$($cfg.TargetFramework) legacyOff=$(Test-LegacyOff $cfg) urlLinePragmasTrue=$($cfg.UrlLinePragmasTrue) FormsAuth=$($cfg.FormsAuth) Authorization=$($cfg.Authorization) machineKeyPresent=$($cfg.MachineKeyPresent)"
}
if ($configs.Count -eq 0) { Add-Line "No web.config found under $root." }
Add-Line ""
Add-Line "=== Recently modified ASP.NET files under inetpub (since 2026-12-08) ==="
if (Test-Path $root) {
  Get-ChildItem $root -Recurse -Include *.aspx,*.ashx,*.asmx,*.asax |
    Where-Object { -not $_.PSIsContainer -and $_.LastWriteTime -ge [datetime]'2026-12-08' } |
    ForEach-Object { Add-Line "RECENT: $($_.FullName)  $($_.LastWriteTime)" }
}
Add-Line ""
Add-Line "=== Scheduled tasks (review unfamiliar names, e.g. WinDefUpd) ==="
schtasks /query /fo LIST | Select-String 'TaskName:' | ForEach-Object { Add-Line $_.Line.Trim() }
Add-Line ""
Add-Line "=== w3wp.exe child processes (vbc/cmd/powershell = investigate) ==="
$w3 = Get-WmiObject Win32_Process -Filter "Name='w3wp.exe'"
if ($w3) {
  foreach ($p in $w3) {
    Get-WmiObject Win32_Process -Filter "ParentProcessId=$($p.ProcessId)" |
      ForEach-Object { Add-Line "w3wp($($p.ProcessId)) -> $($_.Name) ($($_.ProcessId))" }
  }
} else { Add-Line "No w3wp.exe running." }
if (Get-Command Get-MpPreference -ErrorAction SilentlyContinue) {
  Add-Line ""
  Add-Line "=== Defender exclusions ==="
  $pref = Get-MpPreference
  Add-Line "ExclusionPath: $($pref.ExclusionPath -join '; ')"
  Add-Line "ExclusionProcess: $($pref.ExclusionProcess -join '; ')"
}
Add-Line ""
Add-Line "=== Local administrators ==="
net localgroup administrators | ForEach-Object { Add-Line $_ }

$log | Set-Content -Path $out -Encoding UTF8
Write-Host "Done (read-only). Report: $out"
Write-Host "Open the report and read the [VERDICT] section at the top first."
