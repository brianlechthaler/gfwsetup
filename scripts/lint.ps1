#Requires -Version 5.1
<#
.SYNOPSIS
  Lint PowerShell sources with PSScriptAnalyzer (check mode).
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot

$psa = Get-Module -ListAvailable PSScriptAnalyzer | Sort-Object Version -Descending | Select-Object -First 1
if (-not $psa) {
    Install-Module PSScriptAnalyzer -Scope CurrentUser -Force -SkipPublisherCheck
}

Import-Module PSScriptAnalyzer

$targets = @(
    (Join-Path $root 'src\GfwSetup.psm1'),
    (Join-Path $root 'setup-git-ssh.ps1'),
    (Join-Path $root 'scripts\test.ps1'),
    (Join-Path $root 'scripts\lint.ps1'),
    (Join-Path $root 'tests\GfwSetup.Tests.ps1')
)

$exclude = @(
    'PSAvoidUsingWriteHost',
    'PSProvideCommentHelp',
    'PSUseShouldProcessForStateChangingFunctions'
)

$all = @()
foreach ($t in $targets) {
    Write-Host "Linting $t"
    $findings = @(Invoke-ScriptAnalyzer -Path $t -ExcludeRule $exclude -Severity @('Error', 'Warning'))
    $all += $findings
}

if ($all.Count -gt 0) {
    $all | Format-Table -AutoSize RuleName, Severity, ScriptName, Line, Message
    throw "PSScriptAnalyzer reported $($all.Count) finding(s)."
}

Write-Host 'Lint clean.'
