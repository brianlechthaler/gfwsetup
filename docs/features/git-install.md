# Git install

Ensures `git` is on PATH, installing Git for Windows via winget when it is missing.

## Overview

`Install-GitIfMissing` looks up `git`. If found, it prints the version and returns. If missing and `-SkipGitInstall` is set, it throws. Otherwise it runs winget, refreshes common Git PATH locations for the current session, and verifies `git` again.

## Usage

```powershell
.\setup-git-ssh.ps1 -Email "you@example.com"
# or fail instead of installing:
.\setup-git-ssh.ps1 -Email "you@example.com" -SkipGitInstall
```

## Configuration

| Option | Default | Description |
|--------|---------|-------------|
| `-SkipGitInstall` | off | Do not call winget; error if git is absent |

## Diagram

```mermaid
flowchart TD
  A[Lookup git] -->|found| B[Print version]
  A -->|missing| C{SkipGitInstall?}
  C -->|yes| D[Throw]
  C -->|no| E[winget install Git.Git]
  E --> F[Refresh PATH]
  F --> G{git on PATH?}
  G -->|yes| B
  G -->|no| H[Throw: reopen terminal]
```

## Troubleshooting

| Error | Cause | Fix |
|-------|-------|-----|
| `winget is not available` | No App Installer / winget | Install Git manually from git-scm.com |
| `winget failed` | Installer error | Retry, or install Git manually |
| `Git not on PATH after install` | Session PATH stale | Open a new PowerShell window |

## Related

- [Getting started](../getting-started.md)
- [SSH key generation](ssh-key-generation.md)
