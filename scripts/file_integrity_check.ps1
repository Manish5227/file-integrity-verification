<#
.SYNOPSIS
    File-Integrity Verification Utility (SHA-256) using built-in Windows Get-FileHash.
.DESCRIPTION
    Records cryptographic SHA-256 baseline hashes for files in a target lab directory
    and verifies current file states against the recorded baseline to detect
    modifications, missing files, or unexpected additions.
.EXAMPLE
    .\scripts\file_integrity_check.ps1 -Mode baseline
    .\scripts\file_integrity_check.ps1 -Mode verify
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet("baseline", "verify")]
    [string]$Mode,

    [string]$TargetDir = "",
    [string]$OutputDir = ""
)

$ErrorActionPreference = "Stop"

$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { Split-Path -Path $MyInvocation.MyCommand.Path -Parent }
$ProjectRoot = Split-Path -Path $ScriptDir -Parent

if ([string]::IsNullOrWhiteSpace($TargetDir)) {
    $TargetDir = Join-Path $ProjectRoot "lab_files"
}
if ([string]::IsNullOrWhiteSpace($OutputDir)) {
    $OutputDir = Join-Path $ProjectRoot "output"
}

if (-not (Test-Path -Path $TargetDir -PathType Container)) {
    Write-Error "Target directory not found: $TargetDir"
    exit 1
}

if (-not (Test-Path -Path $OutputDir -PathType Container)) {
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
}

