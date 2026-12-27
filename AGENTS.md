# AGENTS.md

Guidance for AI coding agents working in this directory.

## Repository overview

mise-managed dotfiles (`mise run bootstrap`): zsh (one `.zshrc` everywhere; pure + plugins from home-manager under `~/.local/share/zsh/plugins` on NixOS, or from mise's `http:` backend elsewhere), PowerShell 7 on Windows (`windows/`), tmux, vim, git, Mise / Homebrew / Nix (home-manager) / WinGet tooling, SSH, GPG, Ghostty, and agent skill deployment. Zero `MISE_ENV` profiles and zero templates — plain symlinks plus JSON seeds.

## Development tools

- **Mise**: Cross-platform source of truth for portable CLI tools (`bat`, `delta`, `eza`, `fd`, `fzf`, `gh`, `jq`, `ripgrep`, `sd`, `uv`, `pre-commit`, `1password-cli`, `btop` on Linux), polyglot runtimes (`bun`, `node`), K8s/Cloud tools (`kubectl`, `helm`, `k9s`, `gcloud`), AI agents (homelab-optional agents like `pi`, `codex`, and `kubectl-cnpg` are `lazy = true`), zsh plugins on macOS and non-NixOS Linux, and task orchestration (`mise run bootstrap`). `mise/global.toml` sets `minimum_release_age = "3d"` and `hook_env.chpwd_only = true`.
- **Homebrew (macOS)**: macOS-only items that mise does not supply (`git`, macOS-built `btop`, `colima`, and CaskaydiaCove Nerd Font).
- **Nix (Linux/NixOS)**: OS system state, system closure, and home-manager-managed shell tooling, vim, and zsh plugins for the `jawn` user (`nix/home/jawn.nix` in the infra repo). NixOS hosts can drop a `disable_tools` file in `~/.config/mise/conf.d/` so mise skips tools `jawn.nix` already provides without any env vars.
- **WinGet (Windows)**: OS settings and desktop applications as a DSC v3 configuration (`windows/configuration.winget`), applied with `winget configure`.

## Build & validation

```bash
mise run --skip-tools dotfiles:check   # deploy into a scratch home and verify convergence; changes nothing in $HOME
mise run --skip-tools shell:bench      # warm interactive zsh startup benchmark + zprof
mise run --skip-tools doctor           # read-only workstation health check
```

## Architecture

- **Bootstrap**: `mise run bootstrap` installs the macOS `Brewfile` on Darwin, runs `dotfiles:deploy` (`mise dotfiles apply --yes`), and runs `mise install`. On Darwin, `macos:defaults` sets scrolling, key repeat and menu bar preferences, clears Dock pins, and hides recent apps. Then `macos:touchid` enables Touch ID for sudo using Apple's `sudo_local.template`. On Windows, `bootstrap:windows` deploys dotfiles first (`windows/deploy-dotfiles.ps1` for dynamic paths + `mise dotfiles apply --yes`) and then runs `mise install`.
- **The table**: `mise.toml` sets `dotfiles.root = "{{config_root}}"` and `dotfiles.windows_symlinks = true`. Every entry names its `source`, because an implied source writes link targets that dangle from `$HOME`. Directories use `symlink-each`, so other tools keep their own files beside the links. OS-only entries use `variants = [{ os = ... }]`. `windows/deploy-dotfiles.ps1` handles only the two Windows paths that resolve dynamically at runtime (`$PROFILE.CurrentUserAllHosts` and Windows Terminal's hashed Store package path).
- **Conflict safety**: `dotfiles:deploy` runs `mise dotfiles apply --yes` without `--force`, so an unexpected real file at a target refuses the deploy safely. (When intentionally replacing conflicts, `mise dotfiles apply --force` backs up replaced files into `~/.local/state/mise/dotfiles-backups/`.)
- **Where to apply from**: links point into the directory the table is applied from, so apply from the main checkout, never from a worktree. NixOS hosts apply from a store copy of this directory on activation (`nix/system/mise-dotfiles.nix`, requiring mise `>= 2026.12`).
- **The WSL boundary**: Windows and the distro each keep their own clone, and nothing symlinks between them. Do not "simplify" this to one clone — `$PROFILE` must resolve before the WSL VM is awake, and Windows bootstraps first so that it can install WSL. See [Install a Windows desktop](https://wiki.lolwtf.ca/runbooks/install-a-windows-desktop/).
- **OS overlays (plain symlinks, no templates)**:
  - `.ssh/config` includes `~/.ssh/config.lab`, `~/.ssh/config.macos` (linked on macOS only for 1Password `IdentityAgent`), and uses short-circuiting `Match host <anchor> exec 'test -n "$WSL_DISTRO_NAME"'` for WSL LAN overrides (zero forks for any other host).
  - `.config/git/config` includes `config.macos` (linked on macOS only for 1Password `op-ssh-sign`), `config.linux` (linked on Linux/WSL only, invoking `~/.local/bin/git-ssh-sign` which routes WSL to `op-ssh-sign-wsl.exe` and Linux to `ssh-keygen`), and `config.work` automatically in work repos via Git `[includeIf]`.
- **Skills**: source under `skills/`; each skill is linked into `~/.agents/skills`, `~/.claude/skills`, and `~/.gemini/config/skills`.
- **Claude & pi settings**: `~/.claude/settings.json/seed` and `~/.pi/agent/settings.json/seed` use `merge = "missing"`, seeding defaults (including the `../../.dotfiles/pi/mate` pi package) without clobbering local or runtime writes; `~/.claude/settings.json/auto-mode` merges `.claude/settings.lab.json` (`autoMode`, scoped strictly to `jonpulsifer/infra`).
- **pi package**: `pi/mate/` is a local pi package loaded in place from `~/.dotfiles/pi/mate`. Its extensions inject `memory.md` from `~/src/github.com/jonpulsifer/infra/apps/mate/profile/` (when present) and `workstation.md` into pi's system prompt, register the weather/kthx/`.mcp.json` MCP servers, and expose the infra checkout's `.agents/skills` in other repos; they no-op on machines without the infra checkout. `~/.pi/agent/agents` links to `.pi/agent/agents`.

## Git workflow

Commits signed (SSH) with Conventional Commits. Do not commit directly to `main` — use PRs (`gh pr create`).
