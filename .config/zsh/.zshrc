# Zsh — plugins from home-manager (NixOS) or mise (http backend, see ~/.config/mise/config.toml)

# --- PATH & macOS Homebrew (static env, zero fork; user bins stay ahead of Homebrew) ---
typeset -U path
if [[ "$OSTYPE" == darwin* ]]; then
  if [[ -d /opt/homebrew ]]; then
    export HOMEBREW_PREFIX="/opt/homebrew"
    export HOMEBREW_CELLAR="/opt/homebrew/Cellar"
    export HOMEBREW_REPOSITORY="/opt/homebrew"
    export INFOPATH="/opt/homebrew/share/info:${INFOPATH:-}"
    path=(/opt/homebrew/bin /opt/homebrew/sbin $path)
  fi

  # Homebrew hardening + ergonomics
  export HOMEBREW_NO_ANALYTICS=1
  export HOMEBREW_NO_ENV_HINTS=1
  export HOMEBREW_NO_INSECURE_REDIRECT=1
  export HOMEBREW_REQUIRE_TAP_TRUST=1
  export HOMEBREW_CASK_OPTS=--require-sha
  export HOMEBREW_UPGRADE_GREEDY=1
  # Network-isolated sandbox for postinstall/test (no-op until Homebrew 5.2.0)
  export HOMEBREW_SANDBOX_POSTINSTALL_NETWORK=deny
  export HOMEBREW_SANDBOX_TEST_NETWORK=deny
fi
path=("$HOME/.local/bin" "$HOME/.bun/bin" $path)

# --- Profile detection ---
if [[ ",${MISE_ENV:-}," == *,work,* ]]; then
  export WORK_ENV=1
fi

# --- History ---
setopt HIST_IGNORE_SPACE

# --- Early zstyles (before prompt/plugins) ---
setopt TRANSIENT_RPROMPT
zstyle ':prompt:pure:prompt:success' color cyan

# --- Syntax highlighting colors (zsh-syntax-highlighting) ---
typeset -g -A ZSH_HIGHLIGHT_STYLES
ZSH_HIGHLIGHT_STYLES[default]=none
ZSH_HIGHLIGHT_STYLES[unknown-token]=fg=009
ZSH_HIGHLIGHT_STYLES[reserved-word]=fg=009,standout
ZSH_HIGHLIGHT_STYLES[alias]=fg=white,bold
ZSH_HIGHLIGHT_STYLES[builtin]=fg=white,bold
ZSH_HIGHLIGHT_STYLES[function]=fg=white,bold
ZSH_HIGHLIGHT_STYLES[command]=fg=white,bold
ZSH_HIGHLIGHT_STYLES[precommand]=fg=white,underline
ZSH_HIGHLIGHT_STYLES[commandseparator]=none
ZSH_HIGHLIGHT_STYLES[hashed-command]=fg=009
ZSH_HIGHLIGHT_STYLES[path]=fg=004,underline
ZSH_HIGHLIGHT_STYLES[globbing]=fg=063
ZSH_HIGHLIGHT_STYLES[history-expansion]=fg=white,underline
ZSH_HIGHLIGHT_STYLES[single-hyphen-option]=fg=033
ZSH_HIGHLIGHT_STYLES[double-hyphen-option]=fg=039
ZSH_HIGHLIGHT_STYLES[back-quoted-argument]=none
ZSH_HIGHLIGHT_STYLES[single-quoted-argument]=fg=063
ZSH_HIGHLIGHT_STYLES[double-quoted-argument]=fg=063
ZSH_HIGHLIGHT_STYLES[dollar-double-quoted-argument]=fg=009
ZSH_HIGHLIGHT_STYLES[back-double-quoted-argument]=fg=009
ZSH_HIGHLIGHT_STYLES[assign]=none

# --- Zsh plugins (zero-fork lookup: home-manager on NixOS, then mise install symlinks) ---
() {
  local hm_base="${XDG_DATA_HOME:-$HOME/.local/share}/zsh/plugins"
  local mise_base="${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/installs"
  local name dir
  local -A plugins
  for name in pure fzf-tab autosuggestions syntax-highlighting kube-ps1; do
    for dir in \
      "$hm_base/$name" \
      "$hm_base/zsh-$name" \
      "$mise_base/http-zsh-plugin-$name/global" \
      "$mise_base/http-zsh-plugin-$name/latest"
    do
      if [[ -d $dir ]]; then
        plugins[$name]=$dir
        break
      fi
    done
  done
  ZPLUG_PURE=$plugins[pure]
  ZPLUG_FZF_TAB=$plugins[fzf-tab]
  ZPLUG_AUTOSUGGESTIONS=$plugins[autosuggestions]
  ZPLUG_SYNTAX_HIGHLIGHTING=$plugins[syntax-highlighting]
  ZPLUG_KUBE_PS1=$plugins[kube-ps1]
}

