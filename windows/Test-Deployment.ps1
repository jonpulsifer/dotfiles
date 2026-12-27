#Requires -Version 7.0
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$deploy = Join-Path $PSScriptRoot 'deploy-dotfiles.ps1'
$repo = Split-Path -Parent $PSScriptRoot
$seed = Join-Path $repo '.claude\settings.json'
$scratch = Join-Path ([IO.Path]::GetTempPath()) ([IO.Path]::GetRandomFileName())
$settings = Join-Path $scratch '.claude\settings.json'

function Test-SeedCopy {
    $file = Get-Item -LiteralPath $settings -Force
    if ($file.LinkType -or (Get-FileHash -LiteralPath $settings).Hash -ne (Get-FileHash -LiteralPath $seed).Hash) {
        throw 'Expected an independent copy of the Claude settings seed'
    }
}

try {
    & $deploy -ScratchHome $scratch -DryRun
    if (Test-Path -LiteralPath $scratch) { throw 'Dry run wrote to the scratch home' }

    & $deploy -ScratchHome $scratch
    Test-SeedCopy
    $overlay = Get-Item -LiteralPath (Join-Path $scratch '.config\mise\config.work.toml') -Force
    if ($overlay.ResolveLinkTarget($true).FullName -ne (Join-Path $repo 'mise\global.work.toml')) {
        throw 'Missing work overlay'
    }

    Set-Content -LiteralPath $settings -Value '{"local":true}' -NoNewline
    & $deploy -ScratchHome $scratch
    if ((Get-Content -LiteralPath $settings -Raw) -ne '{"local":true}') {
        throw 'Rerun overwrote local settings'
    }

    Remove-Item -LiteralPath $settings
    New-Item -ItemType SymbolicLink -Path $settings -Target $seed | Out-Null
    & $deploy -ScratchHome $scratch
    Test-SeedCopy

    Remove-Item -LiteralPath $settings
    $userLink = Join-Path $scratch 'user-settings.json'
    New-Item -ItemType SymbolicLink -Path $userLink -Target $seed | Out-Null
    New-Item -ItemType SymbolicLink -Path $settings -Target $userLink | Out-Null
    & $deploy -ScratchHome $scratch
    $file = Get-Item -LiteralPath $settings -Force
    if ($file.LinkType -ne 'SymbolicLink' -or $file.ResolveLinkTarget($false).FullName -ne $userLink) {
        throw 'Rerun replaced an indirect user link to the seed'
    }
}
finally {
    if (Test-Path -LiteralPath $scratch) {
        Remove-Item -LiteralPath $scratch -Recurse -Force
    }
}
