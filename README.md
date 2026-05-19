# Codex Azure Deployment Guide

This repository contains one-click install scripts for deploying Codex with Azure OpenAI / Azure Foundry credentials on macOS and Windows.

## Included Scripts

- `install-codex-macos.sh`
  - For macOS.
  - Installs Codex CLI with `npm`.
  - Can optionally trigger Codex App installation.

- `install-codex-windows.ps1`
  - For Windows environments that can use `winget` and Microsoft Store.
  - Installs Node.js if needed, then installs Codex CLI with `npm`.
  - Can optionally install Codex App from Microsoft Store.

- `install-codex-windows-offline.ps1`
  - For Windows environments blocked by Intune, policy, `winget`, or Microsoft Store restrictions.
  - Installs Codex CLI from a standalone Windows executable.
  - Supports a built-in default download URL and local executable input.

## Required Information

Before running any script, prepare these values:

- `AzureBaseUrl`
  - Example: `https://<your-resource>.cognitiveservices.azure.com/openai/v1`
- `AzureModel`
  - Example: `gpt-5.4`
- `AzureApiKey`
  - Your Azure API key for the target model deployment

## Which Script Should I Use?

- Use `install-codex-macos.sh` on macOS.
- Use `install-codex-windows.ps1` on Windows when `winget` works and Microsoft Store access is allowed.
- Use `install-codex-windows-offline.ps1` on Windows when Store access is blocked, `winget` is unavailable, or you want a standalone CLI deployment.

## macOS One-Click Install

### Recommended Command

```bash
cd /Users/ericwang/codex-deploy

chmod +x ./install-codex-macos.sh

./install-codex-macos.sh \
  --azure-base-url "https://<your-resource>.cognitiveservices.azure.com/openai/v1" \
  --azure-model "gpt-5.4" \
  --azure-api-key "<your-azure-api-key>" \
  --codex-provider-name "azure-gpt54" \
  --codex-cli-version "latest" \
  --install-codex-app "true"
```

### Supported Parameters

- `--azure-base-url`
- `--azure-model`
- `--azure-api-key`
- `--codex-provider-name`
  - Default: `azure-gpt54`
- `--codex-cli-version`
  - Default: `latest`
- `--install-codex-app`
  - `true` or `false`
  - Default: `true`

### Alternative Environment Variable Style

```bash
cd /Users/ericwang/codex-deploy

AZURE_BASE_URL="https://<your-resource>.cognitiveservices.azure.com/openai/v1" \
AZURE_MODEL="gpt-5.4" \
AZURE_API_KEY="<your-azure-api-key>" \
./install-codex-macos.sh
```

### What The Script Does

- Installs Codex CLI with `npm`
- Writes config to `~/.codex/config.toml`
- Persists `AZURE_API_KEY` for future shell sessions
- Sets `AZURE_API_KEY` for the current login session
- Optionally triggers Codex App installation

### Validation

```bash
codex --version
codex -p default
```

## Windows Online Install

Use this script only when the machine can access `winget` and Microsoft Store.

### Recommended Command

```powershell
Set-Location "C:\path\to\codex-deploy"

powershell -ExecutionPolicy Bypass -File .\install-codex-windows.ps1 `
  -AzureBaseUrl "https://<your-resource>.cognitiveservices.azure.com/openai/v1" `
  -AzureModel "gpt-5.4" `
  -AzureApiKey "<your-azure-api-key>" `
  -CodexProviderName "azure-gpt54" `
  -CodexCliVersion "latest" `
  -InstallCodexApp $true
```

### Supported Parameters

- `-AzureBaseUrl`
- `-AzureModel`
- `-AzureApiKey`
- `-CodexProviderName`
  - Default: `azure-gpt54`
- `-CodexCliVersion`
  - Default: `latest`
- `-InstallCodexApp`
  - Default: `$true`

### What The Script Does

- Installs Node.js LTS with `winget` if `npm` is missing
- Installs Codex CLI with `npm install -g`
- Writes config to `%USERPROFILE%\.codex\config.toml`
- Persists `AZURE_API_KEY` to the current user environment and PowerShell profile
- Optionally installs Codex App from Microsoft Store

### Validation

```powershell
codex --version
codex -p default
```

### When Not To Use This Script

Do not use `install-codex-windows.ps1` in these cases:

- `winget` is blocked or unavailable
- Microsoft Store is disabled by Intune or enterprise policy
- Internet access is restricted for package installation

In those cases, use `install-codex-windows-offline.ps1` instead.

## Windows Offline Install

Use this script when the machine cannot rely on `winget` or Microsoft Store.

### Default One-Click Command

This version already contains a built-in fallback download URL for Codex CLI `rust-v0.118.0`.

```powershell
Set-Location "C:\path\to\codex-deploy"

powershell -ExecutionPolicy Bypass -File .\install-codex-windows-offline.ps1 `
  -AzureBaseUrl "https://<your-resource>.cognitiveservices.azure.com/openai/v1" `
  -AzureModel "gpt-5.4" `
  -AzureApiKey "<your-azure-api-key>"
