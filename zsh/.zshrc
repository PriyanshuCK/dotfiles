# Shared across every machine. Anything that names a Windows path, a WSL
# mount, or a work checkout belongs in ~/.config/zsh/local.zsh instead —
# stowed from local-wsl or local-mac, so each box only ever sees its own.
#
# PATH and EDITOR live in .zshenv, not here: they are needed by shells that
# are not interactive. See the comment there.

# ── HISTORY ───────────────────────────────────────────────────
# Neither machine had working history, for different reasons, and relying on
# the OS is what hid it. macOS /etc/zshrc quietly sets HISTFILE and
# HISTSIZE=2000/SAVEHIST=1000, so the Mac kept 1000 lines of which 276 were
# unique — every exit truncating the rest away. Arch ships no /etc/zsh/zshrc
# at all, so on the WSL box HISTFILE was *empty* and SAVEHIST was 0: no
# history file existed, `fc -l` had no events, Ctrl-R had never once found
# anything, and up-arrow reached back 30 commands in the current shell only.
# Setting it here is the whole point of a shared .zshrc.
HISTFILE="$HOME/.zsh_history"
HISTSIZE=200000
SAVEHIST=200000
setopt EXTENDED_HISTORY       # timestamp and duration per entry
setopt SHARE_HISTORY          # every pane sees every other pane's commands
setopt HIST_IGNORE_ALL_DUPS   # one copy of each; 73% of the Mac's file was dupes
setopt HIST_IGNORE_SPACE      # a leading space keeps a command out of history
setopt HIST_REDUCE_BLANKS
setopt HIST_VERIFY            # !! expands onto the line instead of just running

