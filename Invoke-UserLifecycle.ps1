[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$CsvPath = (Join-Path $PSScriptRoot 'data\requests.csv'),

    [Parameter()]
    [ValidateNotNullOrEmpty()]
    [string]$OutputPath = (Join-Path $PSScriptRoot 'output'),

    [Parameter()]
    [switch]$Json
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'src\LifecycleToolkit.ps1')

try {
    $result = Invoke-LifecyclePreview -CsvPath $CsvPath
    Show-LifecycleSummary -Result $result

    if ($WhatIfPreference) { Write-Host "`nWhatIf: Would write timestamped audit report." -ForegroundColor Yellow } else {
        $files = Write-LifecycleReport -Result $result -OutputPath $OutputPath
        Write-Host "`nAudit files written:" -ForegroundColor Cyan
        Write-Host "  CSV : $($files.Csv)"
        Write-Host "  JSON: $($files.Json)"
    }

    if ($Json) {
        $result.Requests | ConvertTo-Json -Depth 5
    }

    if ($result.Summary.Blocked -gt 0) { exit 2 }
} catch {
    Write-Error $_
    exit 1
}