[[ -n "$ZPLUG_KUBE_PS1" ]] && fpath+=("$ZPLUG_KUBE_PS1")
[[ -n "$ZPLUG_PURE" ]] && fpath+=("$ZPLUG_PURE")
[[ -d /opt/homebrew/share/zsh/site-functions ]] && fpath[1,0]="/opt/homebrew/share/zsh/site-functions"

# Run compinit at top-level scope (never inside a function, or `_comps` stays local)
# before mise activation so mise reuses `_comps` instead of running uncached `compinit -i`.
if (( ! $+_comps )); then
  autoload -Uz compinit
  _zcompdump="${ZDOTDIR:-$HOME/.config/zsh}/.zcompdump"
  _zcomp_stale=(${_zcompdump}(N.mh+24))
  if [[ -r $_zcompdump ]] && (( ! $#_zcomp_stale )); then
    compinit -C -d "$_zcompdump"
  else
    compinit -i -d "$_zcompdump"
    touch "$_zcompdump"
  fi
  unset _zcompdump _zcomp_stale
fi

# Activate mise after PATH and compinit so PATH stays stable across the first prompt.
if (( $+commands[mise] )); then
  (( $+functions[_mise_hook] )) || eval "$(mise activate zsh)"
fi

# Order: autosuggestions → fzf-tab → pure prompt → syntax-highlighting (must be last)
[[ -n "$ZPLUG_AUTOSUGGESTIONS" && -r "$ZPLUG_AUTOSUGGESTIONS/zsh-autosuggestions.zsh" ]] && \
  source "$ZPLUG_AUTOSUGGESTIONS/zsh-autosuggestions.zsh"
[[ -n "$ZPLUG_FZF_TAB" && -r "$ZPLUG_FZF_TAB/fzf-tab.zsh" ]] && \
  source "$ZPLUG_FZF_TAB/fzf-tab.zsh"

if [[ -n "$ZPLUG_PURE" && -r "$ZPLUG_PURE/prompt_pure_setup" ]]; then
  autoload -Uz promptinit && promptinit
  prompt pure
fi

[[ -n "$ZPLUG_SYNTAX_HIGHLIGHTING" && -r "$ZPLUG_SYNTAX_HIGHLIGHTING/zsh-syntax-highlighting.zsh" ]] && \
  source "$ZPLUG_SYNTAX_HIGHLIGHTING/zsh-syntax-highlighting.zsh"

# --- fzf (Dracula-ish) ---
export FZF_DEFAULT_OPTS="\
--prompt='❯ ' --pointer='❯ ' --marker='❯ ' --layout=reverse \
--info=inline:'❮ ' --height=50% --margin=0,25,0,0 \
--color=fg:-1,bg:-1,hl:#bd93f9 \
--color=fg+:#f8f8f2,bg+:#282a36,hl+:#bd93f9 \
--color=info:#ffb86c,prompt:#50fa7b,pointer:#ff79c6 \
--color=marker:#ff79c6,spinner:#ffb86c,header:#6272a4"
# History widget (Up / Ctrl-R): prompt-at-bottom, shrink to content (max ~40%)
export FZF_CTRL_R_OPTS="--layout=default --height=~40%"
export FZF_DEFAULT_COMMAND="fd --type f 2>/dev/null || find ."
# Ctrl-T (paste file path): bat preview; ctrl-/ toggles the preview pane
export FZF_CTRL_T_OPTS="--preview 'bat --style=numbers --color=always --line-range=:200 {} 2>/dev/null' --bind 'ctrl-/:toggle-preview'"
# Alt-C (cd into dir): eza tree preview; fd lists dirs (respects .gitignore)
export FZF_ALT_C_COMMAND="fd --type d --exclude .git 2>/dev/null || find . -type d"
export FZF_ALT_C_OPTS="--preview 'eza --tree --level=2 --color=always {} 2>/dev/null' --bind 'ctrl-/:toggle-preview'"
if (( $+commands[fzf] )); then
  () {
    local fzf_bin=${commands[fzf]:A}
    local cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/fzf.zsh"
    local header=""
    [[ -r $cache ]] && IFS= read -r header < "$cache"
    if [[ $header != "# $fzf_bin" || $fzf_bin -nt $cache ]]; then
      mkdir -p "${cache:h}"
      { print -r -- "# $fzf_bin"; command fzf --zsh 2>/dev/null; } >| "$cache" || return
    fi
    source "$cache"
  }
fi

# --- Keybindings (vim/emacs hybrid) ---
typeset -g -A key
key[Home]=${terminfo[khome]}
key[End]=${terminfo[kend]}
key[Insert]=${terminfo[kich1]}
key[Backspace]=${terminfo[kbs]}
key[Delete]=${terminfo[kdch1]}
key[Up]=${terminfo[kcuu1]}
key[Down]=${terminfo[kcud1]}
key[Left]=${terminfo[kcub1]}
key[Right]=${terminfo[kcuf1]}
key[PageUp]=${terminfo[kpp]}
key[PageDown]=${terminfo[knp]}
key[Shift-Tab]=${terminfo[kcbt]}

bindkey "^[[1;5C" forward-word
bindkey "^[[1;5D" backward-word
[[ -n "${key[Home]}"      ]] && bindkey -- "${key[Home]}"       beginning-of-line
[[ -n "${key[End]}"       ]] && bindkey -- "${key[End]}"        end-of-line
[[ -n "${key[Insert]}"    ]] && bindkey -- "${key[Insert]}"     overwrite-mode
[[ -n "${key[Backspace]}" ]] && bindkey -- "${key[Backspace]}"  backward-delete-char
[[ -n "${key[Delete]}"    ]] && bindkey -- "${key[Delete]}"     delete-char
[[ -n "${key[Up]}"        ]] && bindkey -- "${key[Up]}"         fzf-history-widget
[[ -n "${key[Down]}"      ]] && bindkey -- "${key[Down]}"       down-line-or-history
[[ -n "${key[Left]}"      ]] && bindkey -- "${key[Left]}"       backward-char
[[ -n "${key[Right]}"     ]] && bindkey -- "${key[Right]}"      forward-char
[[ -n "${key[PageUp]}"    ]] && bindkey -- "${key[PageUp]}"     beginning-of-buffer-or-history
[[ -n "${key[PageDown]}"  ]] && bindkey -- "${key[PageDown]}"   end-of-buffer-or-history
[[ -n "${key[Shift-Tab]}" ]] && bindkey -- "${key[Shift-Tab]}"  reverse-menu-complete

# --- Kubernetes prompt + kubecolor (optional) ---
if (( $+commands[kubectl] )); then
  # Generate completions on the first Tab if mise did not already register them.
  if (( ! $+functions[_kubectl] )); then
    _kubectl() {
      local completion
      completion="$(command kubectl completion zsh)" || return
      unfunction _kubectl
      eval "$completion"
      (( $+functions[_kubectl] )) && _kubectl "$@"
    }
    compdef _kubectl kubectl
  fi
  if (( $+commands[kubecolor] )); then
    alias kubectl="kubecolor"
    compdef kubecolor=kubectl
  fi
  compdef k=kubectl
  compdef kube=kubectl

  if [[ -n $ZPLUG_KUBE_PS1 && -r $ZPLUG_KUBE_PS1/kube-ps1.sh ]]; then
    source "$ZPLUG_KUBE_PS1/kube-ps1.sh"
    export KUBE_PS1_PREFIX="" KUBE_PS1_SUFFIX="" KUBE_PS1_SEPARATOR="" KUBE_PS1_SYMBOL_PADDING="true"
    export RPS1='$(kube_ps1)'
  fi
fi
export KUBECONFIG="${KUBECONFIG:-$HOME/.kube/config}"

logs() {
  FZF_DEFAULT_COMMAND="kubectl get pods --all-namespaces" \
    fzf --info=inline --layout=reverse --header-lines=1 \
      --prompt "$(kubectl config current-context | sed 's/-context$//')> " \
      --header $'╱ Enter (kubectl exec) ╱ CTRL-O (open log in editor) ╱ CTRL-R (reload) ╱\n\n' \
      --bind 'ctrl-/:change-preview-window(80%,border-bottom|hidden|)' \
      --bind 'enter:execute:kubectl exec -it --namespace {1} {2} -- /bin/sh > /dev/tty' \
      --bind 'ctrl-o:execute:${EDITOR:-vim} <(kubectl logs --all-containers --namespace {1} {2}) > /dev/tty' \
      --bind 'ctrl-r:reload:kubectl get pods --all-namespaces' \
      --preview-window up:follow \
      --preview 'kubectl logs --follow --all-containers --tail=10000 --namespace {1} {2}' "$@"
}

# --- Aliases ---
alias ls='eza'
alias ll='eza -l'
alias la='eza -la'
alias htop='btop; echo "stop using [h]top, prefer btop"'
alias tree='eza --tree'
alias diff=delta
alias chctx='kubectx'
alias chns='kubens'
alias kube=kubectl
alias k=kube
alias boop='git boop'

# Machine-local interactive overrides (kept out of ~/.zshrc so tool installers
# appending to ~/.zshrc cannot hijack startup order or double-activate mise).
for _local_rc in "${ZDOTDIR:-$HOME/.config/zsh}/.zshrc.local" "$HOME/.zshrc.local"; do
  [[ -r $_local_rc ]] && source "$_local_rc"
done
unset _local_rc
