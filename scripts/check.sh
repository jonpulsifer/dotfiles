#!/bin/sh
set -eu
root="$(pwd -P)"
ceiling="$(dirname "$root")"
os="$(uname -s)"

scratch="$(mktemp -d)"
trap 'chmod -R u+w "$scratch" 2>/dev/null || true; rm -rf "$scratch"' EXIT

# The ceiling keeps the repo root's tools out of `mise`, which would resolve each one.
export HOME="$scratch" XDG_CONFIG_HOME="$scratch/.config" XDG_STATE_HOME="$scratch/.local/state" \
  XDG_DATA_HOME="$scratch/.local/share" XDG_CACHE_HOME="$scratch/.cache" \
  MISE_TRUSTED_CONFIG_PATHS="$root" MISE_CEILING_PATHS="$ceiling" MISE_OFFLINE=1 \
  WSL_DISTRO_NAME=""
unset MISE_CONFIG_DIR MISE_DATA_DIR MISE_STATE_DIR MISE_CACHE_DIR MISE_GLOBAL_CONFIG_FILE MISE_ENV

# Pre-existing local JSON keys must survive seed and autoMode merges.
mkdir -p "$HOME/.claude" "$HOME/.pi/agent"
printf '{"localOnly": true, "theme": "light"}\n' > "$HOME/.claude/settings.json"
printf '{"localOnly": true}\n' > "$HOME/.pi/agent/settings.json"

out="$(mise dotfiles apply --yes 2>&1)" || { printf '%s\n' "$out" >&2; exit 1; }
case "$out" in *"mise WARN"*) printf '%s\n' "$out" >&2; exit 1 ;; esac

mise dotfiles status --missing >/dev/null || exit 1
mise dotfiles diff >/dev/null || exit 1

for f in .zshenv .config/zsh/.zshrc .config/mise/config.toml .ssh/config .ssh/config.lab .agents/AGENTS.lab.md; do
  case "$(readlink "$HOME/$f")" in "$root"/*) ;; *) echo "dotfiles:check: ~/$f does not link into $root" >&2; exit 1 ;; esac
done

# OS-specific overlay links.
if [ "$os" = Darwin ]; then
  [ "$(readlink "$HOME/.config/git/config.macos")" = "$root/.config/git/config.macos" ] || exit 1
  [ "$(readlink "$HOME/.ssh/config.macos")" = "$root/.ssh/config.macos" ] || exit 1
  [ ! -e "$HOME/.config/git/config.linux" ] || exit 1
else
  [ "$(readlink "$HOME/.config/git/config.linux")" = "$root/.config/git/config.linux" ] || exit 1
  [ ! -e "$HOME/.config/git/config.macos" ] && [ ! -e "$HOME/.ssh/config.macos" ] || exit 1
fi

# Windows-only entries must not be deployed on Unix.
[ ! -e "$HOME/.gitconfig" ] && [ ! -e "$HOME/.config/powershell" ] || {
  echo "dotfiles:check: Windows-only entries were deployed on Unix" >&2
  exit 1
}

# JSON merges preserve local values while seeding missing defaults and autoMode.
grep -Fq '"localOnly": true' "$HOME/.claude/settings.json" || { echo "dotfiles:check: lost local Claude key" >&2; exit 1; }
grep -Fq '"theme": "light"' "$HOME/.claude/settings.json" || { echo "dotfiles:check: overwrote local Claude theme" >&2; exit 1; }
grep -Fq '"statusLine"' "$HOME/.claude/settings.json" || { echo "dotfiles:check: Claude settings not seeded" >&2; exit 1; }
grep -Fq '"autoMode"' "$HOME/.claude/settings.json" || { echo "dotfiles:check: Claude autoMode not merged" >&2; exit 1; }
grep -Fq '"localOnly": true' "$HOME/.pi/agent/settings.json" || { echo "dotfiles:check: lost local pi key" >&2; exit 1; }
grep -Fq '../../.dotfiles/pi/mate' "$HOME/.pi/agent/settings.json" || { echo "dotfiles:check: pi settings not seeded" >&2; exit 1; }

# SSH config parses and gates WSL LAN overrides on WSL_DISTRO_NAME.
ssh -G -F "$HOME/.ssh/config" example.com >/dev/null || { echo "dotfiles:check: ~/.ssh/config does not parse" >&2; exit 1; }
[ "$(WSL_DISTRO_NAME="" ssh -G -F "$HOME/.ssh/config" spore.pirate-musical.ts.net | awk '/^hostname /{print $2}')" = "spore.pirate-musical.ts.net" ] || {
  echo "dotfiles:check: WSL ssh override leaked outside WSL" >&2
  exit 1
}
[ "$(WSL_DISTRO_NAME="NixOS" ssh -G -F "$HOME/.ssh/config" spore.pirate-musical.ts.net | awk '/^hostname /{print $2}')" = "spore.lolwtf.ca" ] || {
  echo "dotfiles:check: WSL ssh override did not apply under WSL" >&2
  exit 1
}
if [ "$os" = Darwin ]; then
  ssh -G -F "$HOME/.ssh/config" example.com | grep -Fq '2BUA8C4S2C.com.1password' || {
    echo "dotfiles:check: macOS 1Password IdentityAgent missing" >&2
    exit 1
  }
fi

# Without --force, a real file in the way stops apply without overwriting it.
rm -f "$HOME/.vimrc"
echo "user vimrc" > "$HOME/.vimrc"
if mise dotfiles apply --yes >/dev/null 2>&1; then
  echo "dotfiles:check: apply overwrote a real ~/.vimrc without --force" >&2
  exit 1
fi
[ "$(cat "$HOME/.vimrc")" = "user vimrc" ] || { echo "dotfiles:check: refused apply altered ~/.vimrc" >&2; exit 1; }

echo "All dotfiles apply and converge."
