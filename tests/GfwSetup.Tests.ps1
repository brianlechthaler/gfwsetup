#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

BeforeAll {
    $script:modulePath = Join-Path $PSScriptRoot '..\src\GfwSetup.psm1' | Resolve-Path
    Import-Module $script:modulePath -Force

    function New-FakeSshKeygen {
        param([string]$Directory, [int]$ExitCode = 0)

        $path = Join-Path $Directory 'ssh-keygen.cmd'
        if ($ExitCode -ne 0) {
            @"
@echo off
exit /b $ExitCode
"@ | Set-Content -Path $path -Encoding ASCII
            return $path
        }

        @"
@echo off
setlocal enabledelayedexpansion
set KEYPATH=
set COMMENT=
:parse
if "%~1"=="" goto done
if /I "%~1"=="-f" (
  set KEYPATH=%~2
  shift
  shift
  goto parse
)
if /I "%~1"=="-C" (
  set COMMENT=%~2
  shift
  shift
  goto parse
)
shift
goto parse
:done
echo ssh-ed25519 AAAATEST !COMMENT!> "!KEYPATH!.pub"
type nul > "!KEYPATH!"
exit /b 0
"@ | Set-Content -Path $path -Encoding ASCII
        return $path
    }
}

Describe 'Write-GfwStep' {
    It 'writes a step banner without throwing' {
        { Write-GfwStep -Message 'hello' } | Should -Not -Throw
    }
}

Describe 'Install-GitIfMissing' {
    It 'returns when git is already available' {
        Mock Get-Command {
            param($Name)
            if ($Name -eq 'git') {
                return [pscustomobject]@{ Source = 'C:\fake\git.exe' }
            }
        } -ModuleName GfwSetup

        Mock -CommandName git -ModuleName GfwSetup { 'git version 2.45.0' }

        { Install-GitIfMissing } | Should -Not -Throw
    }

    It 'throws when git is missing and SkipGitInstall is set' {
        Mock Get-Command { $null } -ModuleName GfwSetup

        { Install-GitIfMissing -SkipGitInstall } | Should -Throw '*Git is not installed*'
    }

    It 'throws when winget is unavailable' {
        Mock Get-Command { $null } -ModuleName GfwSetup

        { Install-GitIfMissing } | Should -Throw '*winget is not available*'
    }

    It 'throws when winget install fails' {
        Mock Get-Command {
            param($Name)
            if ($Name -eq 'winget') {
                return [pscustomobject]@{ Source = 'C:\fake\winget.exe' }
            }
            return $null
        } -ModuleName GfwSetup

        Mock -CommandName winget -ModuleName GfwSetup {
            $global:LASTEXITCODE = 1
        }

        { Install-GitIfMissing } | Should -Throw '*winget failed*'
    }

    It 'throws when git remains missing after a successful winget install' {
        Mock Get-Command {
            param($Name)
            if ($Name -eq 'winget') {
                return [pscustomobject]@{ Source = 'C:\fake\winget.exe' }
            }
            return $null
        } -ModuleName GfwSetup

        Mock -CommandName winget -ModuleName GfwSetup {
            $global:LASTEXITCODE = 0
        }
        Mock Test-Path { $false } -ModuleName GfwSetup

        { Install-GitIfMissing } | Should -Throw '*Git not on PATH*'
    }

    It 'succeeds after winget install when git becomes available' {
        $script:gitHits = 0
        Mock Get-Command {
            param($Name)
            if ($Name -eq 'git') {
                $script:gitHits++
                if ($script:gitHits -eq 1) { return $null }
                return [pscustomobject]@{ Source = 'C:\Program Files\Git\cmd\git.exe' }
            }
            if ($Name -eq 'winget') {
                return [pscustomobject]@{ Source = 'C:\fake\winget.exe' }
            }
            return $null
        } -ModuleName GfwSetup

        Mock -CommandName winget -ModuleName GfwSetup {
            $global:LASTEXITCODE = 0
        }
        Mock Test-Path { $true } -ModuleName GfwSetup
        Mock -CommandName git -ModuleName GfwSetup { 'git version 2.45.0' }

        { Install-GitIfMissing } | Should -Not -Throw
    }
}

