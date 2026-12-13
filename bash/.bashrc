############################
# INTERACTIVE SHELL GUARD
############################

# Exit early if not interactive
case $- in
    *i*) ;;
      *) return;;
esac


############################
# HISTORY (TMUX-SAFE)
############################

export HISTCONTROL=ignoreboth
export HISTSIZE=-1
export HISTFILESIZE=-1
export HISTTIMEFORMAT="%F %T "

# Keep history in sync across interactive shells without exporting
# a possibly stale VS Code prompt hook to child shells.
PROMPT_COMMAND='history -a; history -n'

shopt -s histappend
shopt -s cmdhist
shopt -s histverify
shopt -s histreedit


############################
# BASH BEHAVIOR
############################

shopt -s autocd
shopt -s checkwinsize
shopt -s dotglob
shopt -s extglob
shopt -s lastpipe
shopt -s nocaseglob
shopt -s nullglob
shopt -s globstar
shopt -s cdspell
shopt -s dirspell
shopt -s expand_aliases
shopt -s progcomp


############################
# READLINE / COMPLETION
############################

bind "set completion-ignore-case on"
bind "set show-all-if-ambiguous on"
bind "set menu-complete-display-prefix on"


############################
# PROMPT
############################

# Detect color-capable terminal
case "$TERM" in
    xterm-color|*-256color) color_prompt=yes;;
esac

# Git-aware prompt (Void path)
if [ -f "/usr/share/git/git-prompt.sh" ]; then
    source "/usr/share/git/git-prompt.sh"
    PS1='(\[\e[32m\]$?\[\e[0m\]) \[\e[36m\]\w\[\e[0m\]$(__git_ps1 " (%s)") '
else
    PS1='(\[\e[32m\]$?\[\e[0m\]) \[\e[36m\]\w\[\e[0m\] '
fi


############################
# ALIASES
############################

alias ls="ls --color=always"
alias ll="ls --color=always -lhA"
alias rm="rm -i"
alias tree="tree -C"
alias df="df -h"
alias cat="batcat --style plain --pager never"
alias less="batcat --style plain"
alias free="free -m"
alias e="nvim"

############################
# FZF
############################

# Load completion only if supported (tmux-safe)
if command -v complete >/dev/null 2>&1; then
    [ -f "$HOME/.nix-profile/share/fzf/key-bindings.bash" ] \
        && source "$HOME/.nix-profile/share/fzf/key-bindings.bash"

    [ -f "$HOME/.nix-profile/share/fzf/completion.bash" ] \
        && source "$HOME/.nix-profile/share/fzf/completion.bash"
fi

if command -v fzf >/dev/null 2>&1; then
    export FZF_DEFAULT_COMMAND="fd --hidden --strip-cwd-prefix --exclude .git"
    export FZF_DEFAULT_OPTS="--height 50% --layout=default --border --color=hl:#2dd4bf"
    export FZF_CTRL_R_OPTS="
        --bind 'ctrl-y:execute-silent(echo -n {2..} | pbcopy)+abort'
        --color header:italic
        --header 'Press CTRL-Y to copy command into clipboard'"
fi

###########################
# ENVIRONMENT (LOGIN SHELL)
############################

# User-local binaries
[ -d "$HOME/.local/bin" ] && PATH="$HOME/.local/bin:$PATH"
[ -d "$HOME/bin" ] && PATH="$HOME/bin:$PATH"

# System admin binaries
[ -d "/usr/bin" ] && PATH="/usr/bin:$PATH"

# Nix profiles
[ -d "$HOME/nix/var/nix/profiles/default/bin" ] && PATH="$HOME/nix/var/nix/profiles/default/bin:$PATH"
[ -d "$HOME/.nix-profile/bin" ] && PATH="$HOME/.nix-profile/bin:$PATH"

# Flatpak exports
[ -d "/var/lib/flatpak/exports/bin/" ] && PATH="/var/lib/flatpak/exports/bin/:$PATH"

# Rust tooling
[ -d "$HOME/.cargo/bin" ] && PATH="$HOME/.cargo/bin:$PATH"

export PATH

[ -d "$HOME/.nix-profile/share/applications" ] && XDG_DATA_DIRS="$HOME/.nix-profile/share/applications:$XDG_DATA_DIRS"
export XDG_DATA_DIRS

export XDG_RUNTIME_DIR="/run/user/$(id -u)"

# Default compilers
export CC="clang"
export CXX="clang++"

############################
# LANGUAGE TOOLCHAINS
############################

############################
# Keybinds
############################

bind -x '"\C-g":tmux'

get_hex_x64() {
    rasm2 -a x86 -b 64 "$1" \
    | sed 's/../\\x&/g'
}

# Nix
if [ -e '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh' ]; then
  . '/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh'
fi
alias nix="/nix/var/nix/profiles/default/bin/nix"
# End Nix

# opencode
export PATH=/home/dimskomex/.opencode/bin:$PATH

export VISUAL="nvim"
export EDITOR="nvim-gtk"
