# Shared across every machine. Anything that names a Windows path, a WSL
# mount, or a work checkout belongs in ~/.config/zsh/local.zsh instead —
# stowed from local-wsl or local-mac, so each box only ever sees its own.

# ── PATH ──────────────────────────────────────────────────────
# typeset -U keeps this idempotent: nested shells (tmux -> zsh -> zsh) used
# to prepend these twice on every level.
typeset -U path PATH

path=("$HOME/.local/bin" "$HOME/.bun/bin" $path)

# ── SHELL INIT ────────────────────────────────────────────────
eval "$(starship init zsh)"
eval "$(fzf --zsh)"
# --cmd cd defines cd itself, which keeps `cd -`, bare `cd`, and completions
# working. `alias cd=z` threw those away. `cdi` gives the interactive picker.
eval "$(zoxide init zsh --cmd cd)"

# ── SHELL ALIASES ─────────────────────────────────────────────
alias ls="eza --color=always --long --git --no-filesize --icons=always --no-time --no-user --no-permissions"
export LG_CONFIG_FILE="$HOME/.config/lazygit/config.yml"
lg() {
  [ -n "$TMUX" ] || { lazygit "$@"; return; }
  tmux set -p -t "$TMUX_PANE" 'pane-colours[3]' '#bf956a'
  [ -x ~/.local/bin/tmux-lg-zoom ] && ~/.local/bin/tmux-lg-zoom on &!
  lazygit "$@"
  local rc=$?
  [ -x ~/.local/bin/tmux-lg-zoom ] && ~/.local/bin/tmux-lg-zoom off &!
  tmux set -pu -t "$TMUX_PANE" 'pane-colours[3]'
  return $rc
}

# Short forms for the coding agents. Shared, because the *short* name is true
# everywhere even though what it resolves to is not: `claude` is a native
# binary on PATH on the Mac and the VM, and an alias for a Windows .exe on the
# WSL box, which local-wsl defines. Alias expansion is recursive, so cl reaches
# whichever one the machine has. On a box with the tool missing it is an alias
# that fails when used, which costs nothing and beats a fourth local package.
alias cl='claude'
alias oc='opencode'
alias cx='codex'
alias ccc='claude --continue'
alias ccr='claude --resume'

# ── FUZZY BRANCH SWITCHER ─────────────────────────────────────
gch() {
  local branch
  branch=$(git branch -a | grep -v HEAD | sed 's/remotes\/origin\///' | sort -u | fzf --height=40% --prompt="checkout: ")
  [ -n "$branch" ] && git checkout $(echo "$branch" | xargs)
}

# ── C++ SCRATCH RUNNER ────────────────────────────────────────
# DSA practice: compile one file and run it. Picks real GCC when present so
# <bits/stdc++.h> resolves — Apple's `g++` is clang with libc++ and has no
# such header. Binary goes to TMPDIR, so no a.out litter next to the source.
# Sanitizers + _GLIBCXX_DEBUG are on by default: at practice sizes the cost
# is invisible, and they turn silent UB into a pointed error message.
cpr() {
  emulate -L zsh
  local src=${1:?usage: cpr file.cpp [input]}
  local cxx c
  for c in g++-16 g++-15 g++-14 g++; do
    (( $+commands[$c] )) && { cxx=$c; break }
  done
  local bin=${TMPDIR:-/tmp}/cpr-${src:t:r}
  $cxx -std=c++23 -O2 -g -Wall -Wextra \
       -fsanitize=address,undefined -D_GLIBCXX_DEBUG \
       "$src" -o "$bin" || return
  # gcc -g runs dsymutil on macOS, leaving a .dSYM bundle ~4x the binary.
  # ASan still resolves file:line without it, so it is pure weight.
  rm -rf "$bin.dSYM"
  # An explicit 2nd arg wins; otherwise fall back to input.txt beside the
  # source; otherwise read stdin so you can just type the case in.
  if   [[ -n $2 ]];                 then "$bin" < "$2"
  elif [[ -f ${src:h}/input.txt ]]; then "$bin" < ${src:h}/input.txt
  else "$bin"
  fi
}

