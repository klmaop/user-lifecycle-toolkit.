# User Lifecycle Automation Toolkit

A portfolio-grade PowerShell operations project for processing user lifecycle requests safely. It validates intake data, detects duplicate request IDs and sign-in names, creates a human-readable action plan, summarizes blocked work, and writes timestamped CSV and JSON audit artifacts.

## Safety model

This project is intentionally **preview-only**. `-WhatIf` is supported by the command interface, and no directory-writing commands exist in this version. `Ready` means the row passed validation; it does not mean an account was changed. The sample data uses the reserved `example.test` domain.

## Repository layout

```text
.
├── Invoke-UserLifecycle.ps1
├── data\requests.csv
├── src\LifecycleToolkit.ps1
├── tests\LifecycleToolkit.Tests.ps1
├── output\                 # generated reports; ignored by Git
└── README.md
```

## Requirements

- PowerShell 7 recommended (preview mode also uses standard PowerShell cmdlets).
- Pester 5 to run the test suite.
- No Azure subscription is required for preview mode.

## Run a preview

```powershell
./Invoke-UserLifecycle.ps1
```

Choose an alternate input or report folder:

```powershell
./Invoke-UserLifecycle.ps1 -CsvPath ./data/requests.csv -OutputPath ./output
```

See JSON on screen too:

```powershell
./Invoke-UserLifecycle.ps1 -Json
```

Use PowerShell's common `-WhatIf` parameter to preview report-file writing:

```powershell
./Invoke-UserLifecycle.ps1 -WhatIf
```

The script never provisions, edits, or disables identities. It validates CSV rows and writes local audit files only.

## CSV contract

Required columns:

```text
RequestId,Action,FirstName,LastName,UserPrincipalName,Department,Manager,EffectiveDate
```

Supported actions: `NewHire`, `ChangeDepartment`, `Offboard`.

Validation includes required columns, supported actions, action-specific fields, email-style UPN shape, duplicate request IDs, duplicate UPNs, and effective-date parsing. Invalid rows are marked `Blocked` with findings; valid rows are marked `Ready` with a planned action.

## Reports and exit codes

Each run writes timestamped files under `output/` (or `-OutputPath`):

- `lifecycle-preview-<timestamp>.csv`
- `lifecycle-preview-<timestamp>.json`

Exit code `0` means all rows passed validation. Exit code `2` means one or more rows are blocked. Exit code `1` means the run failed before producing a preview.

## Tests

Install Pester if needed, then run:

```powershell
Install-Module Pester -Scope CurrentUser
Invoke-Pester ./tests
```

## Interview talking points

- Separation of intake, validation, presentation, and report writing.
- Idempotency and duplicate detection before any future account operation.
- Explicit preview-first safety boundary and actionable findings.
- Structured audit artifacts and predictable exit codes for CI/schedulers.
- Future work: add an adapter interface, tenant-scoped read-only inventory, approval gates, and only then guarded write operations in a dedicated lab tenant.
