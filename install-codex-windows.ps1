[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$AzureBaseUrl,

    [Parameter(Mandatory = $true)]
    [string]$AzureModel,

    [Parameter(Mandatory = $true)]
    [string]$AzureApiKey,

    [string]$CodexProviderName = "azure-gpt54",
    [string]$CodexCliVersion = "latest",
    [bool]$InstallCodexApp = $true
)

$ErrorActionPreference = "Stop"

function Require-Command {
    param([Parameter(Mandatory = $true)][string]$Name)

    if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
        throw "Required command not found: $Name"
    }
}

function Install-NodeIfMissing {
    if (Get-Command npm -ErrorAction SilentlyContinue) {
        return
    }

    Require-Command -Name winget
    Write-Host "npm not found. Installing Node.js LTS via winget source..."
    winget install OpenJS.NodeJS.LTS --source winget --accept-package-agreements --accept-source-agreements --silent
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" + [System.Environment]::GetEnvironmentVariable("Path", "User")

    $nodeDir = Join-Path ${env:ProgramFiles} "nodejs"
    if ((Test-Path $nodeDir) -and ($env:Path -notlike "*$nodeDir*")) {
        $env:Path = $nodeDir + ";" + $env:Path
    }

    if (-not (Get-Command npm -ErrorAction SilentlyContinue)) {
        $npmCmd = Join-Path $nodeDir "npm.cmd"
        if (Test-Path $npmCmd) {
            Set-Alias -Name npm -Value $npmCmd -Scope Script
        }
    }

    Require-Command -Name npm
}

function Install-CodexCli {
    Write-Host "Installing Codex CLI..."
    if ($CodexCliVersion -eq "latest") {
        npm install -g "@openai/codex"
    }
    else {
        npm install -g "@openai/codex@$CodexCliVersion"
    }
}

function Write-CodexConfig {
    $configDir = Join-Path $HOME ".codex"
    $configFile = Join-Path $configDir "config.toml"

    New-Item -ItemType Directory -Path $configDir -Force | Out-Null

    $content = @"
model = "$AzureModel"
model_provider = "$CodexProviderName"
model_reasoning_effort = "medium"

[model_providers.$CodexProviderName]
name = "Azure Foundry"
base_url = "$AzureBaseUrl"
env_key = "AZURE_API_KEY"
wire_api = "responses"

[profiles.default]
model = "$AzureModel"
model_provider = "$CodexProviderName"
model_reasoning_effort = "medium"

[features]
multi_agent = true
"@

    Set-Content -Path $configFile -Value $content -Encoding utf8
    return $configFile
}

function Persist-AzureApiKey {
    [System.Environment]::SetEnvironmentVariable("AZURE_API_KEY", $AzureApiKey, "User")
    $env:AZURE_API_KEY = $AzureApiKey

    $profilePath = $PROFILE.CurrentUserAllHosts
    $profileDir = Split-Path -Parent $profilePath
    if (-not (Test-Path $profileDir)) {
        New-Item -ItemType Directory -Path $profileDir -Force | Out-Null
    }

    $begin = "# >>> codex-azure managed >>>"
    $end = "# <<< codex-azure managed <<<"
    $managedBlock = $begin + "`r`n" + '$env:AZURE_API_KEY = "' + $AzureApiKey + '"' + "`r`n" + $end

    if (Test-Path $profilePath) {
        $existing = Get-Content -Path $profilePath -Raw
        $pattern = "(?ms)^# >>> codex-azure managed >>>.*?# <<< codex-azure managed <<<\r?\n?"
        $updated = [System.Text.RegularExpressions.Regex]::Replace($existing, $pattern, "")
        $updated = ($updated.TrimEnd() + "`r`n`r`n" + $managedBlock + "`r`n")
        Set-Content -Path $profilePath -Value $updated -Encoding utf8
    }
    else {
        Set-Content -Path $profilePath -Value ($managedBlock + "`r`n") -Encoding utf8
    }
}

function Install-CodexApp {
    if (-not $InstallCodexApp) {
        return
    }

    Require-Command -Name winget
    Write-Host "Installing Codex App from Microsoft Store..."
    try {
        winget install Codex -s msstore --accept-package-agreements --accept-source-agreements --silent
    }
    catch {
        Write-Warning "Microsoft Store source is unavailable on this machine. Install Codex App manually or rerun later after Store connectivity is fixed."
    }
}

Install-NodeIfMissing
Install-CodexCli
$configFile = Write-CodexConfig
Persist-AzureApiKey
Install-CodexApp

Write-Host ""
Write-Host "Windows deployment finished."
Write-Host "Config file: $configFile"
Write-Host "Provider:    $CodexProviderName"
Write-Host "Model:       $AzureModel"
Write-Host ""
Write-Host "Validation commands:"
Write-Host "  codex --version"
Write-Host "  codex -p default"
