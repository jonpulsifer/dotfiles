<div align="center">

<img src="glamanon.jpeg" alt="" width="120">

# dotfiles

**One zsh, one git, one toolset, one agent brain — on every machine I touch.**

[![dotfiles](https://github.com/jonpulsifer/dotfiles/actions/workflows/dotfiles.yml/badge.svg)](https://github.com/jonpulsifer/dotfiles/actions/workflows/dotfiles.yml)
![macOS](https://img.shields.io/badge/macOS-000000?logo=apple&logoColor=white)
![Linux](https://img.shields.io/badge/Linux-FCC624?logo=linux&logoColor=black)
![NixOS](https://img.shields.io/badge/NixOS-5277C3?logo=nixos&logoColor=white)
![Windows](https://img.shields.io/badge/Windows-0078D4?logo=windows&logoColor=white)
![mise](https://img.shields.io/badge/managed%20by-mise-ff6b35)

</div>

---

## ⚡ Install

<table>
<tr><th>macOS · Linux</th><th>Windows</th></tr>
<tr><td>

```bash
curl https://mise.run | sh
git clone https://github.com/jonpulsifer/dotfiles \
  ~/src/github.com/jonpulsifer/dotfiles
cd ~/src/github.com/jonpulsifer/dotfiles
mise trust -y .
mise run bootstrap
```

</td><td>

```powershell
irm https://raw.githubusercontent.com/jonpulsifer/dotfiles/main/windows/bootstrap.ps1 | iex
```

With WSL and a NixOS distro:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/jonpulsifer/dotfiles/main/windows/bootstrap.ps1))) -WithWsl
```

</td></tr>
</table>

> [!TIP]
> On macOS, install [Homebrew](https://brew.sh/) first so `bootstrap` installs the small macOS-only `Brewfile` (`git`, `btop`, `colima`, Nerd Font). All portable CLI tools come from `mise`.
> NixOS hosts apply these dotfiles automatically on activation.

## 🎭 Profiles

Set `MISE_ENV` before `bootstrap` or `dotfiles:deploy` to pick what a machine gets. Combine them with commas (e.g. `MISE_ENV=nixos,lab`).

| `MISE_ENV` | Machine | Adds | Leaves out |
| --- | --- | --- | --- |
| *(unset)* | personal (macOS / Linux / Windows) | the base set + full mise CLI toolset | |
| `lab` | operates the homelab | `~/.ssh/config.lab`, `~/.agents/AGENTS.lab.md`, Claude `autoMode` | |
| `work` | the work laptop | | homelab tools (`pi`, `codex`, `kubectl-cnpg`) |
| `nixos` | NixOS with `jawn.nix` | | tools & zsh plugins already provided by home-manager |

Work repos get the work git identity on every machine via `[includeIf]`, whatever the profile.

From the main checkout on macOS or Linux, run `mise run --skip-tools doctor` to check deployed links, shell tools, SSH config parsing, zsh plugins, Git signing settings, and SSH agent availability.

## 🧰 What you get

| | |
| --- | --- |
| 🐚 **zsh** | [pure](https://github.com/sindresorhus/pure), autosuggestions, syntax highlighting, fzf-tab, and kube-ps1. Zero-fork plugin resolution (home-manager on NixOS, mise `http:` symlinks elsewhere), cached `fzf --zsh`, daily `compinit` refresh, and `hook_env.chpwd_only = true`. Machine-local overrides live in `~/.zshrc.local`. |
| **PowerShell** | Default prompt, bundled PSReadLine history prediction and completion, aliases, and WSL helpers. Mise shims select tools without startup hooks. |
| ✏️ **vim** | Plugin-free `.vimrc` with syntax highlighting, persistent undo, and cached git statusline, for quick edits over SSH. |
| 🌿 **git** | `delta` pager, SSH commit signing through 1Password (or active SSH agent on Linux), and a separate identity in work repos. |
| 🖥️ **terminal** | tmux and Ghostty. |
| 🔐 **ssh · gpg** | Rendered per-OS `~/.ssh/config` (`0600`) with `ControlMaster`/`ControlPath`, WSL-gated LAN overrides, and lab hosts under `MISE_ENV=lab`. |
| 🤖 **agents** | One `AGENTS.md` for Claude Code, Codex, Gemini, and pi; shared skills; declarative JSON seeding for Claude Code & pi (`mate` package); Claude status line. |
| 🛠️ **tools** | **mise** owns all portable CLIs, runtimes, Kubernetes, and agent CLIs across macOS, Linux, and Windows (`minimum_release_age = "3d"`). Homebrew handles only macOS-native packages; NixOS keeps `jawn.nix`; WinGet handles Windows OS settings & GUI apps. |

## 🔁 How it works

```mermaid
flowchart LR
  boot["mise run bootstrap"] --> os{OS}
  os -- macOS --> brew["brew bundle"] --> deploy
  os -- Linux --> deploy["dotfiles:deploy"]
  os -- Windows --> win["deploy-dotfiles.ps1 + mise dotfiles"]
  nixos["NixOS activation"] --> deploy
  deploy --> apply["mise dotfiles apply --yes --prune"] --> home[("$HOME")]
  win --> home
  home --> tools["mise install"]
```

- `mise.toml` (and `mise.lab.toml` under `MISE_ENV=lab`) is the single source of truth for macOS, Linux, and Windows (`dotfiles.windows_symlinks = true`). Links point into the checkout you run from, so apply from the main checkout, never a worktree.
- Preview changes with `mise run --skip-tools dotfiles:plan`.
- To switch profiles, update `MISE_ENV` and rerun `mise run dotfiles:deploy`. Leaving `lab` automatically prunes `~/.ssh/config.lab` and `~/.agents/AGENTS.lab.md` via `--prune` while preserving local files and unrelated links.
- `~/.claude/settings.json` and `~/.pi/agent/settings.json` are managed with `merge = "missing"` (and `merge = true` for `lab`'s `autoMode`), preserving runtime edits from Claude Code and pi.
- `dotfiles:deploy` never overwrites an unexpected real file (it stops safely). If you intentionally want mise to back up conflicts into `~/.local/state/mise/dotfiles-backups/` and replace them, run `mise dotfiles apply --force --yes --prune`.
- Windows keeps its own clone, and no link crosses into WSL. `windows/deploy-dotfiles.ps1` handles only the two dynamically resolved Windows paths (`$PROFILE.CurrentUserAllHosts` and Windows Terminal's Store package path). See [Install a Windows desktop](https://wiki.lolwtf.ca/runbooks/install-a-windows-desktop/).

## 🗂️ Layout

```text
.
├── mise.toml               [dotfiles] table (macOS, Linux, Windows) and tasks
├── mise.lab.toml           lab profile group + Claude autoMode merge
├── mise/
│   ├── global.toml         → ~/.config/mise/config.toml
│   ├── global.work.toml    → ~/.config/mise/config.work.toml (MISE_ENV=work)
│   └── global.nixos.toml   → ~/.config/mise/config.nixos.toml (MISE_ENV=nixos)
├── lab/                    [dotfile_groups.lab] tree (.ssh/config.lab, .agents/AGENTS.lab.md)
├── Brewfile                macOS-only packages (git, btop, colima, Nerd Font)
├── .zshenv, .config/zsh/   zsh
├── .vimrc, .tmux.conf
├── .config/git/            git config, work overlay, signing template
├── .config/ghostty/
├── .ssh/config.tera        per-OS / WSL SSH template
├── .gnupg/
├── .local/bin/             scripts
├── .agents/                AGENTS.md for every agent CLI
├── .claude/                status line and settings seeds (base + lab)
├── skills/                 → ~/.agents, ~/.claude, and ~/.gemini skills
├── pi/                     the mate pi package + settings seed
└── windows/                installer, winget configuration, PowerShell profile
```

## ✅ Test

```bash
mise run --skip-tools dotfiles:check   # deploys into scratch homes under every profile; touches nothing in $HOME
mise run --skip-tools shell:bench      # times warm interactive zsh startups and prints zprof
```

CI runs `dotfiles:check` on Linux, macOS, and Windows, plus ShellCheck and PSScriptAnalyzer.
