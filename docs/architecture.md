# Architecture

gfwsetup is a thin PowerShell entrypoint over a module that owns the install and key-generation logic.

```mermaid
flowchart TD
  CLI["setup-git-ssh.ps1"] --> Mod["src/GfwSetup.psm1"]
  Mod --> Git["Install-GitIfMissing"]
  Mod --> Keygen["Resolve-SshKeygenPath"]
  Mod --> Comment["Get-SshKeyComment"]
  Mod --> NewKey["New-Ed25519SshKey"]
  Mod --> Agent["Add-SshKeyToAgent"]
  Mod --> Show["Show-PublicKey"]
  Git --> Winget["winget / existing git"]
  NewKey --> SshKeygen["ssh-keygen"]
  Show --> Clip["clipboard + terminal"]
```

## Components

| Piece | Role |
|-------|------|
| `setup-git-ssh.ps1` | CLI parameters; imports module; calls `Invoke-GfwSetup` |
| `src/GfwSetup.psm1` | All behavior (install, keygen, agent, display) |
| `tests/` | Pester unit + smoke tests |
| `scripts/test.ps1` | Coverage gate (100% on the module) |
| `scripts/lint.ps1` | PSScriptAnalyzer check mode |

## Design notes

- Key material stays under `%USERPROFILE%\.ssh`; tests redirect `USERPROFILE` to a temp directory.
- Empty passphrase uses `-N '""'` for Windows PowerShell 5.1 native-argument compatibility.
- ssh-agent loading is best-effort and never fails the overall setup.