Describe 'Resolve-SshKeygenPath' {
    It 'returns PATH-resolved ssh-keygen when present' {
        Mock Get-Command {
            param($Name)
            if ($Name -eq 'ssh-keygen') {
                return [pscustomobject]@{ Source = 'C:\Windows\System32\OpenSSH\ssh-keygen.exe' }
            }
            return $null
        } -ModuleName GfwSetup

        Resolve-SshKeygenPath | Should -Be 'C:\Windows\System32\OpenSSH\ssh-keygen.exe'
    }

    It 'falls back to known install paths' {
        Mock Get-Command { $null } -ModuleName GfwSetup
        Mock Test-Path {
            param($Path)
            return "$Path" -like '*OpenSSH\ssh-keygen.exe'
        } -ModuleName GfwSetup

        $result = Resolve-SshKeygenPath
        $result | Should -Match 'ssh-keygen\.exe$'
    }

    It 'throws when ssh-keygen cannot be found' {
        Mock Get-Command { $null } -ModuleName GfwSetup
        Mock Test-Path { $false } -ModuleName GfwSetup

        { Resolve-SshKeygenPath } | Should -Throw '*ssh-keygen not found*'
    }
}

Describe 'Get-SshKeyComment' {
    It 'returns the Email parameter when provided' {
        Get-SshKeyComment -Email 'a@b.com' | Should -Be 'a@b.com'
    }

    It 'uses git config email when Email is empty' {
        Mock -CommandName git -ModuleName GfwSetup { 'git-user@example.com' }

        Get-SshKeyComment -Email '' | Should -Be 'git-user@example.com'
    }

    It 'prompts when Email and git config are empty' {
        Mock -CommandName git -ModuleName GfwSetup { $null }
        Mock Read-Host { 'prompted@example.com' } -ModuleName GfwSetup

        Get-SshKeyComment -Email '' | Should -Be 'prompted@example.com'
    }

    It 'throws when the prompt is blank' {
        Mock -CommandName git -ModuleName GfwSetup { $null }
        Mock Read-Host { '   ' } -ModuleName GfwSetup

        { Get-SshKeyComment -Email '' } | Should -Throw '*email*'
    }
}

