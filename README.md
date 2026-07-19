# gfwsetup

Installs Git for Windows when needed and generates an ed25519 SSH key, then prints the public key for GitHub/GitLab.

## Quick start

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\setup-git-ssh.ps1 -Email "you@example.com"
```

See [Getting started](docs/getting-started.md) for options, identity setup, and troubleshooting.

## Documentation

- [Getting started](docs/getting-started.md)
- [Architecture](docs/architecture.md)
- [Features](docs/features/)

## Requirements

- Windows 10/11 with PowerShell 5.1+
- `winget` (only if Git is not already installed)
- `ssh-keygen` from Git for Windows or Windows OpenSSH

## Development

```powershell
.\scripts\lint.ps1
.\scripts\test.ps1
```

## License

MIT
