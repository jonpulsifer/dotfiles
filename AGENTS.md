# AGENTS.md

Guidance for AI coding agents working in this directory.

## Repository overview

mise-managed dotfiles (`mise run bootstrap`): zsh (one `.zshrc` everywhere; pure + plugins from home-manager under `~/.local/share/zsh/plugins` on NixOS, or from mise's `http:` backend elsewhere), PowerShell 7 on Windows (`windows/`), tmux, vim, git, Mise / Homebrew / Nix (home-manager) / WinGet tooling, SSH, GPG, Ghostty, and agent skill deployment.

## Development tools

- **Mise**: Cross-platform source of truth for portable CLI tools (`bat`, `delta`, `eza`, `fd`, `fzf`, `gh`, `jq`, `ripgrep`, `sd`, `uv`, `pre-commit`, `1password-cli`, `btop` on Linux), polyglot runtimes (`bun`, `node`), K8s/Cloud tools (`kubectl`, `helm`, `k9s`, `gcloud`), AI agents, zsh plugins on macOS and non-NixOS Linux, task orchestration (`mise run bootstrap`), and profile overlays (`MISE_ENV=work`, `MISE_ENV=lab`, `MISE_ENV=nixos`). `mise/global.toml` sets `minimum_release_age = "3d"` and `hook_env.chpwd_only = true`.
- **Homebrew (macOS)**: macOS-only items that mise does not supply (`git`, macOS-built `btop`, `colima`, and CaskaydiaCove Nerd Font).
- **Nix (Linux/NixOS)**: OS system state, system closure, and home-manager-managed shell tooling, vim, and zsh plugins for the `jawn` user (`nix/home/jawn.nix` in the infra repo). `MISE_ENV=nixos` loads `~/.config/mise/config.nixos.toml` (`mise/global.nixos.toml`) so mise skips tools `jawn.nix` already provides.
- **WinGet (Windows)**: OS settings and desktop applications as a DSC v3 configuration (`windows/configuration.winget`), applied with `winget configure`.

## Build & validation

```bash
mise run --skip-tools dotfiles:check   # deploy into scratch homes under each profile; changes nothing in $HOME
mise run --skip-tools shell:bench      # warm interactive zsh startup benchmark + zprof
mise run --skip-tools doctor           # read-only workstation health check
```

## Architecture

- **Bootstrap**: `mise run bootstrap` installs the macOS `Brewfile` on Darwin, runs `dotfiles:deploy` (which applies `[dotfiles]` and active `[dotfile_groups]` via `mise dotfiles apply --yes --prune`), and runs `mise install`. On Windows, `bootstrap:windows` deploys dotfiles first (both `windows/deploy-dotfiles.ps1` for dynamic paths and `mise dotfiles apply --yes --prune`) and then runs `mise install`.
- **The table**: `mise.toml` sets `dotfiles.root = "{{config_root}}"` and `dotfiles.windows_symlinks = true`. Every entry names its `source`, because an implied source writes link targets that dangle from `$HOME`. Directories use `symlink-each`, so other tools keep their own files beside the links. Unix-only and Windows-only entries use `variants = [{ os = ... }]`. `windows/deploy-dotfiles.ps1` handles only the two Windows paths that resolve dynamically at runtime (`$PROFILE.CurrentUserAllHosts` and Windows Terminal's hashed Store package path).
- **Conflict safety**: `dotfiles:deploy` runs `mise dotfiles apply --yes --prune` without `--force`, so an unexpected real file at a target refuses the deploy safely. (When intentionally replacing conflicts, `mise dotfiles apply --force` backs up replaced files into `~/.local/state/mise/dotfiles-backups/`.)
- **Where to apply from**: links point into the directory the table is applied from, so apply from the main checkout, never from a worktree. NixOS hosts apply from a store copy of this directory on activation (`nix/system/mise-dotfiles.nix`, requiring mise `>= 2026.12`).
- **The WSL boundary**: Windows and the distro each keep their own clone, and nothing symlinks between them. Do not "simplify" this to one clone — `$PROFILE` must resolve before the WSL VM is awake, and Windows bootstraps first so that it can install WSL. See [Install a Windows desktop](https://wiki.lolwtf.ca/runbooks/install-a-windows-desktop/).
- **Templates**: `.ssh/config.tera` renders `~/.ssh/config` (`0600`) with per-OS 1Password `IdentityAgent`, `ControlPath ~/.ssh/cm-%C`, and WSL-only LAN host overrides. `.config/git/config.local.tera` renders SSH commit signing (`op-ssh-sign-wsl.exe` on WSL, 1Password on macOS, active SSH agent on Linux).
- **Profiles**:
  - `MISE_ENV=lab` loads `mise.lab.toml`, which activates `[dotfile_groups.lab]` (`lab/.ssh/config.lab`, `lab/.agents/AGENTS.lab.md`) and merges `.claude/settings.lab.json` (`autoMode`) into `~/.claude/settings.json`. Dropping `lab` and re-running `dotfiles:deploy` prunes the lab symlinks via `--prune` while leaving unrelated user files alone.
  - `MISE_ENV=work` makes mise read `~/.config/mise/config.work.toml` (from `mise/global.work.toml`, linked everywhere) to disable homelab tools. `.config/git/config.work` applies in work repos via Git `[includeIf]` on every machine.
  - `MISE_ENV=nixos` makes mise read `~/.config/mise/config.nixos.toml` (from `mise/global.nixos.toml`) to disable tools and zsh plugins already provided by `jawn.nix`.
- **Skills**: source under `skills/`; each skill is linked into `~/.agents/skills`, `~/.claude/skills`, and `~/.gemini/config/skills`.
- **Claude & pi settings**: `~/.claude/settings.json/seed` and `~/.pi/agent/settings.json/seed` use `merge = "missing"`, seeding defaults (including the `../../.dotfiles/pi/mate` pi package) without clobbering local or runtime writes.
- **pi package**: `pi/mate/` is a local pi package loaded in place from `~/.dotfiles/pi/mate`. Its extensions inject `memory.md` from `~/src/github.com/jonpulsifer/infra/apps/mate/profile/` (when present) and `workstation.md` into pi's system prompt, register the weather/kthx/`.mcp.json` MCP servers, and expose the infra checkout's `.agents/skills` in other repos; they no-op on machines without the infra checkout. `~/.pi/agent/agents` links to `.pi/agent/agents`.

## Git workflow

Commits signed (SSH) with Conventional Commits. Do not commit directly to `main` — use PRs (`gh pr create`).
