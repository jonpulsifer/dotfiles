#Requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$deploy = Join-Path $PSScriptRoot 'deploy-dotfiles.ps1'
$repo = Split-Path -Parent $PSScriptRoot
$scratch = Join-Path ([IO.Path]::GetTempPath()) ([IO.Path]::GetRandomFileName())
$settings = Join-Path $scratch '.claude\settings.json'

function Invoke-MiseDotfiles {
    param([string[]] $Arguments)
    $overrides = @{
        HOME                      = $scratch
        USERPROFILE               = $scratch
        MISE_TILDE_HOME           = $scratch
        XDG_CONFIG_HOME           = Join-Path $scratch '.config'
        XDG_STATE_HOME            = Join-Path $scratch '.local\state'
        XDG_DATA_HOME             = Join-Path $scratch '.local\share'
        XDG_CACHE_HOME            = Join-Path $scratch '.cache'
        MISE_TRUSTED_CONFIG_PATHS = "$repo$([IO.Path]::PathSeparator)$scratch"
        MISE_CEILING_PATHS        = Split-Path -Parent $repo
        MISE_OFFLINE              = '1'
        MISE_ENV                  = $null
        MISE_CONFIG_DIR           = $null
        MISE_DATA_DIR             = $null
        MISE_STATE_DIR            = $null
        MISE_CACHE_DIR            = $null
        MISE_GLOBAL_CONFIG_FILE   = $null
    }
    $prev = @{}
    try {
        foreach ($entry in $overrides.GetEnumerator()) {
            $prev[$entry.Key] = [Environment]::GetEnvironmentVariable($entry.Key, 'Process')
            [Environment]::SetEnvironmentVariable($entry.Key, $entry.Value, 'Process')
        }
        & mise -C $repo dotfiles @Arguments
        if ($LASTEXITCODE -ne 0) {
            throw "mise dotfiles $($Arguments -join ' ') failed with exit $LASTEXITCODE"
        }
    }
    finally {
        foreach ($entry in $prev.GetEnumerator()) {
            [Environment]::SetEnvironmentVariable($entry.Key, $entry.Value, 'Process')
        }
    }
}

try {
    & $deploy -ScratchHome $scratch -DryRun
    Invoke-MiseDotfiles @('apply', '--dry-run')
    if (Test-Path -LiteralPath (Join-Path $scratch '.gitconfig')) {
        throw 'Dry run wrote ~/.gitconfig to the scratch home'
    }

    & $deploy -ScratchHome $scratch
    Invoke-MiseDotfiles @('apply', '--yes')
    Invoke-MiseDotfiles @('status', '--missing')

    foreach ($check in @(
            @{ Target = 'Documents\PowerShell\profile.ps1'; Source = 'windows\profile.ps1' }
            @{ Target = '.gitconfig'; Source = 'windows\gitconfig' }
            @{ Target = '.config\powershell\profile.d\00-mise.ps1'; Source = 'windows\profile.d\00-mise.ps1' }
            @{ Target = '.config\mise\config.toml'; Source = 'mise\global.toml' }
            @{ Target = '.agents\AGENTS.md'; Source = '.agents\AGENTS.md' }
            @{ Target = '.gemini\config\skills\planner\SKILL.md'; Source = 'skills\planner\SKILL.md' }
        )) {
        $item = Get-Item -LiteralPath (Join-Path $scratch $check.Target) -Force
        $expected = (Resolve-Path -LiteralPath (Join-Path $repo $check.Source)).Path
        if ($item.LinkType -ne 'SymbolicLink' -or $item.ResolveLinkTarget($true).FullName -ne $expected) {
            throw "Expected symlink $($check.Target) -> $expected"
        }
    }

    foreach ($unixOnly in @('.zshenv', '.vimrc', '.ssh\config', '.config\git\config.macos', '.config\git\config.linux')) {
        if (Test-Path -LiteralPath (Join-Path $scratch $unixOnly)) {
            throw "Unix-only file $unixOnly was deployed on Windows"
        }
    }

    $seeded = Get-Content -LiteralPath $settings -Raw | ConvertFrom-Json
    if ($seeded.theme -ne 'dark' -or -not $seeded.autoMode) {
        throw 'Expected Claude settings seed and autoMode merge'
    }

    Set-Content -LiteralPath $settings -Value '{"localOnly":true,"theme":"light"}' -NoNewline
    Invoke-MiseDotfiles @('apply', '--yes')
    $preserved = Get-Content -LiteralPath $settings -Raw | ConvertFrom-Json
    if (-not $preserved.localOnly -or $preserved.theme -ne 'light' -or -not $preserved.autoMode) {
        throw 'Rerun overwrote local Claude settings or dropped autoMode'
    }
}
finally {
    if (Test-Path -LiteralPath $scratch) {
        Remove-Item -LiteralPath $scratch -Recurse -Force
    }
}
