# Requires: Run as Administrator
# Purpose:
# - Kill common Office/ClickToRun related processes
# - Remove common Office installation folders
# - Remove common Office ClickToRun / policy / uninstall registry entries
# - Reboot the machine at the end

$ErrorActionPreference = "SilentlyContinue"

Write-Host "=== Office cleanup started ===" -ForegroundColor Cyan

# -----------------------------
# 1) Ensure admin privileges
# -----------------------------
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "This script must be run as Administrator." -ForegroundColor Red
    exit 1
}

# -----------------------------
# 2) Stop common Office processes
# -----------------------------
$processNames = @(
    "WINWORD",
    "EXCEL",
    "POWERPNT",
    "OUTLOOK",
    "ONENOTE",
    "MSACCESS",
    "VISIO",
    "LYNC",
    "TEAMS",
    "msteams",
    "OfficeClickToRun",
    "OfficeC2RClient"
)

Write-Host "Stopping Office-related processes..." -ForegroundColor Yellow
foreach ($name in $processNames) {
    Get-Process -Name $name -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

Start-Sleep -Seconds 2

# -----------------------------
# 3) Stop related services
# -----------------------------
$serviceNames = @(
    "ClickToRunSvc"
)

Write-Host "Stopping related services..." -ForegroundColor Yellow
foreach ($svc in $serviceNames) {
    $service = Get-Service -Name $svc -ErrorAction SilentlyContinue
    if ($service) {
        if ($service.Status -ne "Stopped") {
            Stop-Service -Name $svc -Force -ErrorAction SilentlyContinue
        }
    }
}

# -----------------------------
# 4) Remove Office folders
# -----------------------------
$paths = @(
    "C:\Program Files\Microsoft Office",
    "C:\Program Files\Common Files\Microsoft Shared\ClickToRun",
    "C:\Program Files\Common Files\Microsoft Shared\OFFICE16",
    "C:\Program Files (x86)\Microsoft Office",
    "C:\Program Files (x86)\Common Files\Microsoft Shared\ClickToRun",
    "C:\Program Files (x86)\Common Files\Microsoft Shared\OFFICE16",
    "C:\ProgramData\Microsoft\Office",
    "C:\ProgramData\Microsoft\ClickToRun",
    "$env:LOCALAPPDATA\Microsoft\Office",
    "$env:APPDATA\Microsoft\Office"
)

Write-Host "Removing Office folders..." -ForegroundColor Yellow
foreach ($path in $paths) {
    if (Test-Path $path) {
        Write-Host "Deleting: $path"
        Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# Optional: Remove Teams if you want to wipe related leftovers too.
# Uncomment if needed.
# $extraPaths = @(
#     "$env:LOCALAPPDATA\Microsoft\Teams",
#     "$env:APPDATA\Microsoft\Teams"
# )
# foreach ($path in $extraPaths) {
#     if (Test-Path $path) {
#         Write-Host "Deleting: $path"
#         Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
#     }
# }

# -----------------------------
# 5) Remove registry keys
# -----------------------------
$regKeys = @(
    "HKLM:\SOFTWARE\Microsoft\Office\ClickToRun",
    "HKLM:\SOFTWARE\Microsoft\Office\16.0",
    "HKCU:\Software\Microsoft\Office\16.0",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Office\16.0",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Office\ClickToRun",
    "HKLM:\SOFTWARE\Policies\Microsoft\office\16.0\common\officeupdate"
)

Write-Host "Removing Office registry keys..." -ForegroundColor Yellow
foreach ($key in $regKeys) {
    if (Test-Path $key) {
        Write-Host "Deleting registry key: $key"
        Remove-Item -Path $key -Recurse -Force -ErrorAction SilentlyContinue
    }
}

# -----------------------------
# 6) Remove uninstall entries that look like Office / Microsoft 365 / Click-to-Run
# -----------------------------
$uninstallRoots = @(
    "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
    "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall"
)

$patterns = @(
    "Office",
    "Microsoft 365",
    "Click-to-Run",
    "ClickToRun",
    "Microsoft Visio",
    "Microsoft Project",
    "Microsoft Access",
    "Microsoft OneNote",
    "Microsoft Outlook",
    "Microsoft Excel",
    "Microsoft Word",
    "Microsoft PowerPoint"
)

Write-Host "Removing matching uninstall entries..." -ForegroundColor Yellow
foreach ($root in $uninstallRoots) {
    if (Test-Path $root) {
        Get-ChildItem -Path $root -ErrorAction SilentlyContinue | ForEach-Object {
            $itemPath = $_.PSPath
            $props = Get-ItemProperty -Path $itemPath -ErrorAction SilentlyContinue
            $displayName = $props.DisplayName

            if ($displayName) {
                foreach ($pattern in $patterns) {
                    if ($displayName -like "*$pattern*") {
                        Write-Host "Deleting uninstall entry: $displayName"
                        Remove-Item -Path $itemPath -Recurse -Force -ErrorAction SilentlyContinue
                        break
                    }
                }
            }
        }
    }
}

# -----------------------------
# 7) Remove Office update policy values only if parent survived
# -----------------------------
$policyKey = "HKLM:\SOFTWARE\Policies\Microsoft\office\16.0\common\officeupdate"
if (Test-Path $policyKey) {
    $valueNames = @(
        "updatebranch",
        "UpdateBranch",
        "cdnbaseurl",
        "CDNBaseUrl"
    )

    foreach ($valueName in $valueNames) {
        Remove-ItemProperty -Path $policyKey -Name $valueName -Force -ErrorAction SilentlyContinue
    }
}

# -----------------------------
# 8) Optional temp cleanup
# -----------------------------
Write-Host "Cleaning temp files..." -ForegroundColor Yellow
Get-ChildItem -Path $env:TEMP -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue

# -----------------------------
# 9) Finish and reboot
# -----------------------------
[Microsoft.PowerShell.PSConsoleReadLine]::ClearHistory()
Write-Host "=== Office cleanup finished ===" -ForegroundColor Green
Write-Host "System will reboot in 10 seconds..." -ForegroundColor Magenta

Start-Sleep -Seconds 10
Restart-Computer -Force
