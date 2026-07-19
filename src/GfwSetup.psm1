#Requires -Version 5.1
<#
.SYNOPSIS
  Git for Windows install helpers and SSH key generation for Git hosting.
#>

Set-StrictMode -Version Latest

function Write-GfwStep {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Message)

    Write-Host ""
    Write-Host "==> $Message" -ForegroundColor Cyan
}

function Install-GitIfMissing {
    [CmdletBinding()]
    param(
        [switch]$SkipGitInstall
    )

    $git = Get-Command git -ErrorAction SilentlyContinue
    if ($git) {
        Write-Host "Git found: $($git.Source)"
        & git --version
        return
    }

    if ($SkipGitInstall) {
        throw "Git is not installed. Install Git for Windows, then re-run this script."
    }

    Write-GfwStep "Git not found - installing Git for Windows via winget"
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if (-not $winget) {
        throw "winget is not available. Install Git from https://git-scm.com/download/win then re-run this script."
    }

    & winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) {
        throw "winget failed to install Git (exit code $LASTEXITCODE)."
    }

    $gitPaths = @(
        "${env:ProgramFiles}\Git\cmd",
        "${env:ProgramFiles}\Git\usr\bin",
        "${env:ProgramFiles(x86)}\Git\cmd"
    )
    foreach ($p in $gitPaths) {
        if ((Test-Path $p) -and ($env:Path -notlike "*$p*")) {
            $env:Path = "$p;$env:Path"
        }
    }

    $git = Get-Command git -ErrorAction SilentlyContinue
    if (-not $git) {
        Write-Warning "Git was installed but is not on PATH yet. Open a new terminal and re-run this script."
        throw "Git not on PATH after install."
    }

    Write-Host "Git installed: $($git.Source)"
    & git --version
}

function Resolve-SshKeygenPath {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $cmd = Get-Command ssh-keygen -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }

    $candidates = @(
        "${env:ProgramFiles}\Git\usr\bin\ssh-keygen.exe",
        "${env:ProgramFiles(x86)}\Git\usr\bin\ssh-keygen.exe",
        "${env:WINDIR}\System32\OpenSSH\ssh-keygen.exe"
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { return $c }
    }

    throw "ssh-keygen not found. Install Git for Windows or enable OpenSSH Client (Windows Optional Features)."
}

function Get-SshKeyComment {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [string]$Email = ""
    )

    if ($Email) { return $Email }

    $gitEmail = & git config --global user.email 2>$null
    if ($gitEmail) { return $gitEmail.Trim() }

    $prompt = Read-Host "Email for SSH key comment (shown on GitHub/GitLab)"
    if ([string]::IsNullOrWhiteSpace($prompt)) {
        throw "An email (or other comment) is required for the SSH key."
    }
    return $prompt.Trim()
}

function New-Ed25519SshKey {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)][string]$SshKeygenPath,
        [Parameter(Mandatory)][string]$PrivateKeyPath,
        [Parameter(Mandatory)][string]$Comment,
        [switch]$Force
    )

    $publicKeyPath = "$PrivateKeyPath.pub"

    if ((Test-Path $PrivateKeyPath) -or (Test-Path $publicKeyPath)) {
        if (-not $Force) {
            Write-GfwStep "SSH key already exists at $PrivateKeyPath - skipping generation (use -Force to replace)"
            return (Get-Content -Raw $publicKeyPath).Trim()
        }

        Write-GfwStep "Removing existing key (-Force)"
        Remove-Item -Force -ErrorAction SilentlyContinue $PrivateKeyPath, $publicKeyPath
    }

    Write-GfwStep "Generating ed25519 key: $PrivateKeyPath"
    # '""' is the reliable way to pass an empty passphrase to a native exe on Windows PowerShell 5.1.
    & $SshKeygenPath -t ed25519 -C $Comment -f $PrivateKeyPath -q -N '""'
    if ($LASTEXITCODE -ne 0) {
        throw "ssh-keygen failed (exit code $LASTEXITCODE)."
    }

    return (Get-Content -Raw $publicKeyPath).Trim()
}

