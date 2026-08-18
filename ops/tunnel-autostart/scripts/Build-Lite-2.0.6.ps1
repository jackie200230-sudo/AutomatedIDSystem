#Requires -Version 5.1
<#
.SYNOPSIS
  Build Automated ID System Lite Setup installers as Version 2.0.6.

.DESCRIPTION
  Why you still see 2.0.5: that is the last compiled Setup.exe. The tunnel fix was
  checked in as source/ops, but Setup does not pick it up until ISCC recompiles.

  This script, on the Windows dev PC:
    1. Patches publish\AutomatedIDSystem (fast-boot, hub-tunnel-policy, Lite profile)
    2. Stamps app-version.json and Lite .iss files to 2.0.6
    3. Adds hub-tunnel-policy.js to each Lite pack [Files] section
    4. Compiles Setup-3304/3305/3306/3307-Lite.exe to the Desktop

.EXAMPLE
  .\Build-Lite-2.0.6.ps1
  .\Build-Lite-2.0.6.ps1 -ProjectRoot "C:\Users\Jack Russell\AutomatedIDSystem"
#>
param(
    [string]$ProjectRoot = "",
    [string]$Version = "2.0.6"
)

$ErrorActionPreference = "Stop"
$Here = $PSScriptRoot
$OpsRoot = Split-Path -Parent $Here
$PolicySrc = Join-Path $OpsRoot "hub-tunnel-policy.js"
$ProfileSrc = Join-Path $OpsRoot "performance-profile.ship.json"
$VersionSrc = Join-Path $OpsRoot "app-version.2.0.6.json"

if (-not $ProjectRoot) {
    $candidates = @(
        "C:\Users\Jack Russell\AutomatedIDSystem",
        (Join-Path $env:USERPROFILE "AutomatedIDSystem"),
        (Resolve-Path (Join-Path $Here "..\..\..") -ErrorAction SilentlyContinue)
    )
    foreach ($c in $candidates) {
        if ($c -and (Test-Path (Join-Path $c "publish\AutomatedIDSystem"))) {
            $ProjectRoot = [string]$c
            break
        }
    }
}
if (-not $ProjectRoot -or -not (Test-Path $ProjectRoot)) {
    throw "ProjectRoot not found. Pass -ProjectRoot to the Windows AutomatedIDSystem folder."
}

$PublishRoot = Join-Path $ProjectRoot "publish\AutomatedIDSystem"
$IssDir = Join-Path $PublishRoot "installer"
$Iscc = Join-Path $env:LOCALAPPDATA "Programs\Inno Setup 6\ISCC.exe"
if (-not (Test-Path $Iscc)) { $Iscc = "C:\Program Files (x86)\Inno Setup 6\ISCC.exe" }
if (-not (Test-Path $Iscc)) { throw "Inno Setup 6 ISCC.exe not found" }

$utf8 = New-Object System.Text.UTF8Encoding $false
function Write-Utf8([string]$Path, [string]$Content) {
    [System.IO.File]::WriteAllText($Path, $Content, $utf8)
}
function Write-Step([string]$msg) { Write-Host ""; Write-Host "=== $msg ===" -ForegroundColor Cyan }
function Write-Ok([string]$msg) { Write-Host "OK: $msg" -ForegroundColor Green }

function Backup-File([string]$path) {
    if (-not (Test-Path $path)) { return }
    Copy-Item -LiteralPath $path -Destination "$path.pre-2.0.6.$(Get-Date -Format 'yyyyMMdd-HHmmss').bak" -Force
}

