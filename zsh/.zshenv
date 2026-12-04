# Sourced by every zsh — interactive or not, login or not — and before
# .zprofile and .zshrc. Keep it to things a non-interactive shell also needs;
# the interactive setup lives in .zshrc.

# Claude Code does not source .zshrc for its tool calls: it rebuilds the shell
# from a snapshot that restores functions and aliases but not array state. So
# zoxide's `cd` function is defined while chpwd_functions is empty, which is
# exactly the shape zoxide reads as a misplaced `zoxide init` — and it printed
# its seven-line doctor warning ahead of the output of every single command.
# The init here is correctly placed (last in .zshrc, and a real interactive
# shell shows chpwd_functions=(__zoxide_hook)), so this silences a false
# positive only inside the agent. Any other shell still gets the diagnostic.
if [[ -n ${CLAUDECODE-} ]]; then
  export _ZO_DOCTOR=0
fi

export FZF_DEFAULT_OPTS_FILE="$HOME/.config/fzf/fzfrc"
