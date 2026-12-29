Set-StrictMode -Version Latest

function Get-RequestValidation {
    [CmdletBinding()]
    param([Parameter(Mandatory)][psobject]$Request)
    $issues = [System.Collections.Generic.List[string]]::new()
    $action = ([string]$Request.Action).Trim()
    $upn = ([string]$Request.UserPrincipalName).Trim()
    if ($action -notin @('NewHire', 'ChangeDepartment', 'Offboard')) { $issues.Add('Action must be NewHire, ChangeDepartment, or Offboard') }
    if ([string]::IsNullOrWhiteSpace($upn)) { $issues.Add('UserPrincipalName is required') }
    elseif ($upn -notmatch '^[^\s@]+@[^\s@]+\.[^\s@]+$') { $issues.Add('UserPrincipalName must be an email-style sign-in name') }
    if ($action -eq 'NewHire') {
        foreach ($field in @('FirstName', 'LastName', 'Department')) {
            if ([string]::IsNullOrWhiteSpace([string]$Request.$field)) { $issues.Add("NewHire requires $field") }
        }
    }
    if ($action -eq 'ChangeDepartment' -and [string]::IsNullOrWhiteSpace([string]$Request.Department)) { $issues.Add('ChangeDepartment requires Department') }
    return $issues.ToArray()
}

function Get-PlannedAction {
    [CmdletBinding()]
    param([Parameter(Mandatory)][psobject]$Request)
    switch (([string]$Request.Action).Trim()) {
        'NewHire' { "Create $($Request.FirstName) $($Request.LastName) in '$($Request.Department)'"; break }
        'ChangeDepartment' { "Set department to '$($Request.Department)'"; break }
        'Offboard' { 'Disable sign-in and start offboarding checklist'; break }
        default { 'No action: unsupported request' }
    }
}

function Invoke-LifecyclePreview {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$CsvPath)
    if (-not (Test-Path -LiteralPath $CsvPath -PathType Leaf)) { throw "Input CSV not found: $CsvPath" }
    $raw = @(Import-Csv -LiteralPath $CsvPath -ErrorAction Stop)
    if ($raw.Count -eq 0) { throw 'Input CSV has a header but no request rows.' }
    $required = @('RequestId','Action','FirstName','LastName','UserPrincipalName','Department','Manager','EffectiveDate')
    $headers = @($raw[0].PSObject.Properties.Name)
    $missing = @($required | Where-Object { $_ -notin $headers })
    if ($missing.Count) { throw "CSV is missing required columns: $($missing -join ', ')" }
    $duplicateIds = @($raw | Group-Object { ([string]$_.RequestId).Trim().ToLowerInvariant() } | Where-Object Count -gt 1 | ForEach-Object Name)
    $duplicateUPNs = @($raw | Where-Object { $_.UserPrincipalName } | Group-Object { ([string]$_.UserPrincipalName).Trim().ToLowerInvariant() } | Where-Object Count -gt 1 | ForEach-Object Name)
    $items = foreach ($row in $raw) {
        $issues = [System.Collections.Generic.List[string]]::new()
        foreach ($finding in @(Get-RequestValidation -Request $row)) { if ($finding) { $issues.Add($finding) } }
        $id = ([string]$row.RequestId).Trim(); $upn = ([string]$row.UserPrincipalName).Trim()
        if (-not $id) { $issues.Add('RequestId is required') } elseif ($id.ToLowerInvariant() -in $duplicateIds) { $issues.Add('Duplicate RequestId in CSV') }
        if ($upn -and $upn.ToLowerInvariant() -in $duplicateUPNs) { $issues.Add('Duplicate UserPrincipalName in CSV') }
        if ($row.EffectiveDate) { $parsed = [datetime]::MinValue; if (-not [datetime]::TryParse([string]$row.EffectiveDate,[ref]$parsed)) { $issues.Add('EffectiveDate must be a valid date') } }
        $status = if ($issues.Count) { 'Blocked' } else { 'Ready' }
        [PSCustomObject]@{
            RequestId=$id; Action=([string]$row.Action).Trim(); UserPrincipalName=$upn
            Department=([string]$row.Department).Trim(); EffectiveDate=([string]$row.EffectiveDate).Trim()
            Status=$status; PlannedAction=if ($status -eq 'Ready') { Get-PlannedAction $row } else { 'Blocked: resolve validation findings' }
            Findings=if ($issues.Count) { $issues -join '; ' } else { 'Validated' }
        }
    }
    [PSCustomObject]@{
        GeneratedAt=Get-Date; Source=(Resolve-Path -LiteralPath $CsvPath).Path
        Summary=[PSCustomObject]@{ Total=@($items).Count; Ready=@($items | Where-Object Status -eq 'Ready').Count; Blocked=@($items | Where-Object Status -eq 'Blocked').Count }
        Requests=@($items)
    }
}

function Show-LifecycleSummary {
    [CmdletBinding()]
    param([Parameter(Mandatory)][psobject]$Result)
    Write-Host "`nUSER LIFECYCLE TOOLKIT | SAFE PREVIEW" -ForegroundColor Cyan
    Write-Host "Source: $($Result.Source)"
    $Result.Requests | Format-Table RequestId,Action,UserPrincipalName,Status,PlannedAction,Findings -Wrap -AutoSize
    $color = if ($Result.Summary.Blocked) { 'Yellow' } else { 'Green' }
    Write-Host ("Summary: {0} total | {1} ready | {2} blocked" -f $Result.Summary.Total,$Result.Summary.Ready,$Result.Summary.Blocked) -ForegroundColor $color
    Write-Host 'Preview only: no directory changes are performed.' -ForegroundColor DarkGray
}

function Write-LifecycleReport {
    [CmdletBinding()]
    param([Parameter(Mandatory)][psobject]$Result,[Parameter(Mandatory)][string]$OutputPath)
    New-Item -ItemType Directory -Path $OutputPath -Force | Out-Null
    $stamp=Get-Date -Format 'yyyyMMdd-HHmmss'; $csv=Join-Path $OutputPath "lifecycle-preview-$stamp.csv"; $json=Join-Path $OutputPath "lifecycle-preview-$stamp.json"
    $Result.Requests | Export-Csv -LiteralPath $csv -NoTypeInformation -Encoding utf8
    $Result | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $json -Encoding utf8
    [PSCustomObject]@{Csv=$csv;Json=$json}
}


