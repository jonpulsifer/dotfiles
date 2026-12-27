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

> [!IMPORTANT]
> On macOS, every `mise run bootstrap` **clears all Dock pins** (apps, files, and folders) and hides recent apps. Finder, Trash, and running apps remain.
>
> Bootstrap also turns off Natural scrolling and sets both keyboard repeat sliders to their fastest settings. The menu bar shows Sound and battery percentage and hides the Spotlight icon. You can still open Spotlight with ⌘Space.
>
> Run `mise run macos:defaults` to apply just these preferences. Log out and back in if any changes haven't taken effect. Use `mise run dotfiles:deploy` to update links without changing preferences.

On macOS, bootstrap also runs `mise run macos:touchid`. You can run that task on its own to enable Touch ID for `sudo` without changing the Dock. It may prompt for your password the first time. It uses Apple's `/etc/pam.d/sudo_local.template`, keeps password authentication available, and stops if a custom `sudo_local` needs manual review. Macs without the template skip this step.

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
> No `MISE_ENV` or profile flags required. On macOS, install [Homebrew](https://brew.sh/) first so `bootstrap` installs the small macOS-only `Brewfile` (`git`, `btop`, `colima`, Nerd Font). All portable CLI tools come from `mise`. NixOS hosts apply these dotfiles automatically on activation.

From the main checkout on macOS or Linux, run `mise run --skip-tools doctor` to check deployed links, shell tools, SSH config parsing, zsh plugins, Git signing settings, and SSH agent availability.

## 🧰 What you get

| | |
| --- | --- |
| 🐚 **zsh** | [pure](https://github.com/sindresorhus/pure), autosuggestions, syntax highlighting, fzf-tab, and kube-ps1. Zero-fork plugin resolution (home-manager on NixOS, mise `http:` symlinks elsewhere), cached `fzf --zsh`, daily `compinit` refresh, and `hook_env.chpwd_only = true`. Machine-local overrides live in `~/.zshrc.local`. |
| **PowerShell** | Default prompt, bundled PSReadLine history prediction and completion, aliases, and WSL helpers. Mise shims select tools without startup hooks. |
| ✏️ **vim** | Plugin-free `.vimrc` with syntax highlighting, persistent undo, and cached git statusline, for quick edits over SSH. |
| 🌿 **git** | `delta` pager, SSH commit signing through 1Password (macOS/Windows/WSL) or active SSH agent (Linux), and a separate work identity via `[includeIf]`. |
| 🖥️ **terminal** | tmux and Ghostty. |
| 🔐 **ssh · gpg** | Plain symlinked `~/.ssh/config` with `ControlMaster`/`ControlPath`, macOS 1Password `IdentityAgent` overlay, WSL-scoped LAN overrides, and lab hosts. |
| 🤖 **agents** | One `AGENTS.md` for Claude Code, Codex, Gemini, and pi; shared skills; declarative JSON seeding for Claude Code & pi (`mate` package); Claude status line. |
| 🛠️ **tools** | **mise** owns all portable CLIs, runtimes, Kubernetes, and agent CLIs across macOS, Linux, and Windows (`minimum_release_age = "3d"`, optional/homelab tools lazy-loaded). Homebrew handles only macOS-native packages; NixOS keeps `jawn.nix`; WinGet handles Windows OS settings & GUI apps. |

## 🔁 How it works

```mermaid
flowchart LR
  boot["mise run bootstrap"] --> os{OS}
  os -- macOS --> brew["brew bundle"] --> deploy
  os -- Linux --> deploy["dotfiles:deploy"]
  os -- Windows --> win["deploy-dotfiles.ps1 + mise dotfiles"]
  nixos["NixOS activation"] --> deploy
  deploy --> apply["mise dotfiles apply --yes"] --> home[("$HOME")]
  win --> home
  home --> tools["mise install"]
  tools -- macOS --> prefs["macos:defaults"]
  prefs --> touchid["macos:touchid"]
```

- `mise.toml` is the single source of truth for macOS, Linux, and Windows (`dotfiles.windows_symlinks = true`), using plain symlinks and OS `variants` — no templates and no `MISE_ENV` profiles. Links point into the checkout you run from, so apply from the main checkout, never a worktree.
- Preview changes with `mise run --skip-tools dotfiles:plan`.
- `~/.claude/settings.json` and `~/.pi/agent/settings.json` are seeded with `merge = "missing"` (plus `autoMode` merged for `jonpulsifer/infra`), preserving runtime edits from Claude Code and pi.
- `dotfiles:deploy` never overwrites an unexpected real file (it stops safely). If you intentionally want mise to back up conflicts into `~/.local/state/mise/dotfiles-backups/` and replace them, run `mise dotfiles apply --force --yes`.
- Windows keeps its own clone, and no link crosses into WSL. `windows/deploy-dotfiles.ps1` handles only the two dynamically resolved Windows paths (`$PROFILE.CurrentUserAllHosts` and Windows Terminal's Store package path). See [Install a Windows desktop](https://wiki.lolwtf.ca/runbooks/install-a-windows-desktop/).

## 🗂️ Layout

```text
.
├── mise.toml               [dotfiles] table (macOS, Linux, Windows) and tasks
├── mise/global.toml        → ~/.config/mise/config.toml
├── Brewfile                macOS-only packages (git, btop, colima, Nerd Font)
├── .zshenv, .config/zsh/   zsh
├── .vimrc, .tmux.conf
├── .config/git/            git config + OS/work overlays
├── .config/ghostty/
├── .ssh/                   SSH config + macOS & lab overlays
├── .gnupg/
├── .local/bin/             scripts
├── .agents/                AGENTS.md for every agent CLI
├── .claude/                status line and settings seeds
├── skills/                 → ~/.agents, ~/.claude, and ~/.gemini skills
├── pi/                     the mate pi package + settings seed
└── windows/                installer, winget configuration, PowerShell profile
```

## ✅ Test

```bash
mise run --skip-tools dotfiles:check   # deploys into a scratch home; touches nothing in $HOME
mise run --skip-tools shell:bench      # times warm interactive zsh startups and prints zprof
```

CI runs `dotfiles:check` on Linux, macOS, and Windows, plus ShellCheck and PSScriptAnalyzer.
