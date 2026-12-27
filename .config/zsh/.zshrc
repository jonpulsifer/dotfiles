# shellcheck shell=bash
# Zsh — plugins from mise (http backend, see ~/.config/mise/config.toml) or home-manager + mise
export ZDOTDIR="${ZDOTDIR:-$HOME/.config/zsh}"

# Keep machine-local interactive settings out of scripts.
if [[ -r "$HOME/.zshrc" && ! "$HOME/.zshrc" -ef "${(%):-%x}" ]]; then
  source "$HOME/.zshrc"
fi

# --- PATH: user scripts first, then mise shims ---
typeset -U path
export PATH="$HOME/.local/bin:$HOME/.bun/bin:$PATH"
if command -v mise >/dev/null 2>&1; then
  (( $+functions[_mise_hook] )) || eval "$(mise activate zsh)"
  export MISE_NODE_COMPILE=false
fi

if [[ "$OSTYPE" == darwin* ]]; then
  # Homebrew — all macOS hosts
  if [[ -x /opt/homebrew/bin/brew ]]; then
    eval "$(/opt/homebrew/bin/brew shellenv)"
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
  export PATH="/opt/homebrew/Caskroom/google-cloud-sdk/latest/google-cloud-sdk/bin:$PATH"
  export PATH="/opt/homebrew/opt/ruby/bin:$PATH"
  if [[ -n ${GEM_HOME:-} ]]; then
    path=("$GEM_HOME/bin" $path)
  elif (( $+commands[gem] )); then
    () {
      local gem=${commands[gem]:A} ruby=${commands[ruby]:A} dir
      local cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/gemdir"
      local key="$gem:$ruby"
      if [[ -r $cache && $cache -nt $gem && $cache -nt $ruby ]]; then
        local cached
        IFS= read -r cached < "$cache"
        [[ $cached == "$key:"* ]] && dir=${cached#"$key:"}
      fi
      if [[ -z $dir ]]; then
        dir="$(command gem env gemdir 2>/dev/null)" || return
        mkdir -p "${cache:h}" && print -r -- "$key:$dir" >| "$cache"
      fi
      [[ -n $dir ]] && path=("$dir/bin" $path)
    }
  fi

  [[ -s "/opt/homebrew/Caskroom/google-cloud-sdk/latest/google-cloud-sdk/completion.zsh.inc" ]] && \
    source "/opt/homebrew/Caskroom/google-cloud-sdk/latest/google-cloud-sdk/completion.zsh.inc"
fi

# --- Profile detection ---
if [[ ",${MISE_ENV:-}," == *,work,* ]]; then
  export WORK_ENV=1
fi

# --- History ---
setopt HIST_IGNORE_SPACE

# --- Early zstyles (before prompt/plugins) ---
setopt TRANSIENT_RPROMPT
zstyle ':autocomplete:tab:*' fzf-completion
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

# --- Zsh plugins ---
# Prefer home-manager's links on NixOS; other workstations resolve the active mise version.
() {
  local base="$HOME/.local/share/zsh/plugins" name dir
  local -A plugins
  local -a missing
  for name in pure fzf-tab autosuggestions syntax-highlighting kube-ps1; do
    dir="$base/$name"
    [[ $name == autosuggestions || $name == syntax-highlighting ]] && dir="$base/zsh-$name"
    if [[ -d $dir ]]; then
      plugins[$name]=$dir
    else
      missing+=("http:zsh-plugin-$name")
    fi
  done
  if (( $#missing && $+commands[mise] )); then
    if (( $+commands[jq] )); then
      while IFS=$'\t' read -r name dir; do
        [[ -n $plugins[$name] ]] || plugins[$name]=$dir
      done < <(mise ls --current --installed --json --backend http 2>/dev/null |
        jq -r 'to_entries[] | select(.key | startswith("http:zsh-plugin-"))
          | [(.key | ltrimstr("http:zsh-plugin-")), .value[0].install_path] | @tsv')
    else
      for name in "${missing[@]}"; do
        plugins[${name#http:zsh-plugin-}]=$(mise where "$name" 2>/dev/null)
      done
    fi
  fi
  ZPLUG_PURE=$plugins[pure]
  ZPLUG_FZF_TAB=$plugins[fzf-tab]
  ZPLUG_AUTOSUGGESTIONS=$plugins[autosuggestions]
  ZPLUG_SYNTAX_HIGHLIGHTING=$plugins[syntax-highlighting]
  ZPLUG_KUBE_PS1=$plugins[kube-ps1]
}

[[ -n "$ZPLUG_KUBE_PS1" ]] && fpath+=("$ZPLUG_KUBE_PS1")
[[ -n "$ZPLUG_PURE" ]] && fpath+=("$ZPLUG_PURE")
[[ -d /opt/homebrew/share/zsh/site-functions ]] && fpath[1,0]="/opt/homebrew/share/zsh/site-functions"

if (( ! $+_comps )); then
  autoload -Uz compinit && compinit -C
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
if command -v fzf >/dev/null 2>&1; then
  # shellcheck disable=SC1090
  source <(fzf --zsh 2>/dev/null) || true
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
if command -v kubectl >/dev/null 2>&1; then
  # Generate completions on the first Tab, rather than at every shell startup.
  _kubectl() {
    local completion
    completion="$(command kubectl completion zsh)" || return
    unfunction _kubectl
    eval "$completion"
    (( $+functions[_kubectl] )) && _kubectl "$@"
  }
  compdef _kubectl kubectl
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

# --- Aliases (from former basic.nix) ---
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
