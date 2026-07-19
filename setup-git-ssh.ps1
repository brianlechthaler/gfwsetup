#Requires -Version 5.1
<#
.SYNOPSIS
  Sets up Git for Windows (if needed) and generates an SSH key for Git hosting.

.DESCRIPTION
  - Installs Git for Windows via winget when git is missing
  - Creates ~/.ssh if needed
  - Generates an ed25519 SSH key (skips if the key already exists unless -Force)
  - Prints the public key and copies it to the clipboard when possible

.EXAMPLE
  .\setup-git-ssh.ps1
  .\setup-git-ssh.ps1 -Email "you@example.com"
  .\setup-git-ssh.ps1 -Force
#>

[CmdletBinding()]
param(
    [string]$Email = "",
    [string]$KeyName = "id_ed25519",
    [switch]$Force,
    [switch]$SkipGitInstall
)

$ErrorActionPreference = "Stop"
$modulePath = Join-Path $PSScriptRoot "src\GfwSetup.psm1"
Import-Module $modulePath -Force

Invoke-GfwSetup -Email $Email -KeyName $KeyName -Force:$Force -SkipGitInstall:$SkipGitInstall
