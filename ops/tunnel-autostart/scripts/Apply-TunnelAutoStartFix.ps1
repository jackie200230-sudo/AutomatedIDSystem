#Requires -Version 5.1
<#
.SYNOPSIS
  Enable automatic cloudflared startup when Cloud HQ is configured.

.DESCRIPTION
  Fixes Lite 2.0.5 installs where tunnels were OFF by default for low-end RAM
  savings. After this patch, launching AutomatedIDSystem.exe starts cloudflared
  when admin-hub.json points at remote Cloud HQ (unless disable-tunnels.flag).

  Copies hub-tunnel-policy.js and patches fast-boot.js in:
    - Program Files install (default)
    - publish tree (optional)

.EXAMPLE
  .\Apply-TunnelAutoStartFix.ps1
  .\Apply-TunnelAutoStartFix.ps1 -InstallRoot "C:\Program Files\AutomatedIDSystem" -Restart
#>
param(
    [string]$InstallRoot = "C:\Program Files\AutomatedIDSystem",
    [string]$PublishRoot = "",
    [string]$Version = "2.0.6",
    [switch]$Restart
)

$ErrorActionPreference = "Stop"
$Here = $PSScriptRoot
$OpsRoot = Split-Path -Parent $Here
$RepoPolicy = Join-Path $OpsRoot "hub-tunnel-policy.js"
$ShipProfile = Join-Path $OpsRoot "performance-profile.ship.json"
if (-not (Test-Path $RepoPolicy)) { throw "hub-tunnel-policy.js not found in $OpsRoot" }
if (-not (Test-Path $ShipProfile)) { throw "performance-profile.ship.json not found in $OpsRoot" }

function Write-Step([string]$msg) { Write-Host ""; Write-Host "=== $msg ===" -ForegroundColor Cyan }
function Write-Ok([string]$msg) { Write-Host "OK: $msg" -ForegroundColor Green }

function Backup-File([string]$path) {
    if (-not (Test-Path $path)) { return }
    $bak = "$path.pre-tunnel-autostart.$(Get-Date -Format 'yyyyMMdd-HHmmss').bak"
    Copy-Item -LiteralPath $path -Destination $bak -Force
    Write-Ok "Backed up $(Split-Path -Leaf $path)"
}

function Patch-FastBoot([string]$root) {
    $fb = Join-Path $root "fast-boot.js"
    if (-not (Test-Path $fb)) {
        Write-Host "SKIP: no fast-boot.js in $root" -ForegroundColor Yellow
        return $false
    }

    $text = [IO.File]::ReadAllText($fb)
    $orig = $text

    Copy-Item -Force $RepoPolicy (Join-Path $root "hub-tunnel-policy.js")

    if ($text -notmatch "hub-tunnel-policy") {
        $needle = "var path = require('path');"
        if ($text -match [regex]::Escape($needle)) {
            $insert = @"
var path = require('path');
var tunnelPolicy = require('./hub-tunnel-policy.js');
"@
            $text = $text.Replace($needle, $insert)
        } else {
            $text = "var tunnelPolicy = require('./hub-tunnel-policy.js');`r`n" + $text
        }
    }

    $replacement = "    var wantTunnels = tunnelPolicy.wantCloudTunnels(APP, perf);"
    if ($text -notmatch 'var wantTunnels = tunnelPolicy\.wantCloudTunnels') {
        $text = [regex]::Replace(
            $text,
            'var wantTunnels\s*=\s*!\(perf\s*&&\s*perf\.cloudTunnels\s*===\s*false\);[\s\S]*?(?=\r?\n\s*(?:var |if |try |function ))',
            $replacement + "`r`n",
            1
        )
        if ($text -notmatch 'var wantTunnels = tunnelPolicy\.wantCloudTunnels') {
            $text = [regex]::Replace(
                $text,
                'var wantTunnels\s*=\s*!\(perf\s*&&\s*perf\.cloudTunnels\s*===\s*false\);',
                $replacement,
                1
            )
        }
    }

    if ($text -match 'var wantTunnels = tunnelPolicy\.wantCloudTunnels') {
        Write-Ok "fast-boot.js uses hub-tunnel-policy"
    } else {
        throw "Could not patch wantTunnels in $fb"
    }

    if ($text -ne $orig) {
        Backup-File $fb
        [IO.File]::WriteAllText($fb, $text, (New-Object System.Text.UTF8Encoding $false))
    }
    return $true
}

function Update-PerformanceProfile([string]$root) {
    $dest = Join-Path $root "performance-profile.json"
    if (-not (Test-Path $root)) { return $false }
    Backup-File $dest
    Copy-Item -Force $ShipProfile $dest
    Write-Ok "performance-profile.json (cloudTunnels=true for Lite)"
    return $true
}

function Stamp-AppVersion([string]$root) {
    $dest = Join-Path $root "app-version.json"
    $stampPath = Join-Path $OpsRoot "app-version.2.0.6.json"
    if (-not (Test-Path $dest) -or -not (Test-Path $stampPath)) { return $false }
    Backup-File $dest
    $j = Get-Content $dest -Raw -Encoding UTF8 | ConvertFrom-Json
    $stamp = Get-Content $stampPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $j.version = $Version
    $j.releasedAt = [string]$stamp.releasedAt
    if ($stamp.notes) { $j.notes = @($stamp.notes) }
    $utf8 = New-Object System.Text.UTF8Encoding $false
    [System.IO.File]::WriteAllText($dest, (($j | ConvertTo-Json -Depth 8) + "`n"), $utf8)
    Write-Ok "app-version.json = $Version"
    return $true
}

function Stop-Aids([string]$root) {
    $stop = Join-Path $root "installer\scripts\stop-aids-for-update.ps1"
    if (Test-Path $stop) {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $stop $root
    } else {
        Get-Process AutomatedIDSystem,cloudflared -ErrorAction SilentlyContinue |
            Stop-Process -Force -ErrorAction SilentlyContinue
    }
}

Write-Step "Patch install: $InstallRoot"
if (-not (Test-Path $InstallRoot)) {
    throw "Install root not found: $InstallRoot"
}
Patch-FastBoot $InstallRoot | Out-Null
Update-PerformanceProfile $InstallRoot | Out-Null
Stamp-AppVersion $InstallRoot | Out-Null

if ($PublishRoot -and (Test-Path $PublishRoot)) {
    Write-Step "Patch publish tree: $PublishRoot"
    Patch-FastBoot $PublishRoot | Out-Null
    Stamp-AppVersion $PublishRoot | Out-Null
    $shipDest = Join-Path $PublishRoot "installer\performance-profile.ship.json"
    if (Test-Path (Split-Path $shipDest -Parent)) {
        Copy-Item -Force $ShipProfile $shipDest
        Write-Ok "installer\performance-profile.ship.json"
    }
}

if ($Restart) {
    Write-Step "Restart Automated ID System"
    Stop-Aids $InstallRoot
    Start-Sleep -Seconds 2
    $exe = Join-Path $InstallRoot "AutomatedIDSystem.exe"
    if (Test-Path $exe) {
        Start-Process $exe
        Write-Ok "Launched $exe"
        Write-Host "Wait ~30s, then check Task Manager for cloudflared.exe" -ForegroundColor Yellow
    }
}

Write-Host ""
Write-Host "Tunnel auto-start patch applied." -ForegroundColor Green
Write-Host "cloudflared starts on .exe launch when admin-hub.json has a remote Cloud HQ URL." -ForegroundColor Green
Write-Host "Opt out on a PC: create disable-tunnels.flag in the app folder." -ForegroundColor Yellow
