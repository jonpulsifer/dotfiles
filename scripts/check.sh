#!/bin/sh
set -eu
root="$(pwd -P)"
ceiling="$(dirname "$root")"
seed_legacy() {
  mkdir -p "$HOME/old" "$HOME/.local" "$HOME/.config/git" "$HOME/hm/.config/zsh" "$HOME/.config/zsh"
  cp -R .local/bin "$HOME/old/bin"
  ln -s "$HOME/old/bin" "$HOME/.local/bin"
  cp .tmux.conf "$HOME/.tmux.conf"
  cp .config/git/config "$HOME/.config/git/config"
  chmod 444 "$HOME/.tmux.conf" "$HOME/.config/git/config"
  # home-manager's zsh links, which a NixOS host has until the deploy takes zsh over.
  for f in .zshenv .config/zsh/.zshrc; do
    echo home-manager >"$HOME/hm/$f"
    ln -s "$HOME/hm/$f" "$HOME/$f"
  done
}
check() {
  scratch="$(mktemp -d)"
  trap 'chmod -R u+w "$scratch"; rm -rf "$scratch"' EXIT
  # The ceiling keeps the repo root's tools out of `mise run`, which would resolve each one.
  export HOME="$scratch" XDG_CONFIG_HOME="$scratch/.config" XDG_STATE_HOME="$scratch/.local/state" \
    XDG_DATA_HOME="$scratch/.local/share" XDG_CACHE_HOME="$scratch/.cache" \
    MISE_TRUSTED_CONFIG_PATHS="$root" MISE_CEILING_PATHS="$ceiling" MISE_OFFLINE=1 \
    MISE_ENV="$1" WSL_DISTRO_NAME="$2"
  unset MISE_CONFIG_DIR MISE_DATA_DIR MISE_STATE_DIR MISE_CACHE_DIR MISE_GLOBAL_CONFIG_FILE
  case "$3" in
    transitions)
      for profile in "" lab lab work "" lab,work ""; do
        export MISE_ENV="$profile"
        if [ "$profile" = work ]; then
          preview="$(sh scripts/deploy.sh --plan)" || exit 1
          for link in .ssh/config.lab .agents/AGENTS.lab.md; do
            [ -L "$HOME/$link" ] && printf '%s\n' "$preview" | grep -Fq "Would back up ~/$link" || exit 1
          done
          [ ! -e "$HOME/.dotfiles-backup" ] || exit 1
          mv "$HOME/.vimrc" "$HOME/old-vimrc" || exit 1
          echo local > "$HOME/.vimrc"
          if sh scripts/deploy.sh; then exit 1; fi
          [ -L "$HOME/.ssh/config.lab" ] && [ -L "$HOME/.agents/AGENTS.lab.md" ] &&
            [ "$(cat "$HOME/.vimrc")" = local ] || exit 1
          mv "$HOME/old-vimrc" "$HOME/.vimrc" || exit 1
        fi
        sh scripts/deploy.sh >/dev/null || exit 1
        for link in .ssh/config.lab .agents/AGENTS.lab.md; do
          case ",$profile," in
            *,lab,*) [ "$(readlink "$HOME/$link")" = "$root/$link" ] || exit 1 ;;
            *) [ ! -L "$HOME/$link" ] && [ ! -e "$HOME/$link" ] || exit 1 ;;
          esac
        done
      done
      ln -s "$HOME/custom" "$HOME/.ssh/config.lab" || exit 1
      echo local > "$HOME/.agents/AGENTS.lab.md"
      sh scripts/deploy.sh >/dev/null || exit 1
      [ "$(readlink "$HOME/.ssh/config.lab")" = "$HOME/custom" ] &&
        [ "$(cat "$HOME/.agents/AGENTS.lab.md")" = local ] || exit 1
      return 0
      ;;
    partial)
      seed_legacy
      export REAL_MISE
      REAL_MISE="$(command -v mise)"
      mkdir "$HOME/bin"
      cat > "$HOME/bin/mise" <<'SH'
#!/bin/sh
set -eu
"$REAL_MISE" "$@"
if [ "$*" = "dotfiles apply --yes" ]; then
  touch "$HOME/applied"
  exit 42
fi
SH
      chmod +x "$HOME/bin/mise"
      if PATH="$HOME/bin:$PATH" sh scripts/deploy.sh; then exit 1; fi
      [ -f "$HOME/applied" ] && [ "$(readlink "$HOME/.local/bin")" = "$HOME/old/bin" ] &&
        [ ! -L "$HOME/.tmux.conf" ] && cmp .tmux.conf "$HOME/.tmux.conf" &&
        [ ! -L "$HOME/.config/git/config" ] && cmp .config/git/config "$HOME/.config/git/config" || exit 1
      return 0
      ;;
    fresh) out="$(mise dotfiles apply --yes 2>&1)" || { printf '%s\n' "$out" >&2; exit 1; } ;;
    legacy)
      seed_legacy
      out="$(mise run dotfiles:deploy 2>&1)" || { printf '%s\n' "$out" >&2; exit 1; }
      [ -f "$(find "$HOME/.dotfiles-backup" -name .tmux.conf)" ] || { echo "no backup of ~/.tmux.conf" >&2; exit 1; }
      ;;
    refused)
      seed_legacy
      echo "not a copy" >"$HOME/.vimrc"
      if out="$(mise run dotfiles:deploy 2>&1)"; then echo "deploy applied over a real ~/.vimrc" >&2; exit 1; fi
      [ "$(readlink "$HOME/.local/bin")" = "$HOME/old/bin" ] && [ ! -L "$HOME/.tmux.conf" ] &&
        [ ! -w "$HOME/.tmux.conf" ] && [ "$(cat "$HOME/.vimrc")" = "not a copy" ] &&
        [ -z "$(find "$HOME/.dotfiles-backup" -type f 2>/dev/null)" ] || { printf '%s\n' "$out" "a refused deploy changed \$HOME" >&2; exit 1; }
      return 0
      ;;
  esac
  case "$out" in *"mise WARN"*) printf '%s\n' "$out" >&2; exit 1 ;; esac
  mise dotfiles status --missing >/dev/null || exit 1
  mise dotfiles diff >/dev/null || exit 1
  for f in .zshenv .config/zsh/.zshrc; do
    case "$(readlink "$HOME/$f")" in "$root"/*) ;; *) echo "dotfiles:check: ~/$f does not link into $root" >&2; exit 1 ;; esac
  done
  case ",$1," in
    *,lab,*) [ -L "$HOME/.ssh/config.lab" ] || { echo "dotfiles:check: the lab profile did not link ~/.ssh/config.lab" >&2; exit 1; } ;;
    *) [ ! -e "$HOME/.ssh/config.lab" ] || { echo "dotfiles:check: ~/.ssh/config.lab is linked outside the lab profile" >&2; exit 1; } ;;
  esac
  ssh -G -F "$HOME/.ssh/config" example.com >/dev/null || { echo "dotfiles:check: ~/.ssh/config does not parse" >&2; exit 1; }
}
for scenario in transitions partial; do
  out="$(check "" "" "$scenario" 2>&1)" || {
    printf '%s\n' "$out" "dotfiles:check failed: $scenario" >&2
    exit 1
  }
done
for profile in "" lab work; do
  for wsl in "" NixOS; do
    for home in fresh legacy refused; do
      (check "$profile" "$wsl" "$home") || { echo "dotfiles:check failed: MISE_ENV='$profile' WSL_DISTRO_NAME='$wsl' home=$home" >&2; exit 1; }
    done
  done
done
echo "All dotfiles apply and converge."
