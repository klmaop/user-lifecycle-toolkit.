# User Lifecycle Toolkit

A PowerShell portfolio project for validating user lifecycle requests from CSV. The default mode is preview-only: it validates input, identifies duplicates, prints planned actions, and writes a timestamped CSV log. It does not create, edit, or disable accounts.

## Files

- `Invoke-UserLifecycle.ps1` — validates CSV requests, displays a safe preview, and writes a log.
- `requests.csv` — fictional sample requests using the reserved `example.test` domain.
- `.gitignore` — excludes generated logs.

## Requirements

- Windows PowerShell 5.1 or PowerShell 7 for preview mode.
- Microsoft Graph PowerShell Authentication and Users modules for the optional read-only Entra check.

## Run the local preview

```powershell
.\Invoke-UserLifecycle.ps1
```

Use alternate paths when needed:

```powershell
.\Invoke-UserLifecycle.ps1 -CsvPath .\requests.csv -LogPath .\logs
```

The CSV needs these headers: `Action,FirstName,LastName,UserPrincipalName,Department`.

Supported actions are `NewHire`, `ChangeDepartment`, and `Offboard`. Invalid rows and duplicate user principal names are marked `Blocked`. Valid rows are marked `Ready`; that means only that the request passed validation, not that an account action occurred.

## Optional Entra read-only check

The `-CheckEntraReadOnly` switch requests delegated `User.ReadBasic.All` access through Microsoft Graph and then disconnects. It does not create, update, or disable users.

```powershell
.\Invoke-UserLifecycle.ps1 -CheckEntraReadOnly
```

This requires an approved Microsoft Graph sign-in in the current shell and tenant. The author's personal Azure tenant may block Microsoft Graph Command Line Tools using Security Defaults (error 530035). Do not disable security protections just to run this check; skip the switch if access is blocked.

## Logs

Each run saves a timestamped CSV preview under `logs` by default. Generated logs may contain account identifiers, so they are excluded from Git.

## Safety boundary

This version is intentionally preview-only. It contains no account-writing commands. Real lifecycle actions should be added only in a dedicated test tenant, behind explicit confirmation and a dry-run/WhatIf workflow.