Describe 'New-Ed25519SshKey' {
    BeforeEach {
        $script:tmp = Join-Path $TestDrive ("keys_" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $script:tmp | Out-Null
        $script:private = Join-Path $script:tmp 'id_ed25519'
        $script:public = "$script:private.pub"
        $script:fakeKeygen = New-FakeSshKeygen -Directory $script:tmp
    }

    It 'creates a public key file and returns trimmed contents' {
        $result = New-Ed25519SshKey -SshKeygenPath $script:fakeKeygen -PrivateKeyPath $script:private -Comment 'user@example.com'
        $result | Should -Be 'ssh-ed25519 AAAATEST user@example.com'
        Test-Path $script:public | Should -BeTrue
    }

    It 'skips regeneration when a key already exists and Force is not set' {
        Set-Content -Path $script:public -Value "ssh-ed25519 AAAEXISTING keep@example.com`n"
        New-Item -ItemType File -Path $script:private -Force | Out-Null

        $result = New-Ed25519SshKey -SshKeygenPath $script:fakeKeygen -PrivateKeyPath $script:private -Comment 'new@example.com'
        $result | Should -Be 'ssh-ed25519 AAAEXISTING keep@example.com'
    }

    It 'replaces an existing key when Force is set' {
        Set-Content -Path $script:public -Value 'ssh-ed25519 AAAOLD old@example.com'
        New-Item -ItemType File -Path $script:private -Force | Out-Null

        $result = New-Ed25519SshKey -SshKeygenPath $script:fakeKeygen -PrivateKeyPath $script:private -Comment 'new@example.com' -Force
        $result | Should -Be 'ssh-ed25519 AAAATEST new@example.com'
    }

    It 'throws when ssh-keygen exits non-zero' {
        $failKeygen = New-FakeSshKeygen -Directory $script:tmp -ExitCode 7

        { New-Ed25519SshKey -SshKeygenPath $failKeygen -PrivateKeyPath $script:private -Comment 'x@y.com' } |
            Should -Throw '*ssh-keygen failed*'
    }
}

Describe 'Add-SshKeyToAgent' {
    It 'returns quietly when ssh-agent service is missing' {
        Mock Get-Service { $null } -ModuleName GfwSetup

        { Add-SshKeyToAgent -PrivateKeyPath 'C:\x' -SshKeygenPath 'C:\OpenSSH\ssh-keygen.exe' } | Should -Not -Throw
    }

    It 'skips when ssh-agent is disabled' {
        Mock Get-Service {
            [pscustomobject]@{ StartType = 'Disabled'; Status = 'Stopped' }
        } -ModuleName GfwSetup

        { Add-SshKeyToAgent -PrivateKeyPath 'C:\x' -SshKeygenPath 'C:\OpenSSH\ssh-keygen.exe' } | Should -Not -Throw
    }

    It 'starts the agent and calls ssh-add when available' {
        $sshAdd = Join-Path $TestDrive 'ssh-add.cmd'
        "@echo off`r`nexit /b 0`r`n" | Set-Content -Path $sshAdd -Encoding ASCII

        Mock Get-Service {
            [pscustomobject]@{ StartType = 'Manual'; Status = 'Stopped' }
        } -ModuleName GfwSetup
        Mock Start-Service { } -ModuleName GfwSetup
        Mock Get-Command {
            param($Name)
            if ($Name -eq 'ssh-add') {
                return [pscustomobject]@{ Source = $sshAdd }
            }
            return $null
        } -ModuleName GfwSetup

        { Add-SshKeyToAgent -PrivateKeyPath 'C:\x' -SshKeygenPath 'C:\OpenSSH\ssh-keygen.exe' } | Should -Not -Throw
        Should -Invoke Start-Service -ModuleName GfwSetup -Times 1
    }

    It 'uses ssh-add beside ssh-keygen when ssh-add is not on PATH' {
        $bin = Join-Path $TestDrive ("openssh_" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $bin | Out-Null
        $sshAdd = Join-Path $bin 'ssh-add.cmd'
        "@echo off`r`nexit /b 0`r`n" | Set-Content -Path $sshAdd -Encoding ASCII

        Mock Get-Service {
            [pscustomobject]@{ StartType = 'Manual'; Status = 'Running' }
        } -ModuleName GfwSetup
        Mock Get-Command { $null } -ModuleName GfwSetup
        Mock Join-Path {
            param($Path, $ChildPath)
            if ($ChildPath -eq 'ssh-add.exe') { return $sshAdd }
            return (Microsoft.PowerShell.Management\Join-Path -Path $Path -ChildPath $ChildPath)
        } -ModuleName GfwSetup
        Mock Test-Path {
            param($Path)
            return "$Path" -eq $sshAdd
        } -ModuleName GfwSetup

        { Add-SshKeyToAgent -PrivateKeyPath 'C:\x' -SshKeygenPath (Join-Path $bin 'ssh-keygen.exe') } | Should -Not -Throw
    }

    It 'writes a warning when agent loading throws' {
        Mock Get-Service { throw 'boom' } -ModuleName GfwSetup

        { Add-SshKeyToAgent -PrivateKeyPath 'C:\x' -SshKeygenPath 'C:\OpenSSH\ssh-keygen.exe' } | Should -Not -Throw
    }
}

Describe 'Show-PublicKey' {
    It 'prints the key and copies to clipboard when Set-Clipboard works' {
        Mock Set-Clipboard { } -ModuleName GfwSetup

        { Show-PublicKey -PublicKey 'ssh-ed25519 AAA pub@x' -PrivateKeyPath 'C:\a\id' -Comment 'pub@x' } |
            Should -Not -Throw
        Should -Invoke Set-Clipboard -ModuleName GfwSetup -Times 1
    }

    It 'warns when clipboard copy fails' {
        Mock Set-Clipboard { throw 'no clipboard' } -ModuleName GfwSetup

        { Show-PublicKey -PublicKey 'ssh-ed25519 AAA pub@x' -PrivateKeyPath 'C:\a\id' -Comment 'pub@x' } |
            Should -Not -Throw
    }
}

Describe 'Invoke-GfwSetup' {
    It 'orchestrates setup and returns the public key' {
        Mock Install-GitIfMissing { } -ModuleName GfwSetup
        Mock Resolve-SshKeygenPath { 'C:\fake\ssh-keygen.exe' } -ModuleName GfwSetup
        Mock Get-SshKeyComment { 'orch@example.com' } -ModuleName GfwSetup
        Mock New-Ed25519SshKey { 'ssh-ed25519 AAAORCH orch@example.com' } -ModuleName GfwSetup
        Mock Add-SshKeyToAgent { } -ModuleName GfwSetup
        Mock Show-PublicKey { } -ModuleName GfwSetup
        Mock Test-Path { $true } -ModuleName GfwSetup

        $result = Invoke-GfwSetup -Email 'orch@example.com' -SkipGitInstall
        $result | Should -Be 'ssh-ed25519 AAAORCH orch@example.com'
        Should -Invoke Install-GitIfMissing -ModuleName GfwSetup -Times 1
        Should -Invoke New-Ed25519SshKey -ModuleName GfwSetup -Times 1
        Should -Invoke Show-PublicKey -ModuleName GfwSetup -Times 1
    }

    It 'creates ~/.ssh when missing' {
        $tmpProfile = Join-Path $TestDrive ("profile_" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tmpProfile | Out-Null
        $oldProfile = $env:USERPROFILE
        $env:USERPROFILE = $tmpProfile
        try {
            Mock Install-GitIfMissing { } -ModuleName GfwSetup
            Mock Resolve-SshKeygenPath { 'C:\fake\ssh-keygen.exe' } -ModuleName GfwSetup
            Mock Get-SshKeyComment { 'mkdir@example.com' } -ModuleName GfwSetup
            Mock New-Ed25519SshKey { 'ssh-ed25519 AAAMK mkdir@example.com' } -ModuleName GfwSetup
            Mock Add-SshKeyToAgent { } -ModuleName GfwSetup
            Mock Show-PublicKey { } -ModuleName GfwSetup

            Invoke-GfwSetup -Email 'mkdir@example.com' | Out-Null
            Test-Path (Join-Path $tmpProfile '.ssh') | Should -BeTrue
        }
        finally {
            $env:USERPROFILE = $oldProfile
        }
    }
}

Describe 'setup-git-ssh.ps1 entrypoint' {
    It 'generates a real key when ssh-keygen is available' {
        $keygen = Get-Command ssh-keygen -ErrorAction SilentlyContinue
        if (-not $keygen) {
            Set-ItResult -Skipped -Because 'ssh-keygen not available'
            return
        }

        $entry = Join-Path $PSScriptRoot '..\setup-git-ssh.ps1' | Resolve-Path
        $tmpProfile = Join-Path $TestDrive ("entry_" + [guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tmpProfile | Out-Null
        $oldProfile = $env:USERPROFILE
        $env:USERPROFILE = $tmpProfile
        try {
            & $entry -Email 'entry@example.com' -SkipGitInstall -KeyName 'id_ed25519_test'
            $pub = Join-Path $tmpProfile '.ssh\id_ed25519_test.pub'
            Test-Path $pub | Should -BeTrue
            (Get-Content -Raw $pub).Trim() | Should -Match '^ssh-ed25519 .+ entry@example.com$'
        }
        finally {
            $env:USERPROFILE = $oldProfile
        }
    }
}
