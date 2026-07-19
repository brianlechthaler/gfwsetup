# PowerShell tooling image used by CI and for distributing the scripts.
FROM mcr.microsoft.com/powershell:7.4-ubuntu-22.04

LABEL org.opencontainers.image.source="https://github.com/brianlechthaler/gfwsetup"
LABEL org.opencontainers.image.description="Git for Windows + SSH key setup helpers (PowerShell)"

WORKDIR /app

COPY src/ ./src/
COPY setup-git-ssh.ps1 ./
COPY scripts/ ./scripts/
COPY tests/ ./tests/
COPY PSScriptAnalyzerSettings.psd1 ./
COPY README.md ./

RUN pwsh -NoLogo -NoProfile -Command \
    "Install-Module Pester -Scope AllUsers -Force -SkipPublisherCheck -MinimumVersion 5.0.0; \
     Install-Module PSScriptAnalyzer -Scope AllUsers -Force -SkipPublisherCheck"

ENTRYPOINT ["pwsh", "-NoLogo", "-NoProfile"]
CMD ["-Command", "Write-Host 'gfwsetup image. Run: pwsh -File /app/scripts/test.ps1 or /app/scripts/lint.ps1'"]