Write-Step "Patch publish tree (tunnels + 2.0.6 stamp)"
& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $Here "Apply-TunnelAutoStartFix.ps1") `
    -InstallRoot $PublishRoot -PublishRoot $PublishRoot -Version $Version
if ($LASTEXITCODE -ne 0) { throw "Apply-TunnelAutoStartFix failed ($LASTEXITCODE)" }

Write-Step "Stamp app-version.json to $Version"
$appVerPath = Join-Path $PublishRoot "app-version.json"
if (-not (Test-Path $appVerPath)) { throw "Missing $appVerPath" }
Backup-File $appVerPath
$j = Get-Content $appVerPath -Raw -Encoding UTF8 | ConvertFrom-Json
$stamp = Get-Content $VersionSrc -Raw -Encoding UTF8 | ConvertFrom-Json
$j.version = $Version
$j.releasedAt = [string]$stamp.releasedAt
if ($stamp.notes) { $j.notes = @($stamp.notes) }
Write-Utf8 $appVerPath (($j | ConvertTo-Json -Depth 8) + "`n")
Write-Ok "app-version.json = $Version"

Write-Step "Stamp Lite .iss + bundle hub-tunnel-policy.js"
$packs = @(
    "AutomatedIDSystem-Lite-3304.iss",
    "AutomatedIDSystem-Lite-3305.iss",
    "AutomatedIDSystem-Lite-3306.iss",
    "AutomatedIDSystem-Lite-3307.iss"
)
$policyLine = 'Source: "{#SrcApp}\hub-tunnel-policy.js"; DestDir: "{app}"; Flags: ignoreversion'
foreach ($name in $packs) {
    $issPath = Join-Path $IssDir $name
    if (-not (Test-Path $issPath)) { throw "Missing $issPath" }
    Backup-File $issPath
    $iss = [IO.File]::ReadAllText($issPath)
    $iss = $iss -replace '#define MyAppVersion "[^"]+"', "#define MyAppVersion `"$Version`""
    if ($iss -notmatch 'hub-tunnel-policy\.js') {
        $anchor = 'Source: "{#SrcApp}\hub-secret.js"; DestDir: "{app}"; Flags: ignoreversion skipifsourcedoesntexist'
        if ($iss.Contains($anchor)) {
            $iss = $iss.Replace($anchor, $anchor + "`r`n" + $policyLine)
        } else {
            throw "Could not find hub-secret.js Files entry in $name"
        }
    }
    $iss = [regex]::Replace($iss, '[^\x00-\x7F]+', '-')
    Write-Utf8 $issPath $iss
    Write-Ok "$name -> $Version"
}

Copy-Item -Force $PolicySrc (Join-Path $PublishRoot "hub-tunnel-policy.js")
Copy-Item -Force $ProfileSrc (Join-Path $IssDir "performance-profile.ship.json")

$desk = [Environment]::GetFolderPath("Desktop")
$stampName = Get-Date -Format "yyyyMMdd-HHmmss"
$results = @()
foreach ($name in $packs) {
    $issPath = Join-Path $IssDir $name
    $base = ([regex]::Match((Get-Content $issPath -Raw), 'OutputBaseFilename=([^\r\n]+)')).Groups[1].Value.Trim()
    $out = Join-Path $desk "$base.exe"
    Write-Step "Compile $base"
    if (Test-Path $out) {
        Move-Item $out "$out.$stampName.bak" -Force
    }
    & $Iscc $issPath
    if ($LASTEXITCODE -ne 0) { throw "ISCC failed for $name ($LASTEXITCODE)" }
    if (-not (Test-Path $out)) { throw "Expected $out" }
    $item = Get-Item $out
    $results += [pscustomobject]@{
        File = $item.Name
        Version = $item.VersionInfo.ProductVersion
        MB = [math]::Round($item.Length / 1MB, 1)
    }
    Write-Ok ("{0}  v{1}  {2} MB" -f $item.Name, $item.VersionInfo.ProductVersion, [math]::Round($item.Length / 1MB, 1))
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host (" Lite Setup rebuilt as {0}" -f $Version) -ForegroundColor Green
$results | Format-Table -AutoSize | Out-String | Write-Host
Write-Host "Close the old 2.0.5 Setup window. Install from the new Desktop .exe." -ForegroundColor Yellow
Write-Host "Do not keep using AutomatedIDSystem-Setup-3307-Lite.exe if its ProductVersion is still 2.0.5." -ForegroundColor Yellow
