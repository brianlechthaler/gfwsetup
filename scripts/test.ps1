#Requires -Version 5.1
<#
.SYNOPSIS
  Run Pester tests with 100% coverage on src/GfwSetup.psm1.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

$pester = Get-Module -ListAvailable Pester | Sort-Object Version -Descending | Select-Object -First 1
if (-not $pester -or $pester.Version -lt [version]'5.0.0') {
    Install-Module Pester -Scope CurrentUser -Force -SkipPublisherCheck -MinimumVersion 5.0.0
}

Import-Module Pester -MinimumVersion 5.0.0

$config = New-PesterConfiguration
$config.Run.Path = Join-Path $root 'tests'
$config.Run.Exit = $false
$config.Run.PassThru = $true
$config.Output.Verbosity = 'Detailed'
$config.CodeCoverage.Enabled = $true
$config.CodeCoverage.Path = @(Join-Path $root 'src\GfwSetup.psm1')
$config.CodeCoverage.CoveragePercentTarget = 100
$config.CodeCoverage.OutputFormat = 'JaCoCo'
$config.CodeCoverage.OutputPath = Join-Path $root 'coverage.xml'

$result = Invoke-Pester -Configuration $config

if (-not $result) {
    throw 'Invoke-Pester returned no result. Ensure Pester 5+ with Run.PassThru = $true.'
}

if ($result.FailedCount -gt 0) {
    throw "Pester failed: $($result.FailedCount) failed test(s)."
}

function Get-CoveragePercent {
    param($CodeCoverage)

    if (-not $CodeCoverage) { return 0 }

    if ($null -ne $CodeCoverage.CoveragePercent) {
        return [double]$CodeCoverage.CoveragePercent
    }

    $analyzed = 0
    $executed = 0

    if ($null -ne $CodeCoverage.NumberOfCommandsAnalyzed) {
        $analyzed = [int]$CodeCoverage.NumberOfCommandsAnalyzed
        $executed = [int]$CodeCoverage.NumberOfCommandsExecuted
    }
    elseif ($CodeCoverage.CommandsAnalyzed) {
        $analyzed = @($CodeCoverage.CommandsAnalyzed).Count
        $executed = @($CodeCoverage.CommandsExecuted).Count
    }
    elseif ($CodeCoverage.CommandsAnalyzedCount) {
        $analyzed = [int]$CodeCoverage.CommandsAnalyzedCount
        $executed = [int]$CodeCoverage.CommandsExecutedCount
    }

    if ($analyzed -le 0) { return 0 }
    return ($executed / $analyzed) * 100
}

$covered = Get-CoveragePercent -CodeCoverage $result.CodeCoverage
Write-Host ("Coverage: {0:N2}%" -f $covered)

if ($covered -lt 100) {
    if ($result.CodeCoverage.MissedCommands) {
        $result.CodeCoverage.MissedCommands |
            Format-Table -AutoSize File, Function, Line, Command
    }
    throw "Coverage is $covered%; required 100% on src/GfwSetup.psm1."
}

Write-Host 'All tests passed with 100% coverage.'
