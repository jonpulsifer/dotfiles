#!/bin/sh
set -eu
legacy=".local/bin .agents/skills .claude/skills .gemini/config/skills .pi/agent/agents .config/git .config/zsh"
home="$(cd "$HOME" && pwd -P)"
# The mise on PATH can sit behind a directory link that this moves.
mise="$(cd "$(dirname "$(command -v mise)")" && pwd -P)/mise"
bk="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
moved=""
retired=""
stuck=""
committed=0
retire() {
  mkdir -p "$bk/$(dirname "$1")"
  mv "$HOME/$1" "$bk/$1"
  moved="$1
$moved"
}
restore() {
  while IFS= read -r p; do
    if [ -n "$p" ]; then mv "$bk/$p" "$HOME/$p"; fi
  done <<EOF
$moved
EOF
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
  if ! out="$("$mise" dotfiles apply --dry-run 2>&1)"; then printf '%s\n' "$out" >&2; exit 1; fi
fi
committed=1
if [ -n "$moved" ]; then echo "dotfiles:deploy: moved what older deploys leave in the way into $bk"; fi
"$mise" dotfiles apply --yes
