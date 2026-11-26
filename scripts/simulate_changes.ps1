<#
.SYNOPSIS
    Simulates expected and unexpected lab file changes for Project No. 14 testing.
.EXAMPLE
    .\scripts\simulate_changes.ps1
    .\scripts\simulate_changes.ps1 -Reset
#>

[CmdletBinding()]
param(
    [switch]$Reset,
    [string]$TargetDir = ""
)

$ErrorActionPreference = "Stop"

$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Path $MyInvocation.MyCommand.Path -Parent }
$ProjectRoot = Split-Path -Path $ScriptDir -Parent

if ([string]::IsNullOrWhiteSpace($TargetDir)) {
    $TargetDir = Join-Path $ProjectRoot "lab_files"
}

$AppConfigPath = Join-Path $TargetDir "app_config.json"
$UsersCsvPath = Join-Path $TargetDir "users.csv"
$UnauthorizedPath = Join-Path $TargetDir "unauthorized_script.ps1"

if ($Reset) {
    @'
{
  "app_name": "LabPortal",
  "version": "1.0.0",
  "environment": "lab",
  "log_level": "INFO",
  "max_login_attempts": 5,
  "session_timeout_minutes": 30
}
'@ | Set-Content -Path $AppConfigPath -Encoding UTF8

    @'
username,role,status
alice,analyst,active
bob,operator,active
charlie,auditor,active
'@ | Set-Content -Path $UsersCsvPath -Encoding UTF8

    if (Test-Path $UnauthorizedPath) {
        Remove-Item -Path $UnauthorizedPath -Force
    }

    Write-Host "Lab files reset to clean baseline state." -ForegroundColor Green
    exit 0
}

# 1. Expected Change: Planned maintenance update to app_config.json (version 1.0.0 -> 1.0.1, log_level INFO -> WARN)
@'
{
  "app_name": "LabPortal",
  "version": "1.0.1",
  "environment": "lab",
  "log_level": "WARN",
  "max_login_attempts": 5,
  "session_timeout_minutes": 30
}
'@ | Set-Content -Path $AppConfigPath -Encoding UTF8

# 2. Unexpected Change: Unauthorized admin account appended to users.csv
@'
username,role,status
alice,analyst,active
bob,operator,active
charlie,auditor,active
rogue_admin,admin,active
'@ | Set-Content -Path $UsersCsvPath -Encoding UTF8

# 3. Unexpected Addition: Unapproved script placed in lab_files
@'
# Benign simulation placeholder representing an unauthorized script
Write-Output "Simulated unauthorized file added for integrity verification lab"
'@ | Set-Content -Path $UnauthorizedPath -Encoding UTF8

Write-Host "Simulated 1 expected change (app_config.json) and 2 unexpected changes (users.csv, unauthorized_script.ps1)." -ForegroundColor Yellow
