BeforeAll {
    . (Join-Path $PSScriptRoot '..\src\LifecycleToolkit.ps1')
}

Describe 'Lifecycle request validation' {
    It 'accepts valid new-hire data' {
        $row = [PSCustomObject]@{ Action='NewHire'; FirstName='Avery'; LastName='Stone'; UserPrincipalName='avery@example.test'; Department='IT' }
        (Get-RequestValidation $row).Count | Should -Be 0
    }

    It 'blocks a new hire missing required fields' {
        $row = [PSCustomObject]@{ Action='NewHire'; FirstName=''; LastName='Stone'; UserPrincipalName='avery@example.test'; Department='' }
        $findings = Get-RequestValidation $row
        $findings | Should -Contain 'NewHire requires FirstName'
        $findings | Should -Contain 'NewHire requires Department'
    }

    It 'blocks unsupported actions' {
        $row = [PSCustomObject]@{ Action='Promote'; FirstName='A'; LastName='B'; UserPrincipalName='a@example.test'; Department='IT' }
        (Get-RequestValidation $row)[0] | Should -Match 'Action must be'
    }
}

Describe 'Preview and report behavior' {
    BeforeAll { $sample = Join-Path $PSScriptRoot '..\data\requests.csv' }

    It 'returns ready and blocked rows without changing accounts' {
        $result = Invoke-LifecyclePreview -CsvPath $sample
        $result.Summary.Total | Should -Be 5
        $result.Summary.Ready | Should -Be 3
        $result.Summary.Blocked | Should -Be 2
    }

    It 'writes CSV and JSON audit reports' {
        $result = Invoke-LifecyclePreview -CsvPath $sample
        $folder = Join-Path $TestDrive 'reports'
        $files = Write-LifecycleReport -Result $result -OutputPath $folder
        Test-Path $files.Csv | Should -BeTrue
        Test-Path $files.Json | Should -BeTrue
    }
}
