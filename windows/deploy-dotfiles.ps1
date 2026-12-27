#Requires -Version 7.0
<#
.SYNOPSIS
    Links Windows-only dynamic paths that `mise dotfiles apply` cannot express
    statically: $PROFILE.CurrentUserAllHosts and Windows Terminal's Store
    package settings.json. Everything else is deployed by `[dotfiles]` in
    mise.toml (with `dotfiles.windows_symlinks = true`).

.DESCRIPTION
    Every link created here stays on the Windows side of the WSL boundary. The
    distro keeps its own clone and applies the `[dotfiles]` table; git is what
    keeps the two in sync.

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

$WindowsDir = $PSScriptRoot
$script:Problems = 0

if ($ScratchHome) {
    $homeDir = $ScratchHome
    $profilePath = Join-Path $homeDir 'Documents\PowerShell\profile.ps1'
    $localAppData = Join-Path $homeDir 'AppData\Local'
}
else {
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

function Get-WindowsTerminalSettingsPath {
    # The package name ends in a publisher hash. The pattern skips WindowsTerminalPreview.
    $packages = Get-ChildItem -Path "$localAppData\Packages" -Directory -ErrorAction SilentlyContinue |
        Where-Object { $_.Name -like 'Microsoft.WindowsTerminal_*' } |
        Sort-Object Name
    if (-not $packages) { return $null }
    return Join-Path $packages[0].FullName 'LocalState\settings.json'
}

Write-Host "Deploying dynamic Windows dotfiles from $WindowsDir..."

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

$terminalSettings = Get-WindowsTerminalSettingsPath
if ($terminalSettings) {
    New-Link -Source (Join-Path $WindowsDir 'windows-terminal\settings.json') -Target $terminalSettings
}
else {
    Write-Step 'Windows Terminal not installed, skipping its settings'
}

if ($script:Problems -gt 0) {
    Write-Error "$script:Problems problem(s) -- see warnings above."
    exit 1
}

Write-Host 'Dynamic Windows dotfiles deployed.'