# ── COMPLETION ────────────────────────────────────────────────
# compinit was never called on any machine, so there were literally zero
# completions — `git switch <TAB>`, `npm run <TAB>`, `--vers<TAB>` all did
# nothing, against the 1722 completions one compinit call provides. It also
# silently disabled fzf's own (ssh/kill/export), which it registers through
# compdef and skips when compdef is undefined. So this MUST come before
# `fzf --zsh` below.
fpath=(
  /opt/homebrew/share/zsh/site-functions
  /usr/share/zsh/site-functions
  "${XDG_DATA_HOME:-$HOME/.local/share}/zsh/site-functions"
  $fpath
)
autoload -Uz compinit
_zcompdump="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump"
[[ -d ${_zcompdump:h} ]] || mkdir -p "${_zcompdump:h}"
# Full rebuild at most once a day; -C skips the security scan the rest of the
# time. On DrvFs that scan is the difference between ~25ms and a visible wait.
if [[ -n $_zcompdump(#qN.mh+24) ]]; then
  compinit -d "$_zcompdump"
else
  compinit -C -d "$_zcompdump"
fi
# zsh sources a .zwc in preference to the text file it was compiled from, and
# parsing 44KB of completion definitions is not free: worth ~35ms a shell on
# the WSL box. Rebuilt in the background only when the dump is newer.
if [[ ! -s $_zcompdump.zwc || $_zcompdump -nt $_zcompdump.zwc ]]; then
  zcompile -R -- "$_zcompdump.zwc" "$_zcompdump" 2>/dev/null &!
fi
unset _zcompdump

zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}' 'r:|[._-]=* r:|=*'
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompcache"
zstyle ':completion:*:descriptions' format '[%d]'
zstyle ':completion:*' group-name ''
# git orders branches most-useful-first already; alphabetising them throws
# that away, and with Sprint-19/Development/GWSC-136 style names the
# alphabetical order is meaningless anyway.
zstyle ':completion:*:git-checkout:*' sort false

# ── SHELL INIT ────────────────────────────────────────────────
# starship, fzf and zoxide each print a block of zsh to be eval'd, and each
# costs a subprocess: measured on the WSL box at 56ms, 54ms and 47ms, so
# 157ms of every single shell, which on DrvFs dominated startup. The output
# is static, so cache it and source the cache, regenerating only when one of
# the binaries is newer than it — which is what a brew or pacman upgrade
# makes true. Sourced after compinit, because fzf registers its completions
# through compdef.
_zinit_cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/init.zsh"
() {
  local b stale=0
  [[ -s $_zinit_cache ]] || stale=1
  for b in starship fzf zoxide; do
    [[ -n ${commands[$b]} && ${commands[$b]} -nt $_zinit_cache ]] && stale=1
  done
  (( stale )) || return
  [[ -d ${_zinit_cache:h} ]] || mkdir -p ${_zinit_cache:h}
  {
    (( $+commands[starship] )) && starship init zsh
    (( $+commands[fzf] ))      && fzf --zsh
    # --cmd cd defines cd itself, which keeps `cd -`, bare `cd`, and
    # completions working. `alias cd=z` threw those away; `cdi` is the picker.
    (( $+commands[zoxide] ))   && zoxide init zsh --cmd cd
  } > $_zinit_cache.$$ 2>/dev/null && mv -f $_zinit_cache.$$ $_zinit_cache
  rm -f $_zinit_cache.$$
}
[[ -s $_zinit_cache ]] && source $_zinit_cache

# ── AUTOSUGGESTIONS ───────────────────────────────────────────
# Grey ghost text from history ahead of the cursor; right-arrow accepts it.
# Installed as a signed distro/brew package rather than cloned, so nothing
# here fetches code from the internet: `brew install zsh-autosuggestions` or
# `pacman -S zsh-autosuggestions`. Guarded, so one shared .zshrc still serves
# a box that does not have it.
for _p in \
  /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
  /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh
do [[ -r $_p ]] && { source $_p; break }; done
# fg=8 is brightblack — the same dim the tmux status bar and the starship
# node/duration modules use, so the suggestion reads as part of the palette
# rather than as a plugin.
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
ZSH_AUTOSUGGEST_STRATEGY=(history completion)

# ── FZF ───────────────────────────────────────────────────────
# fzf had no FZF_DEFAULT_COMMAND, so Ctrl-T and Alt-C used its `find`
# fallback and honoured no .gitignore. Measured in ~/Documents/Dev/Projects/
# artha: 60,021 entries in 0.70s, against 700 in 0.02s for fd. fd and rg were
# installed on every machine and referenced by nothing.
# Colours and layout stay in ~/.config/fzf/fzfrc (FZF_DEFAULT_OPTS_FILE, set
# in .zshenv) so the pickers tmux starts from a non-interactive zsh match.
export FZF_DEFAULT_COMMAND='fd --type f --type l --hidden --follow --exclude .git'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git'
export FZF_CTRL_T_OPTS="--preview 'bat --style=numbers --color=always --line-range=:300 {} 2>/dev/null || eza --tree --level=2 --color=always --icons=always {}' --preview-window=right,60%,border-left"
export FZF_ALT_C_OPTS="--preview 'eza --tree --level=2 --color=always --icons=always {}'"
export FZF_CTRL_R_OPTS="--preview 'echo {}' --preview-window=down,3,wrap,border-top"

# ── SHELL ALIASES ─────────────────────────────────────────────
# `ls` stays deliberately minimal — name, git status, icon — but it was the
# only one, so there was no way to ask how big or how old without typing eza
# flags by hand.
alias ls="eza --color=always --long --git --no-filesize --icons=always --no-time --no-user --no-permissions"
alias ll="eza --long --git --icons=always --group-directories-first"
alias la="eza --long --git --icons=always --all --group-directories-first"
alias lt="eza --tree --level=3 --icons=always --git-ignore"

export LG_CONFIG_FILE="$HOME/.config/lazygit/config.yml"
lg() {
  [ -n "$TMUX" ] || { lazygit "$@"; return; }
  tmux set -p -t "$TMUX_PANE" 'pane-colours[3]' '#bf956a'
  [ -x ~/.local/bin/tmux-lg-zoom ] && ~/.local/bin/tmux-lg-zoom on &!
  # A trap, so a lazygit killed by a signal still restores the pane colour
  # and the font instead of leaving that pane with yellow remapped.
  {
    lazygit "$@"
  } always {
    [ -x ~/.local/bin/tmux-lg-zoom ] && ~/.local/bin/tmux-lg-zoom off &!
    tmux set -pu -t "$TMUX_PANE" 'pane-colours[3]'
  }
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
# Previewed, because with names like Features/Sprint-19/Development/GWSC-136
# the branch name is not the information — the last few commits are. The old
# version piped `git branch -a` through sed and xargs, which showed no
# context, mangled any branch with origin/ inside its name, and failed with
# git's own message when the branch was already checked out in another
# worktree. There is a worktree on the WSL box, so that last one was certain.
gch() {
  emulate -L zsh
  local branch wt top
  branch=$(
    git for-each-ref --sort=-committerdate --format='%(refname:short)' \
        refs/heads refs/remotes/origin 2>/dev/null \
      | sed 's#^origin/##' \
      | awk '$0 != "HEAD" && !seen[$0]++' \
      | fzf --height=60% --reverse --prompt='switch: ' \
            --preview 'git log --oneline --decorate --color=always -15 {1} --' \
            --preview-window='down,55%,border-top'
  ) || return
  [[ -n $branch ]] || return

  wt=$(git worktree list --porcelain 2>/dev/null \
       | awk -v b="refs/heads/$branch" '/^worktree /{w=$2} /^branch /{if ($2==b) print w}')
  top=$(git rev-parse --show-toplevel 2>/dev/null)
  # :A resolves both sides, because `git worktree list` reports the path in
  # the case it was registered with (/mnt/c/gwr/...) and the directory on
  # disk is /mnt/c/GWR/. DrvFs is case=off so both work, but a string
  # compare would not.
  if [[ -n $wt && ${wt:A} != ${top:A} ]]; then
    print -ru2 "gch: $branch is checked out in $wt"
    print -ru2 "     cd there instead:  cd $wt"
    return 1
  fi

  if git show-ref --verify --quiet "refs/heads/$branch"; then
    git switch "$branch"
  else
    git switch --track "origin/$branch"
  fi
}

# ── LIVE GREP → NVIM AT THE LINE ──────────────────────────────
# rg reloads into fzf on every keystroke, bat previews the hit with the match
# centred, Enter opens nvim on that exact line. rg, fzf, bat and nvim were all
# installed on every machine with no glue between them.
# --hidden because the dotfiles repo is entirely dotfiles, which rg skips.
rgf() {
  emulate -L zsh
  local hit rg='rg --column --line-number --no-heading --color=always --smart-case --hidden --glob !.git'
  hit=$(
    : | fzf --ansi --disabled --height=90% --delimiter=: --prompt='rg> ' \
      --bind "start:reload:$rg {q} || true" \
      --bind "change:reload:$rg {q} || true" \
      --preview 'bat --color=always --style=numbers --highlight-line {2} {1}' \
      --preview-window 'right,60%,border-left,+{2}/3'
  ) || return
  [[ -n $hit ]] && nvim "${hit%%:*}" "+${${hit#*:}%%:*}"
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
#
# The address is a DHCP lease with a 2h term, so `win <n>` used to be a
# once-per-lease chore. Now it is only a shortcut: a bare `win` tries the
# cached address and, if nothing answers, sweeps this subnet for the ssh port
# and keeps the host whose SSH host key matches the one already trusted for
# winbox. Measured at 1.2s for 254 addresses, and matching the key is what
# makes sweeping safe — it can only ever land on that machine.
# Requires `HostKeyAlias winbox` in ~/.ssh/config, so the key is filed under
# the alias instead of under whichever address the router handed out; without
# it every lease change makes ssh treat the box as a brand-new host.
_win_opt() { ssh -G winbox 2>/dev/null | awk -v k="$1" '$1==k{print $2; exit}' }

_win_write() {
  emulate -L zsh
  local ip=$1 cfg=~/.ssh/config
  # A bare number means "same subnet, this host", which is the common case.
  [[ $ip == <-> ]] && ip="${$(_win_opt hostname)%.*}.$ip"
  awk -v ip="$ip" '
    /^[Hh]ost[ \t]+winbox[ \t]*$/         { inblk=1 }
    inblk && /^[ \t]*[Hh]ost[Nn]ame[ \t]/ { sub(/[^ \t]+$/, ip); inblk=0 }
    { print }
  ' $cfg > $cfg.new && mv $cfg.new $cfg && chmod 600 $cfg || return 1
  print -r -- "winbox -> $ip (saved to ~/.ssh/config)"
}

_win_alive() { nc -z -G 3 -w 3 "$(_win_opt hostname)" "$(_win_opt port)" 2>/dev/null }

_win_find() {
  emulate -L zsh
  local want subnet port i
  want=$(ssh-keygen -F winbox -l 2>/dev/null | awk '/ED25519/{print $3; exit}')
  [[ -n $want ]] || { print -ru2 "win: no trusted winbox host key to match against"; return 1 }
  port=$(_win_opt port)
  subnet=$(ipconfig getifaddr en0 2>/dev/null) || return 1
  subnet=${subnet%.*}
  for i in {1..254}; do
    (
      nc -z -G 1 -w 1 $subnet.$i $port 2>/dev/null || exit
      [[ $(ssh-keyscan -T 2 -p $port -t ed25519 $subnet.$i 2>/dev/null \
           | ssh-keygen -lf - 2>/dev/null | awk '{print $2}') == $want ]] \
        && print -r -- $subnet.$i
    ) &
  done
  wait
}

win() {
  emulate -L zsh
  [[ -n $1 ]] && { _win_write "$1" || return 1 }
  if ! _win_alive; then
    print -ru2 "win: $(_win_opt hostname) not answering — sweeping the subnet…"
    local found; found=$(_win_find | head -1)
    [[ -n $found ]] || { print -ru2 "win: winbox not found on this network"; return 1 }
    _win_write "$found" || return 1
  fi
  # LANG and -u are both about the same thing: UTF-8. sshd on the box has no
  # AcceptEnv, so the LANG/LC_* this Mac sends are dropped and the session
  # lands in POSIX. tmux then decides the *client* cannot do UTF-8 and draws
  # every non-ASCII cell as "_" — every Nerd Font icon, every box-drawing
  # line. -u tells the client it can regardless, and LANG gives anything the
  # client starts (a tmux server, if none is running yet) a sane locale.
  # Forwarding this Mac's own locale would not help: it is C.UTF-8 here, and
  # that Arch box has no en_IN.UTF-8 generated either.
  ssh -t winbox "LANG=en_US.UTF-8 tmux -u new -A -s main"
}

# ── MACHINE-LOCAL ─────────────────────────────────────────────
# Sourced late so a machine can override anything above it. Absent on a box
# with no local package stowed, which is fine — the shell above is complete.
[ -r "${XDG_CONFIG_HOME:-$HOME/.config}/zsh/local.zsh" ] \
  && source "${XDG_CONFIG_HOME:-$HOME/.config}/zsh/local.zsh"

# ── SYNTAX HIGHLIGHTING ───────────────────────────────────────
# Must be the very last thing sourced: it wraps every ZLE widget defined
# before it, so anything that defines widgets later is left unhighlighted.
# zsh-users' own, from a signed package, rather than the zdharma fork —
# `brew install zsh-syntax-highlighting` or `pacman -S zsh-syntax-highlighting`.
for _p in \
  /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
do [[ -r $_p ]] && { source $_p; break }; done
unset _p
