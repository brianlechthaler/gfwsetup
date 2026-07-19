# Getting started

## Install and run

Clone this repo, then:

```powershell
cd gfwsetup
Set-ExecutionPolicy -Scope Process Bypass
.\setup-git-ssh.ps1 -Email "you@example.com"
```

The script:

1. Ensures `git` is available (installs Git for Windows via winget if missing)
2. Creates `%USERPROFILE%\.ssh` if needed
3. Generates `id_ed25519` / `id_ed25519.pub` (ed25519, empty passphrase)
4. Prints the public key and copies it to the clipboard when possible

Add the printed key at https://github.com/settings/keys (or your Git host), then test:

```powershell
ssh -T git@github.com
```

## Parameters

| Parameter | Default | Description |
|-----------|---------|-------------|
| `-Email` | (prompt / git config) | Comment embedded in the public key |
| `-KeyName` | `id_ed25519` | Base filename under `~\.ssh` |
| `-Force` | off | Replace an existing key pair |
| `-SkipGitInstall` | off | Fail instead of installing Git when missing |

## Optional Git identity

```powershell
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
```

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `winget is not available` | Install Git from https://git-scm.com/download/win, then re-run |
| `Git not on PATH after install` | Open a new terminal and re-run |
| `ssh-keygen not found` | Install Git for Windows or enable OpenSSH Client |
| Clipboard copy failed | Select and copy the public key block from the terminal |
| Existing key skipped | Pass `-Force` to regenerate (overwrites the old key) |

## Related

- [SSH key generation](features/ssh-key-generation.md)
- [Git install](features/git-install.md)
