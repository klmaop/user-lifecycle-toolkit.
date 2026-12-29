param(
    [string]$CsvPath = (Join-Path $PSScriptRoot "requests.csv"),
    [string]$LogPath = (Join-Path $PSScriptRoot "logs"),
    [switch]$CheckEntraReadOnly
)

$ErrorActionPreference = "Stop"

$requiredColumns = @("Action", "FirstName", "LastName", "UserPrincipalName", "Department")
if (-not (Test-Path -LiteralPath $CsvPath -PathType Leaf)) {
    throw "CSV file not found: $CsvPath"
}

$requests = @(Import-Csv -LiteralPath $CsvPath)
if ($requests.Count -eq 0) { throw "CSV contains no request rows: $CsvPath" }
$headers = @($requests[0].PSObject.Properties.Name)
$missingColumns = @($requiredColumns | Where-Object { $_ -notin $headers })
if ($missingColumns.Count -gt 0) { throw "CSV is missing required columns: $($missingColumns -join ', ')" }

$validActions = @("NewHire", "ChangeDepartment", "Offboard")
$duplicateUPNs = @(
    $requests | Group-Object { ([string]$_.UserPrincipalName).Trim().ToLowerInvariant() } |
        Where-Object { $_.Name -and $_.Count -gt 1 } | ForEach-Object Name
)

$plan = foreach ($request in $requests) {
    $problems = [System.Collections.Generic.List[string]]::new()
    $action = ([string]$request.Action).Trim()
    $upn = ([string]$request.UserPrincipalName).Trim()

    if ($action -notin $validActions) { $problems.Add("Action must be NewHire, ChangeDepartment, or Offboard") }
    if ([string]::IsNullOrWhiteSpace($upn)) {
        $problems.Add("UserPrincipalName is required")
    } elseif ($upn -notmatch '^[^\s@]+@[^\s@]+\.[^\s@]+$') {
        $problems.Add("UserPrincipalName does not look like an email-style sign-in name")
    }
    if ($upn -and $upn.ToLowerInvariant() -in $duplicateUPNs) { $problems.Add("Duplicate UserPrincipalName in CSV") }
    if ($action -eq "NewHire") {
        if ([string]::IsNullOrWhiteSpace($request.FirstName)) { $problems.Add("NewHire requires FirstName") }
        if ([string]::IsNullOrWhiteSpace($request.LastName)) { $problems.Add("NewHire requires LastName") }
        if ([string]::IsNullOrWhiteSpace($request.Department)) { $problems.Add("NewHire requires Department") }
    }
    if ($action -eq "ChangeDepartment" -and [string]::IsNullOrWhiteSpace($request.Department)) {
        $problems.Add("ChangeDepartment requires Department")
    }

    $change = if ($problems.Count -gt 0) {
        "Blocked: fix validation issues first"
    } else {
        switch ($action) {
            "NewHire" { "Would create user $($request.FirstName) $($request.LastName) in $($request.Department)" }
            "ChangeDepartment" { "Would change department to $($request.Department)" }
            "Offboard" { "Would disable this user" }
        }
    }

    [PSCustomObject]@{
        Action = $action
        UserPrincipalName = $upn
        Status = if ($problems.Count -eq 0) { "Ready" } else { "Blocked" }
        PlannedChange = $change
        Validation = if ($problems.Count -eq 0) { "OK" } else { $problems -join "; " }
    }
}

$plan | Format-Table -AutoSize
$readyCount = @($plan | Where-Object Status -eq "Ready").Count
$blockedCount = @($plan | Where-Object Status -eq "Blocked").Count
Write-Host "`nSummary: $readyCount ready, $blockedCount blocked"

New-Item -ItemType Directory -Path $LogPath -Force | Out-Null
$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$logFile = Join-Path $LogPath "preview-$timestamp.csv"
$plan | Export-Csv -LiteralPath $logFile -NoTypeInformation -Encoding utf8
Write-Host "Preview log saved to $logFile"

if ($CheckEntraReadOnly) {
    if (-not (Get-Command Connect-MgGraph -ErrorAction SilentlyContinue)) {
        throw "Microsoft Graph PowerShell is unavailable in this session. No directory changes were made."
    }
    Write-Host "Connecting with read-only User.ReadBasic.All permission. This project does not write to Entra ID."
    Connect-MgGraph -Scopes "User.ReadBasic.All" -UseDeviceAuthentication
    $context = Get-MgContext
    if (-not $context) { throw "Graph sign-in did not complete." }
    Write-Host "Connected to tenant $($context.TenantId) as $($context.Account). Read-only check complete."
    Disconnect-MgGraph
}
