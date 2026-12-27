<div align="center">

<img src="glamanon.jpeg" alt="" width="120">

# dotfiles

**One zsh, one git, one agent brain, on every machine I touch.**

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
mise trust -y mise.toml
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
> On macOS, install [Homebrew](https://brew.sh/) first and `bootstrap` installs the `Brewfile` too.
> NixOS hosts need nothing: every activation applies these dotfiles on its own.

## 🎭 Profiles

Set `MISE_ENV` before `bootstrap` to pick what a machine gets. Combine them with commas.

| `MISE_ENV` | Machine | Adds | Leaves out |
| --- | --- | --- | --- |
| *(unset)* | personal | the base set | |
| `lab` | operates the homelab | `~/.ssh/config.lab`, `~/.agents/AGENTS.lab.md` | |
| `work` | the work laptop | | homelab tools, personal Brewfile entries |

Work repos get the work git identity on every machine, whatever the profile.

From the main checkout on macOS or Linux, run `mise run --skip-tools doctor` with the machine's
`MISE_ENV` to check deployed links, shell tools, zsh plugins, Git signing settings,
and SSH agent availability. Missing optional helpers produce warnings. Required
checks return a nonzero exit code on failure. The task does not sign anything or
display keys.

## 🧰 What you get

| | |
| --- | --- |
| 🐚 **zsh** | [pure](https://github.com/sindresorhus/pure), autosuggestions, syntax highlighting, fzf-tab and kube-ps1. One `.zshrc` everywhere: mise installs the plugins, and home-manager does on NixOS. |
| **PowerShell** | The default prompt, bundled PSReadLine history prediction and completion, aliases and WSL helpers. Mise shims select tools without startup hooks; use `mise run` or `mise exec` for project environment variables. No extra Gallery modules. |
| ✏️ **vim** | A plugin-free `.vimrc` with syntax highlighting and a built-in colorscheme, for a quick edit over SSH. |
| 🌿 **git** | SSH commit signing through 1Password, and a separate identity in work repos. |
| 🖥️ **terminal** | tmux and Ghostty. |
| 🔐 **ssh · gpg** | Client config, plus the lab hosts on `lab` machines. |
| 🤖 **agents** | One `AGENTS.md` for Claude Code, Codex, Gemini and pi, shared skills, a Claude status line and the `mate` pi package. |
| 🛠️ **tools** | mise for runtimes, Kubernetes and agent CLIs. Homebrew on macOS, home-manager on NixOS, WinGet on Windows. |

## 🔁 How it works

```mermaid
flowchart LR
  boot["mise run bootstrap"] --> os{OS}
  os -- macOS --> brew["brew bundle"] --> deploy
  os -- Linux --> deploy["dotfiles:deploy"]
  os -- Windows --> win["windows/deploy-dotfiles.ps1"]
  nixos["NixOS activation"] --> deploy
  deploy --> apply["mise dotfiles apply"] --> home[("$HOME")]
  win --> home
```

- The `[dotfiles]` table in `mise.toml` links every file into `$HOME`. Links point into the checkout you run from, so run from the main checkout, never a worktree.
- Preview changes from the main checkout with `mise run --skip-tools dotfiles:plan`. A legacy conflict can limit the preview to the backups needed before mise can plan the remaining changes.
- To switch profiles, set `MISE_ENV` and rerun `mise run dotfiles:deploy`. Leaving `lab` backs up the two lab links when they point into this checkout or the one linked at `~/.dotfiles`. Local files and unrelated links stay in place.
- If apply fails, the deploy restores the paths it moved aside. Replacements at those paths go under `partial/` in the reported backup directory. Other files already written by mise may remain.
- `mise dotfiles apply` never replaces a real file. Read-only copies and directory links from older deploys move to `~/.dotfiles-backup/`. Anything else in the way stops the deploy and is named: move it aside and run again. Never pass `--force`.
- NixOS activation runs `dotfiles:deploy` from a store copy of this repo, which the infra repo takes as a flake input.
- Windows keeps its own clone, and no link crosses into WSL. See [Install a Windows desktop](https://wiki.lolwtf.ca/runbooks/install-a-windows-desktop/).

## 🗂️ Layout

```text
.
├── mise.toml               the [dotfiles] table and the tasks
├── mise/
│   ├── global.toml         → ~/.config/mise/config.toml
│   └── global.work.toml    → ~/.config/mise/config.work.toml, read only under MISE_ENV=work
├── Brewfile                macOS packages
├── .zshenv, .config/zsh/   zsh
├── .vimrc, .tmux.conf
├── .config/git/            git config, the work overlay, the signing template
├── .config/ghostty/
├── .ssh/, .gnupg/
├── .local/bin/             scripts
├── .agents/                AGENTS.md for every agent CLI
├── .claude/                status line and settings seed
├── skills/                 → ~/.agents, ~/.claude and ~/.gemini skills
├── pi/                     the mate pi package
└── windows/                installer, winget configuration, PowerShell profile
```

## 🧩 By hand

- **Claude Code** writes to `~/.claude/settings.json`, so `.claude/settings.json` is only a seed: copy it there once. On `lab` machines, merge in the lab's `autoMode`:
  ```bash
  jq --slurpfile lab .claude/settings.lab.json '.autoMode = $lab[0].autoMode' ~/.claude/settings.json
  ```
- **pi**: `mise run pi:setup` loads the `mate` package from `~/.dotfiles/pi/mate` and seeds pi's settings. Linux and macOS only.

## ✅ Test

```bash
mise run dotfiles:check   # deploys into scratch homes under every profile; touches nothing in $HOME
```

CI runs the same check, plus shellcheck on `.local/bin` and PSScriptAnalyzer on `windows/`, with mise 2026.10.0, the release the NixOS hosts pin.
