#!/bin/sh
set -eu
legacy=".local/bin .agents/skills .claude/skills .gemini/config/skills .pi/agent/agents .config/git .config/zsh"
home="$(cd "$HOME" && pwd -P)"
# The mise on PATH can sit behind a directory link that this moves.
mise="$(cd "$(dirname "$(command -v mise)")" && pwd -P)/mise"
plan=0
if [ "${1:-}" = --plan ]; then plan=1; fi
bk=""
moved=""
retired=""
stuck=""
committed=0
retire() {
  if [ "$plan" = 1 ]; then
    echo "Would back up ~/$1"
    return
  fi
  if [ -z "$bk" ]; then
    mkdir -p "$HOME/.dotfiles-backup"
    bk="$(mktemp -d "$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S).XXXXXX")"
    echo "dotfiles:deploy: backup directory $bk"
  fi
  mkdir -p "$bk/$(dirname "$1")"
  mv "$HOME/$1" "$bk/$1"
  moved="$1
$moved"
}
restore() {
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    # A partial apply can leave a new directory where the old link belongs.
    if [ -e "$HOME/$p" ] || [ -L "$HOME/$p" ]; then
      mkdir -p "$bk/partial/$(dirname "$p")"
      mv "$HOME/$p" "$bk/partial/$p"
    fi
    mv "$bk/$p" "$HOME/$p"
  done <<EOF
$moved
EOF
  if [ -d "$bk/partial" ]; then
    echo "dotfiles:deploy: saved partial replacements in $bk/partial" >&2
    return
  fi
  find "$bk" -depth -type d -empty -delete
  rmdir "$HOME/.dotfiles-backup" 2>/dev/null || true
}
trap 'if [ "$committed" = 0 ] && [ -n "$moved" ]; then restore; echo "dotfiles:deploy: put back everything it moved" >&2; fi' EXIT
read_only_copy() {
  d="$(dirname "$1")"
  [ ! -L "$HOME/$1" ] && [ -f "$HOME/$1" ] &&
    { [ "$d" = . ] || [ "$(cd "$HOME/$d" && pwd -P)" = "$home/$d" ]; } &&
    [ -n "$(find "$HOME/$1" -prune \( -perm 444 -o -perm 555 \) -print)" ]
}

"$mise" dotfiles diff >/dev/null
# Inactive variants are skipped by mise. Only retire our own direct links.
case ",${MISE_ENV:-}," in
  *,lab,*) ;;
  *)
    previous="$(readlink "$HOME/.dotfiles" || true)"
    for link in .ssh/config.lab .agents/AGENTS.lab.md; do
      [ -L "$HOME/$link" ] || continue
      parent="${link%/*}"
      [ "$(cd "$HOME/$parent" && pwd -P)" = "$home/$parent" ] || continue
      target="$(readlink "$HOME/$link")"
      if [ "$target" = "$(pwd -P)/$link" ] ||
         { [ -n "$previous" ] && [ "$target" = "${previous%/.}/$link" ]; }; then
        retire "$link"
      fi
    done
    ;;
esac
if ! out="$("$mise" dotfiles apply --dry-run 2>&1)"; then
  conflicts="$(printf '%s\n' "$out" | sed -n 's|^  ~/||p')"
  if [ -z "$conflicts" ]; then printf '%s\n' "$out" >&2; exit 1; fi
  for dir in $legacy; do
    if [ -L "$HOME/$dir" ] && printf '%s\n' "$conflicts" | grep -q "^$dir/"; then
      retire "$dir"
      retired="$retired $dir"
    fi
  done
  while IFS= read -r c; do
    skip=0
    for dir in $retired; do
      case "$c" in "$dir"/*) skip=1 ;; esac
    done
    if [ "$skip" = 1 ]; then continue; fi
    if read_only_copy "$c"; then retire "$c"; else stuck="$stuck ~/$c"; fi
  done <<EOF
$conflicts
EOF
  if [ -n "$stuck" ]; then
    echo "dotfiles:deploy: these are in the way and are not read-only copies, so move them yourself:$stuck" >&2
    exit 1
  fi
  if [ "$plan" = 1 ]; then exit 0; fi
  if ! out="$("$mise" dotfiles apply --dry-run 2>&1)"; then printf '%s\n' "$out" >&2; exit 1; fi
fi
if [ "$plan" = 1 ]; then
  printf '%s\n' "$out"
  exit 0
fi
"$mise" dotfiles apply --yes
committed=1
