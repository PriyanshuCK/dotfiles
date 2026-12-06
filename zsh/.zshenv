# Sourced by every zsh — interactive or not, login or not — and before
# .zprofile and .zshrc. Keep it to things a non-interactive shell also needs;
# the interactive setup lives in .zshrc.

# ── PATH ──────────────────────────────────────────────────────
# Here rather than in .zshrc, because the callers that need these most are
# not interactive. In .zshrc, ~/.local/bin existed only for interactive
# shells, so `command -v delta` failed in git hooks, scripts and anything an
# agent ran — and core.pager, which is
#   command -v delta >/dev/null && delta || cat
# quietly resolved to `cat`, meaning no colour and no paging at all. Measured
# on the WSL box before this moved:
#   zsh -c  'command -v delta >/dev/null && echo DELTA || echo cat'  -> cat
#   zsh -ic 'command -v delta >/dev/null && echo DELTA || echo cat'  -> DELTA
# The Windows toolchain shims in ~/.local/bin are executables rather than
# aliases precisely so npm scripts, git hooks and separate processes can find
# them; this is what finally makes that true.
#
# typeset -U keeps it idempotent: nested shells (tmux -> zsh -> zsh) used to
# prepend these twice on every level.
typeset -U path PATH
path=("$HOME/.local/bin" "$HOME/.bun/bin" $path)

# ── EDITOR ────────────────────────────────────────────────────
# nvim everywhere, including the callers that never ask: `git commit` with no
# -m, `git rebase -i`, `git config --edit`, `crontab -e`, `starship config`.
# Both were unset, so every one of them opened BSD vi.
export EDITOR=nvim
export VISUAL=nvim
# Man pages rendered in the editor, so they get the zed-onedark palette and
# real search. `+Man!` is nvim's own pager mode.
export MANPAGER='nvim +Man!'
export LESS='-R'

# Claude Code does not source .zshrc for its tool calls: it rebuilds the shell
# from a snapshot that restores functions and aliases but not array state. So
# zoxide's `cd` function is defined while chpwd_functions is empty, which is
# exactly the shape zoxide reads as a misplaced `zoxide init` — and it printed
# its seven-line doctor warning ahead of the output of every single command.
# The init itself is fine (a real interactive shell shows
# chpwd_functions=(__zoxide_hook)), so this silences a false positive only
# inside the agent. Any other shell still gets the diagnostic.
if [[ -n ${CLAUDECODE-} ]]; then
  export _ZO_DOCTOR=0
fi

# lazygit on macOS reads ~/Library/Application Support/lazygit rather than
# ~/.config/lazygit, so it has to be told. Here rather than in .zshrc because
# `<prefix> g` reaches lazygit through a non-interactive zsh.
export LG_CONFIG_FILE="$HOME/.config/lazygit/config.yml"

# Read by fzf itself, so it applies to every fzf — including the ones started
# by a non-interactive zsh, which is how tmux runs <prefix> f.
export FZF_DEFAULT_OPTS_FILE="$HOME/.config/fzf/fzfrc"
