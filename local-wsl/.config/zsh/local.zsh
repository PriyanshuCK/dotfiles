# WSL box only. Stowed by `stow local-wsl`; never present on the Mac.

# ── PATH ──────────────────────────────────────────────────────
# Drop the Windows paths WSL interop injects. Keeps `which` honest and stops
# Windows executables shadowing Linux ones. The shims below are the only
# deliberate crossings.
path=(${path:#/mnt/c/*})

# Shims for the Windows toolchain (node, npm, npx, nvm, bun, dotnet) live in
# ~/.local/bin from the local-wsl package. They are real executables, so npm
# scripts, git hooks, and separate processes like starship can find them —
# which aliases could never do. ~/.local/bin is put on PATH by .zshenv rather
# than .zshrc, so that is true for non-interactive shells too.
# Node lives on the Windows side only, managed by nvm4w:
#   /mnt/c/nvm4w/nodejs -> AppData/Local/nvm/v22.14.0
# There is deliberately no WSL node and no WSL nvm; sourcing nvm.sh was one
# of the slowest lines in shell startup and had nothing left to manage.

# ── WINDOWS BINARIES ──────────────────────────────────────────
# These have no Linux build, so an alias is enough — unlike the toolchain
# shims, nothing calls them from inside a script.
alias claude='/mnt/c/Users/priyanshu.sharma1/.local/bin/claude.exe'
alias opencode='/mnt/c/Users/priyanshu.sharma1/.bun/bin/opencode.exe'
alias agy='/mnt/c/Users/priyanshu.sharma1/AppData/Local/agy/bin/agy.exe'
alias codex='/mnt/c/Users/priyanshu.sharma1/AppData/Local/Programs/OpenAI/Codex/bin/codex.exe'

# ── GWR ───────────────────────────────────────────────────────
# The brochure site has two checkouts of one repo: the main one and the
# upgrade worktree.
#
#   gwr-brochure-website                Sprint-18/Development/S-16-GWSC-51
#   gwr-brochure-website-upgrade-may26  Features/Sprint-19/Development/GWSC-136
#
# The old aliases hardcoded the worktree, so reaching the main checkout meant
# typing the full path and retargeting them took a commit (acbc053, "point
# the brochure aliases at the upgrade worktree"). A path that changes should
# be an argument. Every name below still means the worktree when called bare,
# so nothing about today's muscle memory changes; `main` is the new part.
#
# Everything except cdg/gcd/gcr runs in a subshell, so your shell stays where
# it was — `rlb` used to leave you parked in src/rendering, three levels from
# where you started, after the build was over.

GWR_ROOT=/mnt/c/GWR
GWR_UP=$GWR_ROOT/gwr-brochure-website-upgrade-may26
GWR_MAIN=$GWR_ROOT/gwr-brochure-website

_gwr_root() {
  case ${1:-up} in
    up|u)   print -r -- $GWR_UP ;;
    main|m) print -r -- $GWR_MAIN ;;
    *) print -ru2 "gwr: unknown checkout '$1' — use 'up' or 'main'"; return 1 ;;
  esac
}

alias cdg="cd $GWR_ROOT"
gcd() { cd "$(_gwr_root ${1-})" || return; }                 # cd to a checkout
gcr() { cd "$(_gwr_root ${1-})/src/rendering" || return; }   # ...to src/rendering

gn() { ( cd "$(_gwr_root ${1-})" && nvim . ); }
gc() { ( cd "$(_gwr_root ${1-})" && claude ); }

# npm wrapper. Nothing here touches npm's stdout, and that is the whole
# point: Windows node under WSL1 cannot use a WSL pipe as its stdout —
# `npm run lint | grep error`, the obvious thing to do with a lint run, dies
# with `Error: open EISDIR` before npm starts — and redirecting it to a file
# instead (either side of the mount, /tmp or /mnt/c) produced no output at
# all. Only the pane's own terminal works. So output goes straight through,
# exactly as the old aliases did.
#
# The log is tmux's job instead. pipe-pane copies what the *pane* prints, so
# npm keeps the terminal and the capture costs it nothing. The log is raw
# terminal output (escape sequences and CRs included), which is fine for
# `rg -i error` and outlives the scrollback. Outside tmux there is simply no
# log and the command runs bare.
_gwr_npm() {
  emulate -L zsh
  local root=$1 script=$2 rc
  local log=${TMPDIR:-/tmp}/gwr-${script//[^a-zA-Z0-9]/_}.log
  if [[ -n $TMUX ]]; then
    : > "$log"
    tmux pipe-pane -o -t "$TMUX_PANE" "cat >> ${(q)log}"
  fi
  ( cd "$root/src/rendering" && npm run "$script" )
  rc=$?
  if [[ -n $TMUX ]]; then
    tmux pipe-pane -t "$TMUX_PANE"
    print -ru2 "── exit $rc · log: $log"
  fi
  return $rc
}

glint()  { _gwr_npm "$(_gwr_root ${1-})" lint  || return; }
gbuild() { _gwr_npm "$(_gwr_root ${1-})" build || return; }
rlb()    { glint "${1-}" && gbuild "${1-}"; }

# The dev server stays fully interactive — no redirect. You need live output
# and Ctrl-C has to reach it.
gwr() { ( cd "$(_gwr_root ${1-})/src/rendering" && npm run start:connected_onpremise_ssl ); }