```

### Install To A Custom Directory

```powershell
Set-Location "C:\path\to\codex-deploy"

powershell -ExecutionPolicy Bypass -File .\install-codex-windows-offline.ps1 `
  -AzureBaseUrl "https://<your-resource>.cognitiveservices.azure.com/openai/v1" `
  -AzureModel "gpt-5.4" `
  -AzureApiKey "<your-azure-api-key>" `
  -InstallDir "$env:USERPROFILE\Desktop\AI-Tools"
```

### Use A Local EXE Instead Of Auto-Download

```powershell
Set-Location "C:\path\to\codex-deploy"

powershell -ExecutionPolicy Bypass -File .\install-codex-windows-offline.ps1 `
  -CodexBinaryPath ".\codex-x86_64-pc-windows-msvc.exe" `
  -AzureBaseUrl "https://<your-resource>.cognitiveservices.azure.com/openai/v1" `
  -AzureModel "gpt-5.4" `
  -AzureApiKey "<your-azure-api-key>"
```

### Upgrade To A Newer Standalone Version

```powershell
Set-Location "C:\path\to\codex-deploy"

powershell -ExecutionPolicy Bypass -File .\install-codex-windows-offline.ps1 `
  -CodexBinaryUrl "https://github.com/openai/codex/releases/download/rust-vX.Y.Z/codex-x86_64-pc-windows-msvc.exe" `
  -AzureBaseUrl "https://<your-resource>.cognitiveservices.azure.com/openai/v1" `
  -AzureModel "gpt-5.4" `
  -AzureApiKey "<your-azure-api-key>"
```

### Supported Parameters

- `-CodexBinaryPath`
  - Optional local path to a standalone Windows executable
- `-CodexBinaryUrl`
  - Default: built-in `rust-v0.118.0` download URL
- `-AzureBaseUrl`
- `-AzureModel`
- `-AzureApiKey`
- `-InstallDir`
  - Optional custom install directory
- `-DownloadDir`
  - Optional custom download cache directory
- `-CodexProviderName`
  - Default: `azure-gpt54`
- `-ProfileName`
  - Default: `default`
- `-WindowsSandbox`
  - Default: `unelevated`
- `-ForceOverwriteConfig`
  - Overwrites an existing `config.toml` after creating a backup

### What The Script Does

- Downloads the standalone Codex CLI executable if no local binary is supplied
- Copies the executable as `codex.exe`
- Adds the install directory to the current user's `Path`
- Writes Azure configuration for Codex
- Persists `AZURE_API_KEY` to the current user environment
- Prints validation commands and upgrade guidance

### Validation

```powershell
codex --version
codex
```

If you used a non-default profile:

```powershell
codex --version
codex -p <profile-name>
```

## Configuration Files And Persistence

### macOS

- Config file: `~/.codex/config.toml`
- Persisted key locations:
  - `~/.zprofile`
  - `~/.bash_profile`
  - login session via `launchctl`

### Windows Online

- Config file: `%USERPROFILE%\.codex\config.toml`
- Persisted key locations:
  - user environment variable `AZURE_API_KEY`
  - PowerShell profile

### Windows Offline

- Config file: `%USERPROFILE%\.codex\config.toml`
- Persisted key location:
  - user environment variable `AZURE_API_KEY`
- If an existing config already exists:
  - the script preserves the current config by default
  - a generated file is written for manual merge
  - use `-ForceOverwriteConfig` to overwrite after backup

## After Reboot

You do not need to re-enter the API key after reboot when installation finishes successfully.

Quick checks:

```bash
echo "$AZURE_API_KEY"
```

```powershell
echo $env:AZURE_API_KEY
```

## Troubleshooting

### macOS

- If `npm` is missing:
  - install Homebrew first, or install Node.js manually
- If `codex` is still not found:
  - open a new terminal window and rerun `codex --version`

### Windows Online

- If running the `.ps1` script is blocked by execution policy:
  - run the following command first, then retry:
  ```powershell
  Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
  ```
- If `winget` is unavailable:
  - switch to `install-codex-windows-offline.ps1`
- If Microsoft Store installation fails:
  - continue using Codex CLI only, or ask IT to distribute the app through the approved enterprise software channel

### Windows Offline

- If running the `.ps1` script is blocked by execution policy:
  - run the following command first, then retry:
  ```powershell
  Set-ExecutionPolicy RemoteSigned -Scope CurrentUser
  ```

- If download is blocked:
  - manually download the standalone executable on an allowed machine
  - copy it to the target machine
  - rerun the script with `-CodexBinaryPath`
- If native sandbox fails:

```powershell
codex --sandbox danger-full-access -a never
```

## Recommended Rollout Pattern

- macOS users:
  - use `install-codex-macos.sh`
- Standard Windows users with Store and `winget` access:
  - use `install-codex-windows.ps1`
- Restricted Windows users under Intune or enterprise policy:
  - use `install-codex-windows-offline.ps1`
