#Requires -Version 7.0
<#
.SYNOPSIS
    Symlinks the Windows dotfiles into place. The Windows half of the
    [dotfiles] table in mise.toml, which `mise dotfiles apply` deploys elsewhere.

.DESCRIPTION
    Every link created here stays on the Windows side of the WSL boundary. The
    distro keeps its own clone and applies the [dotfiles] table; git is what
    keeps the two in sync. Symlinking across \\wsl.localhost would mean the
    profile could not load until the VM woke up, so we do not do it.

    Safe to run repeatedly: an existing link pointing at the right place is left
    alone, and a real file in the way is moved aside before it is replaced.

.PARAMETER DryRun
    Resolve and report every link without touching the filesystem. Exits
    non-zero if any source is missing.

.PARAMETER ScratchHome
    Redirect all destinations to a scratch home for deployment tests.

#>
[CmdletBinding()]
param(
    [switch] $DryRun,
    [string] $ScratchHome
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$DotfilesDir = Split-Path -Parent $PSScriptRoot
$WindowsDir = $PSScriptRoot
$script:Problems = 0

if ($ScratchHome) {
    $homeDir = $ScratchHome
    $profilePath = Join-Path $homeDir 'Documents\PowerShell\profile.ps1'
    $localAppData = Join-Path $homeDir 'AppData\Local'
}
else {
    $homeDir = $HOME
    $profilePath = $PROFILE.CurrentUserAllHosts
    $localAppData = $env:LOCALAPPDATA
}

function Write-Step { param([string] $Message) Write-Host "  $Message" }
function Write-Problem {
    param([string] $Message)
    $script:Problems++
    Write-Warning $Message
}

function Test-DeveloperMode {
    $key = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock'
    $value = Get-ItemProperty -Path $key -Name AllowDevelopmentWithoutDevLicense -ErrorAction SilentlyContinue
    return $null -ne $value -and $value.AllowDevelopmentWithoutDevLicense -eq 1
}

function Test-Elevated {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    return ([Security.Principal.WindowsPrincipal]$identity).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}

# -DryRun stands in for ShouldProcess across the whole run and sets the exit code.
function New-Link {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '')]
    param(
        [Parameter(Mandatory)] [string] $Source,
        [Parameter(Mandatory)] [string] $Target
    )

    if (-not (Test-Path -LiteralPath $Source)) {
        Write-Problem "source missing, skipping: $Source"
        return
    }

    $existing = Get-Item -LiteralPath $Target -Force -ErrorAction SilentlyContinue
    if ($existing -and $existing.LinkType -eq 'SymbolicLink') {
        # $true follows the link chain to its final target.
        $current = $existing.ResolveLinkTarget($true)
        if ($current -and $current.FullName -eq (Resolve-Path -LiteralPath $Source).Path) {
            Write-Step "ok       $Target"
            return
        }
    }

    if ($DryRun) {
        Write-Step "would link $Target -> $Source"
        return
    }

    $parent = Split-Path -Parent $Target
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }

    # Back up a real file in the way. Windows Terminal can rewrite its own
    # settings.json on update.
    if ($existing) {
        if ($existing.LinkType -eq 'SymbolicLink') {
            $existing.Delete()
        }
        else {
            $backup = "$Target.bak-$(Get-Date -Format yyyyMMddHHmmss)"
            Move-Item -LiteralPath $Target -Destination $backup -Force
            Write-Step "backed up existing file to $backup"
        }
    }

    New-Item -ItemType SymbolicLink -Path $Target -Target $Source -Force | Out-Null
    Write-Step "linked   $Target -> $Source"
}

function Initialize-ClaudeSettings {
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '')]
    param()

    $source = Join-Path $DotfilesDir '.claude\settings.json'
    $target = Join-Path $homeDir '.claude\settings.json'
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
        Write-Problem "seed missing: $source"
        return
    }

    # Detach only the link created by older deploys. Preserve user files and unrelated links.
    $existing = Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue
    if ($existing -and ($existing.LinkType -ne 'SymbolicLink' -or
            $existing.ResolveLinkTarget($false).FullName -ne $source)) {
        Write-Step "keeping  $target"
        return
    }
    if ($DryRun) {
        Write-Step "would seed $target"
        return
    }
    if ($existing) { $existing.Delete() }
    [IO.File]::Copy($source, $target)
    Write-Step "seeded   $target"
}

function Get-WindowsTerminalSettingsPath {
    # The package name ends in a publisher hash. The pattern skips WindowsTerminalPreview.
    $packages = Get-ChildItem -Path "$localAppData\Packages" -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like 'Microsoft.WindowsTerminal_*' } |
        Sort-Object Name
    if (-not $packages) { return $null }
    return Join-Path $packages[0].FullName 'LocalState\settings.json'
}

Write-Host "Deploying Windows dotfiles from $DotfilesDir..."

if (-not $DryRun -and ($IsWindows -or -not $ScratchHome)) {
    if (-not (Test-DeveloperMode) -and -not (Test-Elevated)) {
        throw @'
Developer Mode is off and this shell is not elevated, so creating symlinks will
fail. Run `winget configure --file windows/configuration.winget` first -- its
DeveloperMode resource is there precisely so this deploy does not need admin.
'@
    }
}

New-Link -Source (Join-Path $WindowsDir 'profile.ps1') -Target $profilePath
New-Link -Source (Join-Path $WindowsDir 'profile.d') -Target "$homeDir\.config\powershell\profile.d"

# windows/gitconfig includes the shared ~/.config/git/config and overrides the
# Windows differences.
New-Link -Source (Join-Path $DotfilesDir '.config\git') -Target "$homeDir\.config\git"
New-Link -Source (Join-Path $WindowsDir 'gitconfig') -Target "$homeDir\.gitconfig"

New-Link -Source (Join-Path $DotfilesDir 'mise\global.toml') -Target "$homeDir\.config\mise\config.toml"
New-Link -Source (Join-Path $DotfilesDir 'mise\global.work.toml') -Target "$homeDir\.config\mise\config.work.toml"

# .ssh/config is not linked: Win32-OpenSSH does not understand its ControlMaster
# and Match exec settings.

$terminalSettings = Get-WindowsTerminalSettingsPath
if ($terminalSettings) {
    New-Link -Source (Join-Path $WindowsDir 'windows-terminal\settings.json') -Target $terminalSettings
}
else {
    Write-Step 'Windows Terminal not installed, skipping its settings'
}

$agentInstructions = Join-Path $DotfilesDir '.agents\AGENTS.md'
foreach ($target in @(
        "$homeDir\.agents\AGENTS.md"
        "$homeDir\.claude\CLAUDE.md"
        "$homeDir\.codex\AGENTS.md"
        "$homeDir\.gemini\GEMINI.md"
    )) {
    New-Link -Source $agentInstructions -Target $target
}

$skills = Join-Path $DotfilesDir 'skills'
foreach ($target in @("$homeDir\.agents\skills", "$homeDir\.claude\skills")) {
    New-Link -Source $skills -Target $target
}

Initialize-ClaudeSettings

if ($script:Problems -gt 0) {
    Write-Error "$script:Problems problem(s) -- see warnings above."
    exit 1
}

Write-Host 'Windows dotfiles deployed.'