function Add-SshKeyToAgent {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$PrivateKeyPath,
        [Parameter(Mandatory)][string]$SshKeygenPath
    )

    Write-GfwStep "Loading key into ssh-agent (best effort)"
    try {
        $agent = Get-Service ssh-agent -ErrorAction SilentlyContinue
        if (-not $agent) { return }

        if ($agent.StartType -eq "Disabled") {
            Write-Host "ssh-agent service is disabled; skipping agent load."
            return
        }

        if ($agent.Status -ne "Running") {
            Start-Service ssh-agent -ErrorAction SilentlyContinue
        }

        $sshAdd = Get-Command ssh-add -ErrorAction SilentlyContinue
        if (-not $sshAdd) {
            $sshAddPath = Join-Path (Split-Path $SshKeygenPath) "ssh-add.exe"
            if (Test-Path $sshAddPath) {
                $sshAdd = [pscustomobject]@{ Source = $sshAddPath }
            }
        }

        if ($sshAdd) {
            & $sshAdd.Source $PrivateKeyPath 2>$null
        }
    }
    catch {
        Write-Warning "Could not load key into ssh-agent: $_"
    }
}

function Show-PublicKey {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$PublicKey,
        [Parameter(Mandatory)][string]$PrivateKeyPath,
        [Parameter(Mandatory)][string]$Comment
    )

    Write-Host ""
    Write-Host "========== PUBLIC KEY (copy this) ==========" -ForegroundColor Yellow
    Write-Host $PublicKey -ForegroundColor White
    Write-Host "============================================" -ForegroundColor Yellow
    Write-Host ""

    try {
        Set-Clipboard -Value $PublicKey
        Write-Host "Public key copied to clipboard." -ForegroundColor Green
    }
    catch {
        Write-Warning "Could not copy to clipboard. Select and copy the key above."
    }

    Write-Host ""
    Write-Host "Next steps:" -ForegroundColor Cyan
    Write-Host "  1. Add the key at https://github.com/settings/keys  (New SSH key)"
    Write-Host "     or GitLab: Preferences -> SSH Keys"
    Write-Host "  2. Test:  ssh -T git@github.com"
    Write-Host "  3. Optional git identity:"
    Write-Host '       git config --global user.name "Your Name"'
    Write-Host "       git config --global user.email `"$Comment`""
    Write-Host ""
    Write-Host "Private key (keep secret): $PrivateKeyPath"
    Write-Host "Public key:                 $PrivateKeyPath.pub"
}

function Invoke-GfwSetup {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Interactive setup writes colored status output to the host.')]
    param(
        [string]$Email = "",
        [string]$KeyName = "id_ed25519",
        [switch]$Force,
        [switch]$SkipGitInstall
    )

    Write-Host "Git for Windows + SSH key setup" -ForegroundColor Green

    Install-GitIfMissing -SkipGitInstall:$SkipGitInstall

    $sshKeygen = Resolve-SshKeygenPath
    Write-Host "Using ssh-keygen: $sshKeygen"

    $sshDir = Join-Path $env:USERPROFILE ".ssh"
    if (-not (Test-Path $sshDir)) {
        Write-GfwStep "Creating $sshDir"
        New-Item -ItemType Directory -Path $sshDir -Force | Out-Null
    }

    $privateKey = Join-Path $sshDir $KeyName
    $comment = Get-SshKeyComment -Email $Email
    $publicKey = New-Ed25519SshKey -SshKeygenPath $sshKeygen -PrivateKeyPath $privateKey -Comment $comment -Force:$Force
    Add-SshKeyToAgent -PrivateKeyPath $privateKey -SshKeygenPath $sshKeygen
    Show-PublicKey -PublicKey $publicKey -PrivateKeyPath $privateKey -Comment $comment

    return $publicKey
}

Export-ModuleMember -Function @(
    'Write-GfwStep',
    'Install-GitIfMissing',
    'Resolve-SshKeygenPath',
    'Get-SshKeyComment',
    'New-Ed25519SshKey',
    'Add-SshKeyToAgent',
    'Show-PublicKey',
    'Invoke-GfwSetup'
)
