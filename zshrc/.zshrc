# ~/.zshrc

# --- Machine-local env (not tracked) ---
[[ -f ~/dotfiles/.env.local ]] && source ~/dotfiles/.env.local

# --- Environment ---
export EDITOR="nvim"
export VISUAL="nvim"
export PAGER="less"
export LANG="en_US.UTF-8"

# --- Claude vertex ---
# CLAUDE_CODE_USE_VERTEX is intentionally not exported globally; vcac sets it per-invocation
export CLOUD_ML_REGION=global
export ANTHROPIC_VERTEX_PROJECT_ID=generally-neat-seahorse
# To assist with cost attribution, include
export ANTHROPIC_CUSTOM_HEADERS="X-Vertex-AI-Labels: $(echo -n "{\"system\": \"claude-code\", \"user\": \"$(whoami | tr '[:upper:].' '[:lower:]-')\"}" | base64 | tr -d '\n')"

# --- PATH ---
# pnpm's home differs by OS (macOS uses ~/Library; Linux follows XDG).
if [[ "$OSTYPE" == darwin* ]]; then
  export PNPM_HOME="$HOME/Library/pnpm"
else
  export PNPM_HOME="$HOME/.local/share/pnpm"
fi
# NPM_CONFIG_PREFIX is set in .zshenv, so non-interactive shells get it too.
# /run/current-system/sw/bin is the Nix profile path on both nix-darwin and NixOS.
# pnpm 11+ links global bins into $PNPM_HOME/bin and refuses `pnpm add -g` when
# that is not on PATH; $PNPM_HOME itself still holds bins from older pnpm.
export PATH="/run/current-system/sw/bin:$NPM_CONFIG_PREFIX/bin:$PNPM_HOME/bin:$PNPM_HOME:$HOME/.cargo/bin:$HOME/bin:$PATH"
# NixOS only: setuid binaries (sudo, ping, ...) are wrappers in /run/wrappers/bin
# and must win over the plain copies in sw/bin, which cannot elevate.
[[ -d /run/wrappers/bin ]] && export PATH="/run/wrappers/bin:$PATH"
typeset -U path

# --- Prompt & Heavy Plugins ---
# Only load these in interactive shells to keep scripts/tmux fast
if [[ $- == *i* ]]; then
  # Cache directory for shell hooks
  ZSH_CACHE="$HOME/.cache/zsh"
  mkdir -p "$ZSH_CACHE"

  # Cached loader for hooks, keyed on the binary's resolved path.
  # Nix store files all have mtime 1970, so an mtime check never notices an
  # upgrade; the cache then points at a garbage-collected store path.
  load_hook() {
    local name="$1"
    local cmd="$2"
    local cache_file="$ZSH_CACHE/$name.zsh"
    local stamp_file="$ZSH_CACHE/$name.src"
    local bin_path="$(command -v "${cmd%% *}" 2>/dev/null)"
    [[ -z "$bin_path" ]] && return
    local real_path="${bin_path:A}"

    if [[ ! -s "$cache_file" || "$(<"$stamp_file" 2>/dev/null)" != "$real_path" ]]; then
      eval "$cmd" > "$cache_file" 2>/dev/null && print -r -- "$real_path" > "$stamp_file"
    fi
    source "$cache_file"
  }

  load_hook "starship" "starship init zsh"
  export STARSHIP_CONFIG=~/.config/starship/starship.toml

  load_hook "direnv" "direnv hook zsh"
  load_hook "mise" "mise activate zsh"
  load_hook "fzf" "fzf --zsh"

fi

# Morty reads its OpenRouter key at Pi launch with a command-scoped service
# account token. On the Mac, use the Morty host in Paseo for OpenRouter.
OP_SA_TOKEN_FILE="$HOME/.config/op/service-account-token"

pi() {
  if [[ "$OSTYPE" != darwin* && -s "$OP_SA_TOKEN_FILE" && -z "${OPENROUTER_API_KEY:-}" ]] && command -v op &>/dev/null; then
    local key
    if key=$(OP_SERVICE_ACCOUNT_TOKEN="$(<"$OP_SA_TOKEN_FILE")" op read --no-newline \
      "${OPENROUTER_KEY_REF:-op://6ozvud25wxpywiml26e3a53hxu/esxkxlfzue6n6iwnk6s4udvmp4/credential}" 2>/dev/null); then
      OPENROUTER_API_KEY="$key" command pi "$@"
      return
    fi
    print -u2 "⚠ pi: could not read the OpenRouter key from 1Password - starting without OpenRouter"
  fi
  command pi "$@"
}

# --- Aliases ---
alias ll="ls -lah"
alias gs="git status"
alias ..="cd .."
alias ...="cd ../.."
alias lg="lazygit"
# `claude agents` sessions are spawned by a shared background daemon that keeps the
# environment of whichever invocation happened to start it, so a `VAR=1 claude agents`
# prefix leaks into every later session - including ones launched with plain `cac`.
# --settings is passed per invocation and only reaches that view's dispatched sessions.
alias cac="claude agents --cwd ./ --allow-dangerously-skip-permissions"
alias vcac="claude agents --cwd ./ --allow-dangerously-skip-permissions --settings '{\"env\":{\"CLAUDE_CODE_USE_VERTEX\":\"1\"}}'"
# --- History ---
HISTFILE=~/.zsh_history
HISTSIZE=100000
SAVEHIST=100000
setopt inc_append_history
setopt share_history
setopt hist_ignore_dups
setopt hist_ignore_space

# --- SSH landing directory ---
# SSH into morty should land in the vault rather than $HOME. Only interactive
# logins that start in $HOME move, so `ssh morty <cmd>`, scp, and tmux panes
# keep their own working directory. Machines without the vault are unaffected.
if [[ $- == *i* && -n "$SSH_CONNECTION" && -z "$TMUX" && "$PWD" == "$HOME" && -d /fast/vault ]]; then
  cd /fast/vault
fi

# --- Terminal title ---
precmd() { print -Pn "\e]0;%n@%m: %~\a" }

