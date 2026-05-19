[CmdletBinding()]
param(
    [string]$CodexBinaryPath,

    [string]$CodexBinaryUrl = "https://github.com/openai/codex/releases/download/rust-v0.118.0/codex-x86_64-pc-windows-msvc.exe",

    [Parameter(Mandatory = $true)]
    [string]$AzureBaseUrl,

    [Parameter(Mandatory = $true)]
    [string]$AzureModel,

    [Parameter(Mandatory = $true)]
    [string]$AzureApiKey,

    [string]$InstallDir,
    [string]$DownloadDir,
    [string]$CodexProviderName = "azure-gpt54",
    [string]$ProfileName = "default",
    [ValidateSet("inherit", "read-only", "workspace-write", "danger-full-access", "unelevated")]
    [string]$WindowsSandbox = "unelevated",
    [switch]$ForceOverwriteConfig
)

$ErrorActionPreference = "Stop"

function Ensure-Directory {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -ItemType Directory -Path $Path -Force | Out-Null
    }
}

function Resolve-InstallDir {
    param([string]$PreferredPath)

    if (-not [string]::IsNullOrWhiteSpace($PreferredPath)) {
        return $PreferredPath
    }

    if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
        return (Join-Path $env:LOCALAPPDATA "Programs\Codex")
    }

    return (Join-Path $HOME "AppData\Local\Programs\Codex")
}

function Resolve-DownloadDir {
    param([string]$PreferredPath)

    if (-not [string]::IsNullOrWhiteSpace($PreferredPath)) {
        return $PreferredPath
    }

    if (-not [string]::IsNullOrWhiteSpace($env:TEMP)) {
        return (Join-Path $env:TEMP "codex-offline")
    }

    return (Join-Path $HOME "AppData\Local\Temp\codex-offline")
}

