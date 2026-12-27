#!/bin/sh
set -eu
root="$(pwd -P)"
ceiling="$(dirname "$root")"

check_profile() {
  profile="$1"
  wsl="$2"
  scratch="$(mktemp -d)"
  trap 'chmod -R u+w "$scratch" 2>/dev/null || true; rm -rf "$scratch"' EXIT
  # The ceiling keeps the repo root's tools out of `mise`, which would resolve each one.
  export HOME="$scratch" XDG_CONFIG_HOME="$scratch/.config" XDG_STATE_HOME="$scratch/.local/state" \
    XDG_DATA_HOME="$scratch/.local/share" XDG_CACHE_HOME="$scratch/.cache" \
    MISE_TRUSTED_CONFIG_PATHS="$root" MISE_CEILING_PATHS="$ceiling" MISE_OFFLINE=1 \
    MISE_ENV="$profile" WSL_DISTRO_NAME="$wsl"
  unset MISE_CONFIG_DIR MISE_DATA_DIR MISE_STATE_DIR MISE_CACHE_DIR MISE_GLOBAL_CONFIG_FILE

  out="$(mise dotfiles apply --yes --prune 2>&1)" || { printf '%s\n' "$out" >&2; exit 1; }
  case "$out" in *"mise WARN"*) printf '%s\n' "$out" >&2; exit 1 ;; esac

  mise dotfiles status --missing >/dev/null || exit 1
  mise dotfiles diff >/dev/null || exit 1

  for f in .zshenv .config/zsh/.zshrc .config/mise/config.toml .config/mise/config.work.toml .config/mise/config.nixos.toml; do
    case "$(readlink "$HOME/$f")" in "$root"/*) ;; *) echo "dotfiles:check: ~/$f does not link into $root" >&2; exit 1 ;; esac
  done

  # Windows-only entries must not be deployed on Unix.
  [ ! -e "$HOME/.gitconfig" ] && [ ! -e "$HOME/.config/powershell" ] || {
    echo "dotfiles:check: Windows-only entries were deployed on Unix" >&2
    exit 1
  }

  # Seeded JSON settings must exist.
  grep -Fq '"statusLine"' "$HOME/.claude/settings.json" || { echo "dotfiles:check: Claude settings not seeded" >&2; exit 1; }
  grep -Fq '../../.dotfiles/pi/mate' "$HOME/.pi/agent/settings.json" || { echo "dotfiles:check: pi settings not seeded" >&2; exit 1; }

  case ",$profile," in
    *,lab,*)
      [ "$(readlink "$HOME/.ssh/config.lab")" = "$root/lab/.ssh/config.lab" ] || { echo "dotfiles:check: lab did not link ~/.ssh/config.lab" >&2; exit 1; }
      [ "$(readlink "$HOME/.agents/AGENTS.lab.md")" = "$root/lab/.agents/AGENTS.lab.md" ] || { echo "dotfiles:check: lab did not link ~/.agents/AGENTS.lab.md" >&2; exit 1; }
      grep -Fq '"autoMode"' "$HOME/.claude/settings.json" || { echo "dotfiles:check: lab did not merge autoMode" >&2; exit 1; }
      ;;
    *)
      [ ! -L "$HOME/.ssh/config.lab" ] && [ ! -e "$HOME/.ssh/config.lab" ] || { echo "dotfiles:check: ~/.ssh/config.lab exists outside lab" >&2; exit 1; }
      [ ! -L "$HOME/.agents/AGENTS.lab.md" ] && [ ! -e "$HOME/.agents/AGENTS.lab.md" ] || { echo "dotfiles:check: ~/.agents/AGENTS.lab.md exists outside lab" >&2; exit 1; }
      ! grep -Fq '"autoMode"' "$HOME/.claude/settings.json" || { echo "dotfiles:check: autoMode merged outside lab" >&2; exit 1; }
      ;;
  esac

  # SSH template permissions, WSL guard, and syntax check.
  [ -n "$(find "$HOME/.ssh/config" -prune -perm 600 -print)" ] || { echo "dotfiles:check: ~/.ssh/config is not mode 600" >&2; exit 1; }
  ssh -G -F "$HOME/.ssh/config" example.com >/dev/null || { echo "dotfiles:check: ~/.ssh/config does not parse" >&2; exit 1; }
  if [ -n "$wsl" ]; then
    grep -Fq 'HostName spore.lolwtf.ca' "$HOME/.ssh/config" || { echo "dotfiles:check: WSL ssh overrides missing" >&2; exit 1; }
    grep -Fq 'program = op-ssh-sign-wsl.exe' "$HOME/.config/git/config.local" || { echo "dotfiles:check: WSL git signer missing" >&2; exit 1; }
  else
    ! grep -Fq 'HostName spore.lolwtf.ca' "$HOME/.ssh/config" || { echo "dotfiles:check: WSL ssh overrides leaked outside WSL" >&2; exit 1; }
  fi
}

check_transitions() {
  scratch="$(mktemp -d)"
  trap 'chmod -R u+w "$scratch" 2>/dev/null || true; rm -rf "$scratch"' EXIT
  export HOME="$scratch" XDG_CONFIG_HOME="$scratch/.config" XDG_STATE_HOME="$scratch/.local/state" \
    XDG_DATA_HOME="$scratch/.local/share" XDG_CACHE_HOME="$scratch/.cache" \
    MISE_TRUSTED_CONFIG_PATHS="$root" MISE_CEILING_PATHS="$ceiling" MISE_OFFLINE=1 \
    WSL_DISTRO_NAME=""
  unset MISE_CONFIG_DIR MISE_DATA_DIR MISE_STATE_DIR MISE_CACHE_DIR MISE_GLOBAL_CONFIG_FILE

  # Pre-existing user JSON settings must survive seed and lab merges.
  mkdir -p "$HOME/.claude" "$HOME/.pi/agent"
  printf '{"localOnly": true, "theme": "light"}\n' > "$HOME/.claude/settings.json"
  printf '{"localOnly": true}\n' > "$HOME/.pi/agent/settings.json"

  for profile in "" lab lab work "" lab,work nixos ""; do
    export MISE_ENV="$profile"
    mise dotfiles apply --yes --prune >/dev/null || exit 1
    grep -Fq '"localOnly": true' "$HOME/.claude/settings.json" || { echo "dotfiles:check: lost local Claude key" >&2; exit 1; }
    grep -Fq '"theme": "light"' "$HOME/.claude/settings.json" || { echo "dotfiles:check: overwrote local Claude theme" >&2; exit 1; }
    grep -Fq '"localOnly": true' "$HOME/.pi/agent/settings.json" || { echo "dotfiles:check: lost local pi key" >&2; exit 1; }
    for link in .ssh/config.lab .agents/AGENTS.lab.md; do
      case ",$profile," in
        *,lab,*) [ "$(readlink "$HOME/$link")" = "$root/lab/$link" ] || exit 1 ;;
        *) [ ! -L "$HOME/$link" ] && [ ! -e "$HOME/$link" ] || exit 1 ;;
      esac
    done
  done

  # Prune must leave unrelated user links and local files alone.
  ln -s "$HOME/custom" "$HOME/.ssh/config.lab"
  echo local > "$HOME/.agents/AGENTS.lab.md"
  MISE_ENV="" mise dotfiles apply --yes --prune >/dev/null || exit 1
  [ "$(readlink "$HOME/.ssh/config.lab")" = "$HOME/custom" ] &&
    [ "$(cat "$HOME/.agents/AGENTS.lab.md")" = local ] || {
      echo "dotfiles:check: prune removed unrelated user files" >&2
      exit 1
    }

  # Without --force, a real file in the way stops apply without overwriting it.
  rm -f "$HOME/.vimrc"
  echo "user vimrc" > "$HOME/.vimrc"
  if MISE_ENV="" mise dotfiles apply --yes --prune >/dev/null 2>&1; then
    echo "dotfiles:check: apply overwrote a real ~/.vimrc without --force" >&2
    exit 1
  fi
  [ "$(cat "$HOME/.vimrc")" = "user vimrc" ] || { echo "dotfiles:check: refused apply altered ~/.vimrc" >&2; exit 1; }
}

(check_transitions) || { echo "dotfiles:check failed: transitions" >&2; exit 1; }

for profile in "" lab work nixos lab,work; do
  for wsl in "" NixOS; do
    (check_profile "$profile" "$wsl") || {
      echo "dotfiles:check failed: MISE_ENV='$profile' WSL_DISTRO_NAME='$wsl'" >&2
      exit 1
    }
  done
done

echo "All dotfiles apply and converge."
