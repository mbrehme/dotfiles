# Path to oh-my-zsh installation.
export ZSH="$HOME/.oh-my-zsh"

ZSH_THEME="robbyrussell"

plugins=(git)

if [ -f "$ZSH/oh-my-zsh.sh" ]; then
  source "$ZSH/oh-my-zsh.sh"
fi

# Aliases
alias python="python3"
alias pip="pip3"

# User binaries (including Antigravity CLI `agy`)
export PATH="$HOME/.local/bin:$PATH"