function Test-PathEntryExists {
    param(
        [Parameter(Mandatory = $true)][string]$PathValue,
        [Parameter(Mandatory = $true)][string]$Entry
    )

    $comparison = [System.StringComparison]::OrdinalIgnoreCase
    foreach ($item in ($PathValue -split ";")) {
        $trimmed = $item.Trim()
        if (-not [string]::IsNullOrWhiteSpace($trimmed) -and
            [string]::Equals($trimmed.TrimEnd([char]'\'), $Entry.TrimEnd([char]'\'), $comparison)) {
            return $true
        }
    }

    return $false
}

function Resolve-CodexBinarySource {
    param(
        [string]$SourcePath,
        [string]$SourceUrl,
        [string]$TargetDownloadDir
    )

    if (-not [string]::IsNullOrWhiteSpace($SourcePath)) {
        return $SourcePath
    }

    if ([string]::IsNullOrWhiteSpace($SourceUrl)) {
        throw "Either CodexBinaryPath or CodexBinaryUrl must be provided."
    }

    Ensure-Directory -Path $TargetDownloadDir
    $downloadedPath = Join-Path $TargetDownloadDir "codex-x86_64-pc-windows-msvc.exe"

    try {
        Invoke-WebRequest -Uri $SourceUrl -OutFile $downloadedPath
    }
    catch {
        throw "Failed to download Codex CLI from $SourceUrl. Download the exe manually and rerun with -CodexBinaryPath. Original error: $($_.Exception.Message)"
    }

    return $downloadedPath
}

function Add-InstallDirToUserPath {
    param([Parameter(Mandatory = $true)][string]$TargetDir)

    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    if ([string]::IsNullOrWhiteSpace($userPath)) {
        $userPath = $TargetDir
    }
    elseif (-not (Test-PathEntryExists -PathValue $userPath -Entry $TargetDir)) {
        $userPath = $userPath.TrimEnd(";") + ";" + $TargetDir
    }

    [Environment]::SetEnvironmentVariable("Path", $userPath, "User")

    $machinePath = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $sessionPath = @($machinePath, $userPath) -join ";"
    if (-not (Test-PathEntryExists -PathValue $sessionPath -Entry $TargetDir)) {
        $sessionPath = $sessionPath.TrimEnd(";") + ";" + $TargetDir
    }
    $env:Path = $sessionPath
}

function Install-CodexBinary {
    param(
        [Parameter(Mandatory = $true)][string]$SourcePath,
        [Parameter(Mandatory = $true)][string]$TargetDir
    )

    if (-not (Test-Path -LiteralPath $SourcePath -PathType Leaf)) {
        throw "Codex binary not found: $SourcePath"
    }

    $extension = [System.IO.Path]::GetExtension($SourcePath)
    if ($extension -and $extension -ne ".exe") {
        throw "Codex binary must be a Windows .exe file: $SourcePath"
    }

    Ensure-Directory -Path $TargetDir

    $targetExe = Join-Path $TargetDir "codex.exe"

    try {
        Copy-Item -LiteralPath $SourcePath -Destination $targetExe -Force
    }
    catch {
        throw "Failed to copy codex.exe to $TargetDir. Choose a user-writable InstallDir or rerun with the required permissions. Original error: $($_.Exception.Message)"
    }

    return $targetExe
}

function Get-CodexConfigContent {
    @"
model = "$AzureModel"
model_provider = "$CodexProviderName"
model_reasoning_effort = "medium"

[model_providers.$CodexProviderName]
name = "Azure Foundry $AzureModel"
base_url = "$AzureBaseUrl"
env_key = "AZURE_API_KEY"
wire_api = "responses"

[profiles.$ProfileName]
model = "$AzureModel"
model_provider = "$CodexProviderName"
model_reasoning_effort = "medium"

[windows]
sandbox = "$WindowsSandbox"

[features]
multi_agent = true
"@
}

function Write-CodexConfig {
    param([switch]$AllowOverwrite)

    $configDir = Join-Path $HOME ".codex"
    $configFile = Join-Path $configDir "config.toml"
    $generatedFile = Join-Path $configDir "config.offline-generated.toml"
    $content = Get-CodexConfigContent

    Ensure-Directory -Path $configDir

    if ((Test-Path -LiteralPath $configFile) -and -not $AllowOverwrite) {
        Set-Content -Path $generatedFile -Value $content -Encoding utf8

        return [pscustomobject]@{
            ConfigFile     = $configFile
            GeneratedFile  = $generatedFile
            Overwritten    = $false
            BackupFile     = $null
        }
    }

    $backupFile = $null
    if (Test-Path -LiteralPath $configFile) {
        $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
        $backupFile = "$configFile.bak.$timestamp"
        Copy-Item -LiteralPath $configFile -Destination $backupFile -Force
    }

    Set-Content -Path $configFile -Value $content -Encoding utf8

    return [pscustomobject]@{
        ConfigFile     = $configFile
        GeneratedFile  = $null
        Overwritten    = $true
        BackupFile     = $backupFile
    }
}

function Persist-AzureApiKey {
    [Environment]::SetEnvironmentVariable("AZURE_API_KEY", $AzureApiKey, "User")
    $env:AZURE_API_KEY = $AzureApiKey
}

$resolvedInstallDir = Resolve-InstallDir -PreferredPath $InstallDir
$resolvedDownloadDir = Resolve-DownloadDir -PreferredPath $DownloadDir
$resolvedBinaryPath = Resolve-CodexBinarySource -SourcePath $CodexBinaryPath -SourceUrl $CodexBinaryUrl -TargetDownloadDir $resolvedDownloadDir
$installedExe = Install-CodexBinary -SourcePath $resolvedBinaryPath -TargetDir $resolvedInstallDir
Add-InstallDirToUserPath -TargetDir $resolvedInstallDir
$configResult = Write-CodexConfig -AllowOverwrite:$ForceOverwriteConfig
Persist-AzureApiKey

Write-Host ""
Write-Host "Offline Codex CLI deployment finished."
Write-Host "Binary:      $installedExe"
Write-Host "Install dir: $resolvedInstallDir"
Write-Host "Binary src:  $resolvedBinaryPath"
Write-Host "Provider:    $CodexProviderName"
Write-Host "Profile:     $ProfileName"
Write-Host "Model:       $AzureModel"
Write-Host "Sandbox:     $WindowsSandbox"
Write-Host "AZURE_API_KEY has been stored in the current process and the current user's environment variables."

if ($configResult.Overwritten) {
    Write-Host "Config file: $($configResult.ConfigFile)"
    if ($configResult.BackupFile) {
        Write-Warning "Existing Codex config was backed up to: $($configResult.BackupFile)"
    }
}
else {
    Write-Warning "Existing Codex config was preserved. Review and merge the generated config snippet before using Codex:"
    Write-Host "Config file:        $($configResult.ConfigFile)"
    Write-Host "Generated snippet:  $($configResult.GeneratedFile)"
}

Write-Host ""
if ($configResult.Overwritten) {
    Write-Host "Recommended validation commands in a new PowerShell window:"
    if ($ProfileName -eq "default") {
        Write-Host "  codex --version"
        Write-Host "  codex"
    }
    else {
        Write-Host "  codex --version"
        Write-Host "  codex -p $ProfileName"
    }
}
else {
    Write-Host "Merge the generated config snippet first, then validate in a new PowerShell window:"
    if ($ProfileName -eq "default") {
        Write-Host "  codex --version"
        Write-Host "  codex"
    }
    else {
        Write-Host "  codex --version"
        Write-Host "  codex -p $ProfileName"
    }
}
Write-Host ""
Write-Host "Offline CLI source:"
if ([string]::IsNullOrWhiteSpace($CodexBinaryPath)) {
    Write-Host "  Downloaded automatically from:"
    Write-Host "  $CodexBinaryUrl"
}
else {
    Write-Host "  Used local file provided via -CodexBinaryPath"
}
Write-Host "  To upgrade later, rerun this script with a newer -CodexBinaryUrl or a newer local exe."
Write-Host ""
Write-Host "Codex App note:"
Write-Host "  This offline script installs the Codex CLI only."
Write-Host "  If Microsoft Store or winget is blocked by Intune or policy, keep using the CLI."
Write-Host "  If you need the desktop app, ask your endpoint admin to distribute the Microsoft Store package"
Write-Host "  through your organization's approved software deployment channel."
Write-Host ""
Write-Host "If native Windows sandbox still fails, try:"
Write-Host "  codex --sandbox danger-full-access -a never"
