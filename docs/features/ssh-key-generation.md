# SSH key generation

Creates an ed25519 key pair, loads it into ssh-agent when possible, and prints the public key.

## Overview

Defaults:

- Algorithm: ed25519
- Path: `%USERPROFILE%\.ssh\id_ed25519`
- Passphrase: empty
- Comment: `-Email`, else `git config --global user.email`, else an interactive prompt

Existing keys are left alone unless `-Force` is passed.

## Usage

```powershell
.\setup-git-ssh.ps1 -Email "you@example.com"
.\setup-git-ssh.ps1 -Email "you@example.com" -KeyName "id_ed25519_work"
.\setup-git-ssh.ps1 -Email "you@example.com" -Force
```

After the public key is printed, add it to your Git host and verify:

```powershell
ssh -T git@github.com
```

## Configuration

| Option | Default | Description |
|--------|---------|-------------|
| `-Email` | git config / prompt | Public key comment |
| `-KeyName` | `id_ed25519` | Filename under `~\.ssh` |
| `-Force` | off | Delete and regenerate an existing pair |

## Diagram

```mermaid
sequenceDiagram
  participant User
  participant Script
  participant Keygen as ssh-keygen
  participant Host as GitHub/GitLab

  User->>Script: run with -Email
  Script->>Keygen: ed25519 keypair
  Keygen-->>Script: id_ed25519.pub
  Script-->>User: print + clipboard
  User->>Host: paste public key
  User->>Host: ssh -T git@github.com
```

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| Key skipped | Pass `-Force` only if you intend to replace the old key |
| `ssh-keygen failed` | Check OpenSSH/Git install; ensure the target path is writable |
| Agent not loaded | Enable and start the `ssh-agent` service, or add the key manually with `ssh-add` |

## Related

- [Getting started](../getting-started.md)
- [Git install](git-install.md)