$ResolvedTarget = (Resolve-Path -Path $TargetDir).Path.TrimEnd('\', '/')
$BaselineCsv = Join-Path $OutputDir "baseline_hashes.csv"
$ReportCsv = Join-Path $OutputDir "verification_report.csv"
$LogFile = Join-Path $OutputDir "verification_log.txt"

function Get-RelativeFilePath {
    param(
        [string]$BasePath,
        [string]$FullPath
    )
    if ($FullPath.StartsWith($BasePath, [System.StringComparison]::OrdinalIgnoreCase)) {
        return $FullPath.Substring($BasePath.Length).TrimStart('\', '/')
    }
    return $FullPath
}

function Get-LabFileHashes {
    param([string]$RootPath)

    $Files = Get-ChildItem -Path $RootPath -File -Recurse | Sort-Object FullName
    $Records = @()
    $Timestamp = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")

    foreach ($File in $Files) {
        $HashInfo = Get-FileHash -Path $File.FullName -Algorithm SHA256
        $RelPath = Get-RelativeFilePath -BasePath $RootPath -FullPath $File.FullName
        $Records += [PSCustomObject]@{
            RelativePath     = $RelPath
            Algorithm        = $HashInfo.Algorithm
            Hash             = $HashInfo.Hash
            FileSizeBytes    = $File.Length
            LastWriteTimeUtc = $File.LastWriteTimeUtc.ToString("yyyy-MM-ddTHH:mm:ssZ")
            RecordedAtUtc    = $Timestamp
        }
    }
    return $Records
}

if ($Mode -eq "baseline") {
    Write-Host "`n=== Recording SHA-256 Baseline ===" -ForegroundColor Cyan
    Write-Host "Target Directory: $ResolvedTarget"

    $BaselineRecords = Get-LabFileHashes -RootPath $ResolvedTarget
    if ($BaselineRecords.Count -eq 0) {
        Write-Warning "No files found in $ResolvedTarget."
        exit 0
    }

    $BaselineRecords | Export-Csv -Path $BaselineCsv -NoTypeInformation -Encoding UTF8
    Write-Host "Baseline saved to: $BaselineCsv`n" -ForegroundColor Green
    $BaselineRecords | Select-Object RelativePath, Algorithm, Hash, FileSizeBytes | Format-Table -AutoSize
    exit 0
}

if ($Mode -eq "verify") {
    if (-not (Test-Path -Path $BaselineCsv -PathType Leaf)) {
        Write-Error "Baseline file not found at $BaselineCsv. Run with '-Mode baseline' first."
        exit 1
    }

    Write-Host "`n=== Verifying File Integrity Against Baseline ===" -ForegroundColor Cyan
    Write-Host "Target Directory : $ResolvedTarget"
    Write-Host "Baseline File    : $BaselineCsv`n"

    $BaselineEntries = Import-Csv -Path $BaselineCsv
    $BaselineMap = @{}
    foreach ($Entry in $BaselineEntries) {
        $BaselineMap[$Entry.RelativePath] = $Entry
    }

    $CurrentRecords = Get-LabFileHashes -RootPath $ResolvedTarget
    $CurrentMap = @{}
    foreach ($Record in $CurrentRecords) {
        $CurrentMap[$Record.RelativePath] = $Record
    }

    $AllPaths = @(@($BaselineMap.Keys) + @($CurrentMap.Keys) | Sort-Object -Unique)
    $Results = @()
    $Counts = @{
        UNCHANGED      = 0
        MODIFIED       = 0
        MISSING        = 0
        NEW_UNEXPECTED = 0
    }

    foreach ($RelPath in $AllPaths) {
        $InBaseline = $BaselineMap.ContainsKey($RelPath)
        $InCurrent = $CurrentMap.ContainsKey($RelPath)

        if ($InBaseline -and $InCurrent) {
            $BaseHash = $BaselineMap[$RelPath].Hash
            $CurrHash = $CurrentMap[$RelPath].Hash
            if ($BaseHash -eq $CurrHash) {
                $Status = "UNCHANGED"
                $Notes = "Hash matches baseline"
                $Counts.UNCHANGED++
            } else {
                $Status = "MODIFIED"
                $Notes = "Hash mismatch detected"
                $Counts.MODIFIED++
            }
            $Results += [PSCustomObject]@{
                RelativePath = $RelPath
                Status       = $Status
                BaselineHash = $BaseHash
                CurrentHash  = $CurrHash
                Notes        = $Notes
            }
        } elseif ($InBaseline -and -not $InCurrent) {
            $Counts.MISSING++
            $Results += [PSCustomObject]@{
                RelativePath = $RelPath
                Status       = "MISSING"
                BaselineHash = $BaselineMap[$RelPath].Hash
                CurrentHash  = "N/A"
                Notes        = "File present in baseline but missing from lab folder"
            }
        } else {
            $Counts.NEW_UNEXPECTED++
            $Results += [PSCustomObject]@{
                RelativePath = $RelPath
                Status       = "NEW_UNEXPECTED"
                BaselineHash = "N/A"
                CurrentHash  = $CurrentMap[$RelPath].Hash
                Notes        = "New file not present in baseline"
            }
        }
    }

    foreach ($Row in $Results) {
        $Color = switch ($Row.Status) {
            "UNCHANGED"      { "Green" }
            "MODIFIED"       { "Red" }
            "MISSING"        { "Red" }
            "NEW_UNEXPECTED" { "Yellow" }
        }
        Write-Host ("[{0,-14}] {1} - {2}" -f $Row.Status, $Row.RelativePath, $Row.Notes) -ForegroundColor $Color
    }

    $Results | Export-Csv -Path $ReportCsv -NoTypeInformation -Encoding UTF8

    $CheckTime = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ")
    $LogLines = @(
        "File Integrity Verification Log"
        "Timestamp (UTC) : $CheckTime"
        "Target Directory: $ResolvedTarget"
        "Baseline Source : $BaselineCsv"
        "------------------------------------------------------------"
        "Summary: Unchanged=$($Counts.UNCHANGED), Modified=$($Counts.MODIFIED), Missing=$($Counts.MISSING), New=$($Counts.NEW_UNEXPECTED)"
        "------------------------------------------------------------"
    )
    foreach ($Row in $Results) {
        $LogLines += ("{0} | {1} | Baseline={2} | Current={3} | {4}" -f $Row.Status, $Row.RelativePath, $Row.BaselineHash, $Row.CurrentHash, $Row.Notes)
    }
    $LogLines | Out-File -FilePath $LogFile -Encoding UTF8

    Write-Host "`nSummary: Unchanged=$($Counts.UNCHANGED), Modified=$($Counts.MODIFIED), Missing=$($Counts.MISSING), New=$($Counts.NEW_UNEXPECTED)" -ForegroundColor Cyan
    Write-Host "CSV Report : $ReportCsv"
    Write-Host "Log File   : $LogFile`n"
}