# ── REMOTE BOX ────────────────────────────────────────────────
# Attach the one persistent tmux session on the GCP box, so every device
# picks up the same scrollback and the same in-flight work. mosh rather than
# ssh: it echoes keystrokes locally, which hides the ~250ms to us-central1
# and survives a sleeping laptop or a change of network. `new -A` attaches
# the session if it exists and creates it if it does not, so there is only
# ever one and nothing to remember. Shared rather than machine-local: the
# text is identical on every box, and the one part that genuinely differs —
# the `Host lifeos` block naming the tailnet host — lives in ~/.ssh/config,
# which this repo does not carry.
alias lifeos='mosh lifeos -- tmux new -A -s lifeos'
alias os=lifeos
alias oss='ssh lifeos -t tmux new -A -s lifeos'

# ── WSL BOX ───────────────────────────────────────────────────
# Attach the one persistent tmux session on the Windows machine's WSL1
# distro, so the Mac and the Alacritty sitting in front of that machine are
# two clients onto the same session rather than two separate ones. Plain
# ssh, no VPN: WSL1 shares the Windows network stack, so sshd there listens
# on the host's own LAN address and there is nothing to tunnel through.
# `-t` forces a TTY, which tmux requires when handed as a remote command.
# The host itself — address, port, user, connection reuse — is defined in
# ~/.ssh/config, which this repo does not carry.
# The address is a DHCP lease with a 2h term, so it can change. When it does,
# read the new one off the Windows box (`ipconfig`, or `ip -4 addr show wifi0`
# from inside WSL) and pass just the last number: `win 123`. That rewrites
# HostName in ~/.ssh/config, so every later bare `win` goes to the new address
# and this is a once-per-change chore, not a per-connection one. A full
# address works too. Only the last octet is swapped, so no subnet is baked in
# here and the same function serves any network.
win() {
  emulate -L zsh
  if [[ -n $1 ]]; then
    local cfg=~/.ssh/config cur new
    cur=$(ssh -G winbox 2>/dev/null | awk '/^hostname /{print $2}')
    if [[ $1 == <-> ]]; then
      [[ -n $cur ]] || { print -ru2 "win: no current HostName to derive from"; return 1 }
      new=${cur%.*}.$1
    else
      new=$1
    fi
    awk -v ip="$new" '
      /^[Hh]ost[ \t]+winbox[ \t]*$/         { inblk=1 }
      inblk && /^[ \t]*[Hh]ost[Nn]ame[ \t]/ { sub(/[^ \t]+$/, ip); inblk=0 }
      { print }
    ' $cfg > $cfg.new && mv $cfg.new $cfg && chmod 600 $cfg || return 1
    print -r -- "winbox -> $new (saved to ~/.ssh/config)"
  fi
  # LANG and -u are both about the same thing: UTF-8. sshd on the box has no
  # AcceptEnv, so the LANG/LC_* this Mac sends are dropped and the session
  # lands in POSIX. tmux then decides the *client* cannot do UTF-8 and draws
  # every non-ASCII cell as "_" — every Nerd Font icon, every box-drawing
  # line. -u tells the client it can regardless, and LANG gives anything the
  # client starts (a tmux server, if none is running yet) a sane locale.
  # Forwarding this Mac's own locale would not help: it is en_IN.UTF-8, which
  # that Arch box does not have generated.
  ssh -t winbox "LANG=en_US.UTF-8 tmux -u new -A -s main"
}

# ── MACHINE-LOCAL ─────────────────────────────────────────────
# Sourced last so a machine can override anything above it. Absent on a box
# with no local package stowed, which is fine — the shell above is complete.
[ -r "${XDG_CONFIG_HOME:-$HOME/.config}/zsh/local.zsh" ] \
  && source "${XDG_CONFIG_HOME:-$HOME/.config}/zsh/local.zsh"
