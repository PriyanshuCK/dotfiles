# DX review — 2026-12-06 (rev 2)

Rev 2 is rewritten around the machine where the work actually happens: Arch
on WSL1, in tmux, in Alacritty, in `/mnt/c/GWR`. I reached it at
192.168.1.107 and examined it directly. The Mac findings from rev 1 still
hold; several of them are **worse** on WSL, and one of them is total.

Dropped at your request: atuin's sync (§7.1 explains what atuin is and why
you can skip it), §3.1 bootstrap, §3.3 Tailscale-on-Windows, §3.4 `os`
auto-up. §3.3 is replaced by §6.4, which solves the same DHCP problem with
no VPN and nothing installed on the office laptop.

Added at your request: §3 is now a full alias rewrite, §4 explains the
sessionizer you have never used and why it was useless to you, and §2 is
re-cut so you can see exactly which git settings can touch your working tree
and which cannot.

---

## Part 0 — Broken right now

### 0.1 On WSL, shell history does not exist

This is the finding. Not "small", not "misconfigured" — absent.

```
$ zsh -ic 'print "HISTFILE=[$HISTFILE] HISTSIZE=$HISTSIZE SAVEHIST=$SAVEHIST"'
HISTFILE=[] HISTSIZE=30 SAVEHIST=0

$ ls ~/.zsh_history
No such file or directory

$ zsh -ic 'fc -l -5'
zsh:fc:1: no such event: 0
```

`HISTFILE` is **empty**, `SAVEHIST` is **0**, and there is no history file
anywhere in `$HOME`. macOS gets away with it because `/etc/zshrc` sets
`HISTFILE`/`HISTSIZE`/`SAVEHIST` behind your back. Arch ships no
`/etc/zsh/zshrc` at all — its only system file is:

```
$ cat /etc/zsh/zprofile
emulate sh -c 'source /etc/profile'
```

So nothing sets history, and your `.zshrc` does not either. On the box where
almost all of your work happens:

- **`Ctrl-R` has never found anything.** There is nothing to find.
- Up-arrow reaches back **30 commands**, in the current shell only.
- Closing the pane destroys all of it.
- Ten months of work: zero commands retained.

There is an irony here worth noticing: Claude Code on that box keeps
`~/.claude/history.jsonl`. The agent remembers your commands. Your shell
does not.

**And this explains your aliases.** `cdg`, `gn`, `gc`, `rlb`, `gwr` exist
because you cannot recall a command you ran yesterday, so you promoted five
of them to permanent names and committed them to a git repository. Your
alias list is a workaround for a missing history file. The Mac tells the same
story from the other side: 242 `cd` and 106 `clear;` in 1013 lines — you
retype because recall does not work.

Fix is six lines (§5.1). Nothing else in this document comes close.

### 0.2 Neither machine has any tab completion

`compinit` is never called, on either box.

```
$ zsh -ic 'print ${+functions[compdef]}; print ${#_comps}'
0
0
```

So `git switch <TAB>`, `npm run <TAB>`, `pacman -S <TAB>`, `--vers<TAB>` all
do nothing. One `compinit` yields **1722** completions.

This bites you specifically and hard, because your branches are named:

```
Features/Sprint-19/Development/GWSC-136
Sprint-18/Development/S-16-GWSC-51
Sprint-17/Development/GWSC-39
```

You are typing those by hand, with no history (§0.1) and no completion. And
`npm run <TAB>` would offer the 25 scripts in
`src/rendering/package.json` — `start:connected_onpremise_ssl`,
`graphql:update_onpremise`, `jss:deploy_onpremise` — which is exactly the set
of strings nobody should ever type twice.

It is also why fzf feels thin: fzf registers its own completions through
`compdef` and guards on it —

```sh
# fzf --zsh, line 602
if ! zmodload -F zsh/parameter p:functions 2>/dev/null || ! (( ${+functions[compdef]} )); then
```

— so `ssh <TAB>`, `kill <TAB>`, `export <TAB>` were silently skipped on both
machines.

### 0.3 `EDITOR` and `VISUAL` are unset on both machines

`git commit` with no `-m`, `git rebase -i`, `git config --edit` → BSD `vi`. I
tripped it by accident during the review: `starship config` dropped me into
vi. You run nvim constantly and it is wired into the one place it is not.

### 0.4 `~/.local/bin` is on `PATH` only in interactive shells — which breaks the shims' whole purpose

`zsh/.zshrc:10` sets `path`. `.zshenv` does not. Measured on WSL:

```
$ zsh -c  'print -l $path'      # non-interactive
/usr/local/sbin /usr/local/bin /usr/bin

$ zsh -ic 'print -l $path'      # interactive
/home/priyanshu/.local/bin /home/priyanshu/.bun/bin /usr/local/sbin …
```

Consequences, measured:

```
$ zsh -c  'command -v delta >/dev/null && echo DELTA || echo cat'   # cat
$ zsh -ic 'command -v delta >/dev/null && echo DELTA || echo cat'   # DELTA
```

Your `core.pager` is `command -v delta >/dev/null && delta || cat`. So delta
works at your prompt and **silently degrades to `cat` everywhere else** — git
hooks, scripts, editor plugins, anything an agent runs. `cat` as a pager also
means no paging at all: a long `git log` dumps.

Your README says the shims are executables rather than aliases precisely
"so npm scripts, git hooks, and separate processes like starship can find
them — which aliases could never do." A git hook does not get
`~/.local/bin`. The rationale is right and the placement defeats it.

`delta` and `bat` **are** installed on WSL, as musl binaries in
`~/.local/bin` (0.26.1 — the exact bat your README pins to delta 0.23), and
`bat --list-themes` does show `zed-onedark`. That part is correct and
working. One line moves `path=(…)` from `.zshrc` to `.zshenv` and makes it
correct everywhere.

### 0.5 ~~Five config files are hand-made copies~~ — **retracted, I was wrong**

Rev 2 claimed six files across the two machines were hand-made copies rather
than stow symlinks, and called it the repo's worst invariant failure. **That
was wrong. Every file on both machines is correctly stowed.** The finding was
an artefact of a bad test, and it is retracted in full.

The bad test was `[ -L "$p" ]` on the file itself. That misses stow's **tree
folding**: when every file in a directory belongs to one package, stow links
the *directory* instead of each file inside it. So `~/.config/fzf` is a
symlink to `dotfiles/fzf/.config/fzf`, and `~/.config/fzf/fzfrc` — reached
*through* that link — is the repo's own file and is not itself a symlink.
`-L` says "not a symlink", `diff` says "identical", and both are true while
the conclusion drawn from them is false.

The cost of that mistake was real: acting on it, `rm ~/.config/fzf/fzfrc`
deleted the repo's file (recovered with `git restore`, content verified
against a copy). Five more deletions were queued for the WSL box.

The correct test compares **inodes**, so it is indifferent to how stow got
there — file symlink, folded directory, anything:

```sh
#!/bin/sh
# Same inode = stow reached it. Different inode but identical content = a
# real copy that will drift. Different content = already drifted.
cd "$HOME/dotfiles" || exit 1
ino() { ls -Li "$1" 2>/dev/null | awk '{print $1}'; }
for pkg in "$@"; do
  [ -d "$pkg" ] || continue
  find "$pkg" -type f | while IFS= read -r f; do
    rel=${f#"$pkg"/}; live="$HOME/$rel"
    if   [ ! -e "$live" ];        then printf "ABSENT  %s\n" "$rel"
    elif [ "$(ino "$f")" = "$(ino "$live")" ]; then printf "OK      %s\n" "$rel"
    elif cmp -s "$f" "$live";     then printf "COPY    %s\n" "$rel"
    else                               printf "DRIFTED %s\n" "$rel"
    fi
  done
done
```

Run against every package on both machines:

```
Mac:  58 files   ->  58 OK,  0 COPY,  0 DRIFTED
WSL:  45 files   ->  45 OK,  0 COPY,  0 DRIFTED
```

So there is **no work to do here**, and the README's stow discipline has in
fact held since the starship incident. This script is worth keeping as the
first check in `dot doctor` (§6.1) — it is the version that would have told
me I was wrong before I deleted anything.

### 0.6 fzf is running on `find`

No `FZF_DEFAULT_COMMAND` on either box, so `Ctrl-T`/`Alt-C` use fzf's `find`
fallback and honour no `.gitignore`. Measured on the Mac in `artha`: **60,021
entries in 0.70 s** against **700 in 0.02 s** for `fd`. On WSL this is much
worse than the Mac number, because every stat crosses DrvFs — and `/mnt/c/GWR`
contains a 34 MB zip, `DB Snapshots`, and `node_modules` trees.

`fd` and `rg` are installed on both machines (`/usr/bin/fd`, `/usr/bin/rg` on
WSL) and referenced by nothing in the repo.

---

## Part 1 — The magic, fitted to how you actually work

I found your live tmux session:

```
$ tmux ls
0: 1 windows (created Sun Dec  6 12:28:19 2026) (attached)
0:1 zsh [/mnt/c/GWR] zsh
```

One session, named `0` (so it was made by a bare `tmux`, not by the
`-s main` in your Alacritty args), **one window, one pane**. You have
vim-style pane navigation, pane resizing, and `|`/`-` split bindings, and you
use none of them. tmux is doing one job for you: being a terminal that
survives.

That is a completely reasonable way to use tmux, and it changes what I
recommend. Splits and windows are not the answer — you have decided against
them twice over. **Popups are**, because a popup gives you a second thing on
screen without asking you to manage a layout.

### 1.1 tmux popups — you are on 3.6a and using none of it

`display-popup` floats a window over whatever you are doing and vanishes when
the command exits. No split to close, no window to clean up, no layout to
think about. It fits one-window usage perfectly.

- `<prefix> g` → lazygit over the current pane's directory, from anywhere
- `<prefix> Enter` → a scratch shell in the current directory
- `<prefix> f` → the project picker (§4)

`<prefix> g` is the one you will feel. Right now reaching lazygit means
`lg`, which takes over your only pane, and whatever was running in it is
where you left it. As a popup, git is a glance.

**One conflict to know about.** Do not bind `M-Enter` in the root table. Your
Alacritty configs — both of them — send `\u001B\r` on Shift+Return, which is
`M-Enter` on the wire. Use `<prefix> Enter`.

### 1.2 Tab completion, and optionally `fzf-tab` on top

Once §0.2 is fixed, plain `compinit` already gives you `npm run <TAB>` over
all 25 scripts and `git switch <TAB>` over your branches. That is the bulk
of the win and it is zsh's own built-in — no third party.

`fzf-tab` is the layer that makes each of those a previewed fuzzy picker, and
it is the change someone watching would ask about.
`git switch <TAB>` lists your branches with each one's recent commits in a
preview pane. `npm run <TAB>` lists all 25 scripts. `cd <TAB>` shows an
`eza --tree` of each candidate.

Given branch names where the only distinguishing part is the last 8
characters, a previewed picker is not a convenience, it is the difference
between knowing and guessing.

It is also the only recommendation in this document with no signed-package
option on Arch — see §5.2, where I have moved it out of the required set for
that reason.

### 1.3 `zsh-autosuggestions` — your own history as ghost text

Grey completion ahead of the cursor, `→` to accept. Meaningless today on WSL
because there is no history (§0.1); transformative the day after §5.1 lands.
Style it `fg=8` so it lands on the same `brightblack` your tmux bar uses.

### 1.4 `rgf` — search every line, land on the line

`rg` reloading into `fzf` on every keystroke, `bat` previewing the hit with
the match centred, `Enter` opening nvim at that exact line. You own all four
binaries and have no glue between them. Verified against your fzf (0.67 Mac /
0.72 WSL). Code in §5.3.

---

## Part 2 — git, cut by what it can touch

You asked specifically whether this is safe on an office laptop — whether
anything here could change code or run a git command without you noticing.
Good question, and the answer is: most of it cannot, and I have moved the
four settings that *can* into their own tier so you can decide on each one
rather than on the block.

Current state, for context: `git/.config/git/config` is 30 lines, all of them
delta colours. Not one behavioural setting and **not one alias**.

### 2A — Presentational only. Cannot change a file, a ref, or a command.

These change what git *prints*. Nothing else. Safe to paste in full.

```ini
[init]
	defaultBranch = main
[merge]
	conflictStyle = zdiff3           # conflict markers also show the common ancestor
[diff]
	algorithm = histogram            # markedly better hunks than myers
	colorMoved = default             # moved code is a third colour, not add+delete
	colorMovedWS = allow-indentation-change
	mnemonicPrefix = true            # i/ w/ c/ instead of a/ b/
	renames = copies
[branch]
	sort = -committerdate            # `git branch` newest first
[tag]
	sort = version:refname
[column]
	ui = auto
[log]
	date = human
[status]
	showUntrackedFiles = all
[commit]
	verbose = true                   # shows the diff in the commit-message buffer
[help]
	autocorrect = prompt             # asks; never runs a different command
[fetch]
	prune = true                     # prunes stale remote-tracking refs, not branches
	pruneTags = true
[rerere]
	enabled = true                   # records your conflict resolutions and replays
                                         # them into the worktree — does NOT stage them
```

**`diff.colorMoved` is the one to notice.** It pairs with the delta work you
already did: a refactor stops rendering as a wall of red and green and starts
rendering as *moved*. Given how much care went into delta's palette, this is
the missing half of it.

**`rerere.enabled` without `autoUpdate`** is the deliberate choice for your
situation. It replays a resolution you have already made once into the
working tree, and then leaves the hunk unstaged so you still look at it and
still type `git add`. I have **omitted `rerere.autoUpdate`** from rev 1 for
exactly the reason you raised: `autoUpdate` marks replayed resolutions as
resolved for you, which is a silent resolution on a shared office branch.

### 2B — Behavioural. **Verdict: skip all of it.**

You asked whether to skip all of 2B. Yes — skip every setting in this
section. I had already argued against four of the five individually; asked to
judge the block, the answer is the same for the fifth. None of them buys you
anything you cannot get by typing the longer command deliberately, and each
one trades that for an action you did not ask for on an office repo.

One setting moves *out* of here and into 2A instead, because it only ever
makes git do **less**:

```ini
[pull]
	ff = only
```

`git pull` currently guesses — merge by default. `ff = only` makes it refuse
whenever the remote has moved and you have local commits, so you choose
`git pull --rebase` or `git pull --no-ff` consciously each time. Honest
warning: on an active sprint branch you will hit that refusal **often**, and
the fix is typing one more flag. That friction is the feature, and it is the
only setting in this document that makes git more conservative than it is
today — but if you find it tiresome after a week, remove it and nothing else
changes.

For the record, here is what each skipped setting would have done.

```ini
[push]
	autoSetupRemote = true
```
On the first `git push` of a new branch, creates the upstream branch instead
of erroring. It only ever runs when you type `git push` — but on the GWR
remote it means a branch you may have meant to keep local gets published on a
reflex push. **Skipped.** The error it removes is one you want.

```ini
[rebase]
	autoStash = true
```
Stashes your dirty working tree before a rebase and pops it after. This
*does* touch your working tree. Your main checkout currently has **30
uncommitted files**; if the pop conflicts, that work is sitting in a stash
rather than in your tree, and the message saying so is easy to scroll past.
**Skipped**, and most firmly of the five, given 30 dirty files.

```ini
[rebase]
	updateRefs = true
```
When you rebase, any other branch pointing into the rebased range moves with
it. Excellent for stacked branches, and precisely "a git command did
something I did not realise" if you are not stacking. **Skipped.**

```ini
[pull]
	rebase = true
```
Changes `git pull` from merge to rebase. Not silent — but it rewrites your
local commits, and on a shared branch that is a different kind of day.
**Skipped** in favour of `pull.ff = only` above.

Also **dropped from rev 1** on the same grounds: `core.fsmonitor` (spawns a
background daemon, and on WSL1/DrvFs it is a bad fit anyway),
`git maintenance start` (registers a scheduled job that runs git in the
background on a work laptop), and the `nuke` alias (`reset --hard && clean -fd`
has no business having a short name).

### 2C — Aliases

```ini
[alias]
	s   = status --short --branch
	l   = log --oneline --graph --decorate -20
	ll  = log --graph --pretty=format:'%C(auto)%h%d %s %C(dim)%an, %ar'
	last = show --stat
	amend = commit --amend --no-edit
	fixup = commit --fixup
	unstage = restore --staged
	brs = branch --sort=-committerdate \
	      --format='%(HEAD) %(color:yellow)%(refname:short)%(color:reset) %(contents:subject) %(color:dim)%(committerdate:relative)'
	wt  = worktree
	wtl = worktree list
```

`git brs` is worth having on day one: with your branch names, a plain
`git branch` is a column of near-identical strings, and `brs` puts the
subject and the age beside each.

### 2D — Identity: office address as the default, safely

Your two machines carry two identities:

| | user.email |
|---|---|
| Mac | `84620013+PriyanshuCK@users.noreply.github.com` |
| WSL | `priyanshu.sharma1@q3tech.com` |

You want the office address to stay the default on the office laptop. Keep
it — and note you have already met this problem and solved it by hand:

```
$ cd ~/dotfiles && git config --local --get-regexp '^user\.'
user.name   Priyanshu Sharma
user.email  84620013+PriyanshuCK@users.noreply.github.com
```

A repo-local override, set manually, so your 66 dotfiles commits all carry
the personal address even though the machine's default is the work one. That
works, and it is one `git config` you have to remember for every personal
repo you ever clone there. `includeIf` makes it automatic, and the directory
split on that box is unusually clean — work lives on the Windows drive,
personal lives in `$HOME`:

```ini
# ~/.gitconfig on the WSL box — office address is the default, as you want
[user]
	name = Priyanshu Sharma
	email = priyanshu.sharma1@q3tech.com
[core]
	autocrlf = input
	fileMode = false

# ...and anything under $HOME is personal. /mnt/c/GWR is not under $HOME,
# so work repos never match this and keep the default above.
[includeIf "gitdir:~/"]
	path = ~/.gitconfig-personal
```
```ini
# ~/.gitconfig-personal
[user]
	email = 84620013+PriyanshuCK@users.noreply.github.com
```

Tested on that box, with a repo in each location:

```
/home/personal-repo    -> 84620013+PriyanshuCK@users.noreply.github.com
/mnt/GWR/work-repo     -> priyanshu.sharma1@q3tech.com
```

A trailing `/` on a `gitdir:` pattern means "and everything below", and later
includes win over earlier settings — which is why the `[user]` block must come
first. Once this is in, you can drop the manual `--local` override in
`~/dotfiles`; it will keep working either way.

Two smaller notes on that box:

- `credential.helper = store` is configured and writes credentials in
  **plaintext** to `~/.git-credentials`. No such file exists yet — you are
  authenticating over SSH — so this is latent, not live. `cache` or nothing
  is the safer setting.
- `/mnt/c/GWR/office-wsl` is an SSH private key on the Windows drive. The
  DrvFs mount has `metadata`, so the `600` is real *for WSL* — but any
  Windows process reads `C:\GWR\office-wsl` regardless. It belongs in
  `~/.ssh`.

## Part 3 — The aliases, rewritten

Current WSL set:

```zsh
alias cdg="cd /mnt/c/GWR/"
alias gn='cd /mnt/c/GWR/gwr-brochure-website-upgrade-may26 && nvim .'
alias gc='cd /mnt/c/GWR/gwr-brochure-website-upgrade-may26 && claude'
alias rlb='cd /mnt/c/GWR/gwr-brochure-website-upgrade-may26/src/rendering && npm run lint && npm run build'
alias gwr='cd /mnt/c/GWR/gwr-brochure-website-upgrade-may26/src/rendering && npm run start:connected_onpremise_ssl'
```

Four defects, in order of how often they cost you something:

1. **They hardcode one of two checkouts.** You have both a main checkout and
   the upgrade worktree:

   ```
   gwr-brochure-website                  Sprint-18/Development/S-16-GWSC-51     30 dirty
   gwr-brochure-website-upgrade-may26    Features/Sprint-19/Development/GWSC-136  0 dirty
   ```

   All four aliases point at the worktree. Reaching the main checkout means
   typing the full path, and retargeting them took a commit — `acbc053`,
   *"point the brochure aliases at the upgrade worktree"*. A path that
   changes should be an argument, not a commit.

2. **They leave your shell somewhere else.** `rlb` parks you in
   `src/rendering`, three levels from where you started, after the build is
   over. `gwr` too. A command that is not about moving should not move you.

3. **`rlb`'s output cannot be piped.** Your own README: *"Windows npm crashes
   with `EISDIR` when its stdout is a WSL pipe (`npm run lint | grep …`).
   Redirect to a file instead."* So `rlb | grep error` — the obvious thing to
   do with a lint run — crashes. The wart is documented and then left in the
   alias.

4. **`gc` and `cl` both reach Claude**, by different routes, and `gc` is
   muscle memory for `git commit` for most of the world.

The rewrite keeps every name you already know, so there is nothing to
relearn, and a bare `gn` / `rlb` / `gwr` still means the upgrade worktree
exactly as today. The only new thing is that each takes an optional
`main`/`up`.

```zsh
# ── GWR ───────────────────────────────────────────────────────
# The brochure site has two checkouts of one repo: the main one and the
# upgrade worktree. The old aliases hardcoded the worktree, which is why
# retargeting them was a commit (acbc053). Here the checkout is an argument
# that defaults to the worktree, so today's muscle memory is unchanged and
# the other checkout costs four letters instead of a full path.
#
# Everything but `cdg`/`gcd` runs in a subshell, so your shell stays where
# it was — `rlb` used to leave you parked in src/rendering.

GWR_ROOT=/mnt/c/GWR
GWR_UP=$GWR_ROOT/gwr-brochure-website-upgrade-may26
GWR_MAIN=$GWR_ROOT/gwr-brochure-website

_gwr_root() {
  case ${1:-up} in
    up|u)   print -r -- $GWR_UP ;;
    main|m) print -r -- $GWR_MAIN ;;
    *) print -ru2 "gwr: unknown checkout '$1' (use up or main)"; return 1 ;;
  esac
}

alias cdg="cd $GWR_ROOT"
gcd() { cd "$(_gwr_root ${1-})" || return; }                  # cd to a checkout
gcr() { cd "$(_gwr_root ${1-})/src/rendering" || return; }     # ...to src/rendering

gn() { ( cd "$(_gwr_root ${1-})" && nvim . ); }
gc() { ( cd "$(_gwr_root ${1-})" && claude ); }

# npm wrapper. Windows npm dies with EISDIR when its stdout is a WSL pipe, so
# stdout goes to a file and a background `tail -f` echoes it: live output, no
# pipe on npm's stdout, and a log that survives the scrollback so you can
# `rg -i error` it after the fact instead of re-running the build.
_gwr_npm() {
  emulate -L zsh
  local root=$1 script=$2
  local log=${TMPDIR:-/tmp}/gwr-${script//[^a-zA-Z0-9]/_}.log
  : > "$log"
  tail -f "$log" & local tp=$!
  ( cd "$root/src/rendering" && npm run "$script" > "$log" 2>&1 )
  local rc=$?
  sleep 0.3; kill $tp 2>/dev/null; wait $tp 2>/dev/null
  print -ru2 "── exit $rc · log: $log"
  return $rc
}

glint()  { _gwr_npm "$(_gwr_root ${1-})" lint; }
gbuild() { _gwr_npm "$(_gwr_root ${1-})" build; }
rlb()    { glint "${1-}" && gbuild "${1-}"; }

# The dev server stays fully interactive — no redirect, you need live output
# and Ctrl-C to reach it.
gwr() { ( cd "$(_gwr_root ${1-})/src/rendering" && npm run start:connected_onpremise_ssl ); }
```

So: `rlb` is unchanged in meaning, `rlb main` is new, `rlb | grep error`
stops crashing, and your shell no longer moves.

### 3.1 `gch`, the branch switcher

Today:

```zsh
gch() {
  local branch
  branch=$(git branch -a | grep -v HEAD | sed 's/remotes\/origin\///' | sort -u | fzf --height=40% --prompt="checkout: ")
  [ -n "$branch" ] && git checkout $(echo "$branch" | xargs)
}
```

- **No preview.** With `Features/Sprint-19/Development/GWSC-136` versus
  `Sprint-18/Development/S-16-GWSC-51`, the name alone does not tell you
  which is which. This is the single biggest miss in the function.
- `git checkout` of a branch that is checked out in your other worktree
  fails with git's own message. **You have a worktree. This will happen.**
- `git branch -a | sed` + `xargs` to trim is fragile; `for-each-ref` gives
  you clean names directly and lets you sort by date.

```zsh
# ── BRANCH SWITCHER ───────────────────────────────────────────
# Previewed, because with names like Features/Sprint-19/Development/GWSC-136
# the branch name is not the information — the last few commits are. Newest
# first. Refuses rather than fails when the branch is live in the other
# worktree, which is a thing that happens here.
gch() {
  emulate -L zsh
  local branch wt top
  branch=$(
    git for-each-ref --sort=-committerdate --format='%(refname:short)' \
        refs/heads refs/remotes/origin \
      | sed 's#^origin/##' \
      | awk '$0 != "HEAD" && !seen[$0]++' \
      | fzf --height=60% --reverse --prompt='switch: ' \
            --preview 'git log --oneline --decorate --color=always -15 {1} --' \
            --preview-window='down,55%,border-top'
  ) || return
  [[ -n $branch ]] || return

  wt=$(git worktree list --porcelain \
       | awk -v b="refs/heads/$branch" '/^worktree /{w=$2} /^branch /{if ($2==b) print w}')
  top=$(git rev-parse --show-toplevel 2>/dev/null)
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
```

`${wt:A}` resolves both sides to real paths before comparing, which matters
here: `git worktree list` reports
`/mnt/c/gwr/gwr-brochure-website/...` in lowercase while the directory on
disk is `/mnt/c/GWR/`. DrvFs is `case=off` so both work, but a string
compare would not.

### 3.2 `ls` has no companions

```zsh
alias ls="eza --color=always --long --git --no-filesize --icons=always --no-time --no-user --no-permissions"
```

A deliberate, good-looking minimal `ls`: name, git status, icon. But it is
the only one you have, so there is no way to ask "how big" or "when did I
last touch this" without typing eza flags by hand.

```zsh
alias ll="eza --long --git --icons=always --group-directories-first"   # the full story
alias la="eza --long --git --icons=always --all --group-directories-first"
alias lt="eza --tree --level=3 --icons=always --git-ignore"            # structure, no node_modules
```

### 3.3 Small things

- `cl`/`oc`/`cx`/`ccc`/`ccr` are fine and the recursive-alias trick is neat.
- `lg()` is the best-engineered function in the repo. One gap: if lazygit
  dies on a signal rather than exiting, the `pane-colours[3]` remap is never
  unset and that pane keeps the brown yellow until you reset it. `trap`
  closes it.
- `/mnt/c/GWR/:q` is a 6 KB file created by typing `:q` at a shell prompt.
  Harmless; you may want it gone.

---

## Part 4 — The sessionizer: withdrawn

You asked two things: whether it would let you reach the Win box's sessions
from the Mac, and how it helps if you only ever work on one project. The
first answer is yes-and-you-already-have-that; the second answer breaks my
recommendation, so I am withdrawing it.

**Reaching the Win box's sessions from the Mac — you already do.** A tmux
*server* lives on the machine running it; `win` does
`ssh -t winbox "tmux -u new -A -s main"`, which attaches a client on the Mac
to the WSL box's server. Checked live:

```
$ tmux ls
0: 1 windows (created Sun Dec  6 12:28:19 2026) (attached)
$ tmux list-clients -F '#{client_name} -> session #{client_session}'
/dev/tty2 -> session 0
```

One client — the Alacritty at the desk. Run `win` and you get a second
client on the same server, which is exactly what your README describes. So
any session created over there is reachable from the Mac already, with or
without a sessionizer. (`switch-client` moves only the client that ran it, so
the two can sit on different sessions of the same server without fighting.)

**But the argument I built for it does not hold.** In rev 2 I claimed the
payoff was running both checkouts' dev servers at once. I checked the
scripts, and they cannot:

```
gwr-brochure-website                 ssl-proxy --source 3001 --target 3000
gwr-brochure-website-upgrade-may26   ssl-proxy --source 3001 --target 3000
```

Different hostnames and certs, **identical ports**. Two
`start:connected_onpremise_ssl` runs collide on 3000 and 3001. So the one
concrete benefit I offered was wrong.

Combined with "I never use any other project", the sessionizer has no real
job here. Its whole value is *switching between projects without losing
state*, and you have one project and one place to put it. **Drop §4. Leave
`bind f` as it is, or unbind it** — an unused binding costs nothing, but so
does removing it.

What I would keep from this section is only the popup form of `bind f`
(§5.5), and only because `tmux neww` leaves a stray window behind whenever
you press Escape out of the picker. That is a bug fix, not a workflow.

**What is actually worth noticing instead.** Your `gwr` dev server takes over
your only pane, which is presumably why `nvim-local/gwr.lua` exists —
`<space>gwr` runs it in nvim's floating terminal so you can still edit. That
is a genuinely clever workaround, and it has one cost: the dev server dies
with nvim. If you ever find that annoying, the fix is one tmux window
(`<prefix> c`), not a session manager.

## Part 5 — Code

Order matters in two places: **`compinit` must come before
`eval "$(fzf --zsh)"`**, or fzf skips its completions again; and
**fast-syntax-highlighting must be sourced last**, because it wraps every
widget defined before it.

### 5.1 `zsh/.zshrc` — history, the one that matters most

```zsh
# ── HISTORY ───────────────────────────────────────────────────
# Neither machine had working history. macOS /etc/zshrc quietly sets
# HISTFILE/HISTSIZE=2000/SAVEHIST=1000, so the Mac kept 1000 lines of which
# 276 were unique. Arch ships no /etc/zsh/zshrc at all, so on the WSL box
# HISTFILE was empty and SAVEHIST was 0: no history file existed, Ctrl-R had
# never found anything, and up-arrow reached back 30 commands in the current
# shell only. Setting these here rather than relying on the OS is the whole
# point of a shared .zshrc.
HISTFILE="$HOME/.zsh_history"
HISTSIZE=200000
SAVEHIST=200000
setopt EXTENDED_HISTORY       # timestamp and duration per entry
setopt SHARE_HISTORY          # every pane sees every other pane's commands
setopt HIST_IGNORE_ALL_DUPS   # one copy of each; 73% of the Mac's file was dupes
setopt HIST_IGNORE_SPACE      # a leading space keeps a command out of history
setopt HIST_REDUCE_BLANKS
setopt HIST_VERIFY            # !! expands onto the line instead of just running
```

### 5.2 `zsh/.zshrc` — completion and plugins

```zsh
# ── COMPLETION ────────────────────────────────────────────────
# compinit was never called on either machine, so there were zero
# completions — and fzf silently skipped its own (ssh/kill/export), which it
# registers through compdef. MUST run before `fzf --zsh` below.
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

zstyle ':completion:*' menu no                    # fzf-tab draws the menu
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}' 'r:|[._-]=* r:|=*'
zstyle ':completion:*' use-cache on
zstyle ':completion:*' cache-path "${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompcache"
zstyle ':completion:*:descriptions' format '[%d]'
zstyle ':completion:*:git-checkout:*' sort false  # keep git's own ordering

# ── PLUGINS ───────────────────────────────────────────────────
# Two third-party plugins, both installed as signed distro/brew packages
# rather than cloned — see the note below this block on why that matters on
# a work laptop. Sourced with a guard so one shared .zshrc serves a box that
# has them and a box that does not.
for _p in \
  /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
  /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh
do [[ -r $_p ]] && { source $_p; break }; done
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'            # brightblack, as the tmux bar
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
```

...and at the **very end** of `.zshrc`, after the zoxide init, because it
wraps every widget defined before it:

```zsh
for _p in \
  /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
do [[ -r $_p ]] && { source $_p; break }; done
```

#### What these are, and whether they are safe

You asked directly, so: **yes, this installs new third-party software**, and
it runs inside every interactive shell you open. That deserves a straight
answer rather than a star count.

| | what it does | how to install | provenance |
|---|---|---|---|
| `zsh-autosuggestions` | grey ghost text from your history; `→` accepts | `pacman -S zsh-autosuggestions` / `brew install zsh-autosuggestions` | `zsh-users` org, Arch **`extra`** repo |
| `zsh-syntax-highlighting` | colours the command line as you type; an unknown command goes red before you press Enter | `pacman -S zsh-syntax-highlighting` / `brew install zsh-syntax-highlighting` | `zsh-users` org, Arch **`extra`** repo |

Both are in Arch's **official `extra` repository** — I checked on your box —
so on the WSL machine they arrive as signed packages through `pacman`, with
the distro's review and update path, and nothing is cloned from GitHub. Both
are maintained by the `zsh-users` organisation, which is as close to
"official" as zsh plugins get.

**Three changes from rev 2, all in the safer direction:**

1. **I dropped the `zplug` clone-on-first-run function.** It cloned from
   GitHub unpinned, and `zplugs-update` ran `git pull` across all of it. On an
   office laptop, shell code that fetches and auto-updates itself from the
   internet is the wrong default, however convenient. Distro packages instead.
2. **I swapped `fast-syntax-highlighting` for `zsh-syntax-highlighting`.**
   The original `zdharma` organisation was deleted by its maintainer in 2021;
   `zdharma-continuum` is a community salvage of it, and it is **not** in
   Arch's official repos — AUR only. `zsh-users/zsh-syntax-highlighting` is
   slower on very long lines and I have never once noticed.
3. **I pulled `fzf-tab` out of the required set.** This is the one I called
   the headline magic, and it is the one with no signed-package option:
   not in Arch's official repos, AUR or git clone only. So it is a real
   decision rather than a free win. My suggestion: do everything else first,
   and add `fzf-tab` later if `git switch <TAB>` on a 1722-completion shell
   still feels like it needs a preview pane. If you do want it, vendor it at
   a pinned commit rather than tracking its default branch:

   ```sh
   git clone --depth 1 https://github.com/Aloxaf/fzf-tab ~/.local/share/zsh/fzf-tab
   git -C ~/.local/share/zsh/fzf-tab rev-parse HEAD   # record this; never pull
   ```

   Then source it after `compinit` and before the highlighting, and add the
   `fzf-preview` zstyles from rev 2. On the Mac `brew install fzf-tab` does
   exist, if you would rather have it there only.

Plain `compinit` (§5.2) is the part that does the heavy lifting here, and it
is zsh's own built-in — no third party at all. If you want to stop after
that, you still get `npm run <TAB>` and `git switch <TAB>`, which is most of
the win.

### 5.3 `zsh/.zshrc` — fzf, and live grep

```zsh
# ── FZF ───────────────────────────────────────────────────────
# fzf had no FZF_DEFAULT_COMMAND, so Ctrl-T used its `find` fallback and
# honoured no .gitignore: 60,021 entries in 0.70s against 700 in 0.02s for
# fd. fd and rg were installed on both machines and referenced by nothing.
export FZF_DEFAULT_COMMAND='fd --type f --type l --hidden --follow --exclude .git'
export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
export FZF_ALT_C_COMMAND='fd --type d --hidden --follow --exclude .git'
export FZF_CTRL_T_OPTS="--preview 'bat --style=numbers --color=always --line-range=:300 {} 2>/dev/null || eza --tree --level=2 --color=always --icons=always {}' --preview-window=right,60%,border-left"
export FZF_ALT_C_OPTS="--preview 'eza --tree --level=2 --color=always --icons=always {}'"

# ── LIVE GREP → NVIM AT THE LINE ──────────────────────────────
# --hidden because the dotfiles repo is entirely dotfiles and rg skips those.
rgf() {
  emulate -L zsh
  local hit rgcmd='rg --column --line-number --no-heading --color=always --smart-case --hidden --glob !.git'
  hit=$(
    : | fzf --ansi --disabled --height=90% --delimiter=: --prompt='rg> ' \
      --bind "start:reload:$rgcmd {q} || true" \
      --bind "change:reload:$rgcmd {q} || true" \
      --preview 'bat --color=always --style=numbers --highlight-line {2} {1}' \
      --preview-window 'right,60%,border-left,+{2}/3'
  ) || return
  [[ -n $hit ]] && nvim "${hit%%:*}" "+${${hit#*:}%%:*}"
}
```

### 5.4 `zsh/.zshenv` — PATH and EDITOR

```zsh
# PATH belongs here, not in .zshrc. In .zshrc it existed only for interactive
# shells, so `command -v delta` failed in git hooks, scripts and anything an
# agent ran — and core.pager quietly became `cat`. The shims in ~/.local/bin
# are executables rather than aliases precisely so non-interactive callers can
# find them; this is what makes that true.
typeset -U path PATH
path=("$HOME/.local/bin" "$HOME/.bun/bin" $path)

# nvim is the editor everywhere, including the callers that do not ask:
# git commit without -m, git rebase -i, crontab -e, `starship config`.
# Unset, every one of them opened BSD vi.
export EDITOR=nvim
export VISUAL=nvim
export MANPAGER='nvim +Man!'
export LESS='-R'
```

...and delete the `path=(…)` lines from `.zshrc`.

### 5.5 `tmux/.tmux.conf` — popups

```tmux
# ── Popups (tmux 3.2+; both boxes are on 3.6a) ────────────────
# A popup floats over the current window and disappears with the command: no
# split to close and no window to clean up, which is what makes it the right
# shape for a one-window workflow.

# lazygit over whatever you were doing, in that pane's directory. `lg` rather
# than `lazygit`, so the ANSI-3 remap and the WSL font zoom still apply.
bind g display-popup -E -w 90% -h 90% -d "#{pane_current_path}" -T " git " "lg"

# A scratch shell in the current directory. NOT M-Enter in the root table:
# both Alacritty configs send \u001B\r on Shift+Return, which is M-Enter.
bind Enter display-popup -E -w 80% -h 70% -d "#{pane_current_path}"

# The project picker, floating rather than in a throwaway window. `tmux neww`
# left a window behind whenever you cancelled out of it.
bind f display-popup -E -w 60% -h 50% -T " project " "~/.local/bin/tmux-sessionizer"

# Last session — you have `bind C-l last-window` for windows and nothing for
# sessions, and sessions are what the sessionizer makes.
bind Space switch-client -l
```

### 5.6 `starship.toml` — say which machine, and how long that took

Your explicit `format` has no `$hostname`, so a local Mac shell, a mosh into
`lifeos`, and an ssh into `winbox` all render an identical prompt. For
someone whose palette strategy is "ANSI names so the remote session inherits
the local terminal's colours", the remote session being visually identical to
the local one is a real hazard.

Remember that with an explicit `format`, a module you configure but do not
list **never renders** — you already hit that with `git_status`'s
`$ahead_behind` in `c825da5`.

```toml
format = "$hostname[$directory$git_branch$git_status]($style)$nodejs$cmd_duration$character"

[hostname]
ssh_only = true                      # silent locally, named over ssh and mosh
format = "[$hostname]($style) "
style = "bold bright-black"

[cmd_duration]
min_time = 2000                      # only speaks up when it was actually slow
format = "[$duration]($style) "
style = "bright-black"
```

`cmd_duration` is the one you will feel daily: a DrvFs build that took 90 s
says so, without you having had to remember to time it.

#### On the branch names — what `custom.ticket` was, and why it is withdrawn

You asked what that section was. Here is the idea, and then the retraction.

Your prompt renders the whole branch:

```
Features/Sprint-19/Development/GWSC-136
```

38 characters, of which the last 8 are the only part that differs between any
two of your branches. `Features/Sprint-19/Development/` is pure noise on
every prompt. starship's `git_branch.truncation_length` cannot help: it
truncates from the *left*, keeping `Features/Sprint-19/D…` and throwing away
the ticket — exactly backwards.

A starship **custom module** is an escape hatch: you give it a shell command,
starship runs it each time it draws the prompt and prints the output as a
segment. The plan was to run `git branch --show-current | sed 's#.*/##'`,
which turns that branch into `GWSC-136`, and show that instead of
`$git_branch`.

**I could not make it work on your starship 1.24.2, so I am pulling it.** The
command is fine standalone:

```
$ sh -c "git branch --show-current | sed 's#.*/##'"
main
```

but inside a custom module it renders empty under every gating I tried
(`require_repo`, `when = "true"`, `when = "git rev-parse …"`), with both the
`$custom` and `${custom.ticket}` reference forms, with and without an
explicit `shell`:

```
$ starship timings
 custom.ticket  -  2ms  -   ""
```

My rev-2 snippet also had a plain bug independent of that: it never told you
to remove `$git_branch` from `format`, so had it rendered you would have seen
the long branch *and* the ticket. And the `when` key is a second subprocess,
not free — measured 11.6 ms per prompt with one, 22.8 ms with both on the
Mac, which on DrvFs becomes roughly 49 ms and 98 ms.

Shipping config I have not seen work is how your `~/.config/starship.toml`
symlink pointed at nothing for months and how `git_status`'s `$ahead_behind`
sat configured-but-unrendered until `c825da5`. So: withdrawn.

**The verified alternative, if the long branch bothers you.** Do it in
`bin/.local/bin/tmux-git-branch` — your own script, which already runs
out-of-band on the status interval and so costs the prompt nothing. One line:

```sh
if [ "$branch" = "HEAD" ]; then
    branch=$(git -C "$1" rev-parse --short HEAD 2>/dev/null)
else
    # Sprint branches are Features/Sprint-19/Development/GWSC-136; only the
    # last segment differs between them, so show just that.
    branch=${branch##*/}
fi
```

Tested:

```
~/dotfiles (branch main)                  ->  main
Features/Sprint-19/Development/GWSC-136   ->  GWSC-136
outside a repo                            ->  (empty, as before)
```

The catch is that your status bar is `off` by default, so this only shows
when you peek with `M-s`. Which means the honest recommendation is: take
`$hostname` and `$cmd_duration` above, and leave the branch alone. It is 38
characters on a fullscreen terminal — ugly, not expensive.

## Part 6 — The WSL box specifically

### 6.1 `dot doctor` — starting with the check that would have caught my own error

Your README is three pages of hard-won invariants: the starship symlink, the
bat-cache/delta coupling, `local-wsl` shadowing `node` on a native box, the
Option key, "stow at most one `local-*`". Every one of them is currently
enforced by you remembering it — and §0.5 is a demonstration of what happens
when someone checks one of them with the wrong test.

Assertions worth having, each a one-liner:

- every stowed file shares an inode with its repo original (§0.5) — the
  inode test, not a `-L` test on the file, which is the mistake I made
- `bat --list-themes | grep -q zed-onedark` — catches a missing
  `bat cache --build`
- `delta` on `PATH` in a **non-interactive** shell — catches §0.4
- `~/.gitconfig` does not set `core.pager` — the README's invariant
- `HISTFILE` is non-empty and `SAVEHIST` > 0 — catches §0.1 ever returning
- exactly one `local-*` package stowed
- on WSL: no `/mnt/c/*` entries left on `PATH`
- on macOS: `option_as_alt` is set, or `M-a` silently dies

### 6.2 Version skew between the boxes

| | Mac | WSL |
|---|---|---|
| nvim | 0.11.5 | **0.12.2** |
| fzf | 0.67.0 | 0.72.0 |
| bat | 0.27.0 | 0.26.1 |
| tmux | 3.6a | 3.6a |

`lazy-lock.json` is tracked (good — `f4083bb`) and 32 plugins resolve on
both, so this is survivable. But a plugin pinned against nvim 0.12 APIs can
break on 0.11, and the breakage will look like a config bug. Worth bringing
the Mac to 0.12 just so the two agree.

`bat` 0.26.1 on WSL is deliberate and correct — it is the version your README
pins to delta 0.23, and `zed-onedark` is in its cache there. The Mac's 0.27
also works; I tested delta against it and it loads the theme cleanly, no
`[bat warning]`.

### 6.3 Your Alacritty launch line produces session `0`, not `main`

```toml
args = ["-d", "archlinux", "--cd", "/mnt/c/GWR", "--",
        "sh", "-c", "tmux attach || tmux new-session -s main"]
```

The live session is named `0`, so at some point a bare `tmux` created it and
`tmux attach` has been reattaching to it ever since. Harmless, but the
`-s main` has never taken effect, and once you have more than one session the
bare `attach` becomes "whichever was most recent" rather than a choice.
`tmux new-session -A -s main` does both jobs in one command and is
idempotent — the same `new -A` trick your `os` and `win` aliases already use.

### 6.4 `win` can find the box itself — no Tailscale, nothing installed

You are keeping `win()`, so make it stop being a chore. Two changes.

**First, a one-line fix for a problem you have not noticed yet.** I hit it
immediately: connecting to `.107` failed with `Host key verification failed`,
because `known_hosts` has the key filed under `[192.168.1.117]:2222`. Every
DHCP change makes ssh treat the box as a brand-new host — it prompts you
interactively, and it hard-fails for anything non-interactive. Your
`known_hosts` is accumulating one entry per lease.

```
# ~/.ssh/config, in the winbox block
HostKeyAlias winbox
```

The key is then stored once, under `winbox`, and never again under an
address.

**Second, let `win` do the finding.** I measured a full sweep of
`192.168.1.0/24` for port 2222 from the Mac: **1.16 seconds**, and it found
exactly one host — the box. And the key it presents can be checked against
the one you already trust, so this is safe by construction:

```
ED25519 presented by .107:  SHA256:OeSxh1lAANT3pppIRODDu0LwDzwdWSTF7PUtmMvtPfY
ED25519 stored for winbox:  SHA256:OeSxh1lAANT3pppIRODDu0LwDzwdWSTF7PUtmMvtPfY
```

So: try the cached address; if it does not answer, sweep the subnet, keep
only the host whose SSH host key matches the one in `known_hosts`, write it
to `~/.ssh/config`, connect. `win 107` still works when you want to be
explicit; the point is that you no longer have to be.

```zsh
# ── WSL BOX ───────────────────────────────────────────────────
# The address is a DHCP lease, so `win <n>` used to be a once-per-lease
# chore. Now it is only a shortcut: a bare `win` tries the cached address and,
# if it does not answer, sweeps this subnet for port 2222 and takes the host
# whose SSH host key matches the one already trusted for winbox — measured at
# 1.2s for 254 addresses, and the key check is what makes a scan safe.
# Needs `HostKeyAlias winbox` in ~/.ssh/config so the key is filed under the
# alias rather than under whatever address the router handed out.

_win_host() { ssh -G winbox 2>/dev/null | awk '/^hostname /{print $2}' }

_win_write() {
  emulate -L zsh
  local ip=$1 cfg=~/.ssh/config
  [[ $ip == <-> ]] && ip="${$(_win_host)%.*}.$ip"
  awk -v ip="$ip" '
    /^[Hh]ost[ \t]+winbox[ \t]*$/         { inblk=1 }
    inblk && /^[ \t]*[Hh]ost[Nn]ame[ \t]/ { sub(/[^ \t]+$/, ip); inblk=0 }
    { print }
  ' $cfg > $cfg.new && mv $cfg.new $cfg && chmod 600 $cfg || return 1
  print -r -- "winbox -> $ip"
}

_win_alive() { nc -z -G 3 -w 3 "$(_win_host)" "$(ssh -G winbox | awk '/^port /{print $2}')" 2>/dev/null }

_win_find() {
  emulate -L zsh
  local want subnet i
  want=$(ssh-keygen -F winbox -l 2>/dev/null | awk '/ED25519/{print $3; exit}')
  [[ -n $want ]] || { print -ru2 "win: no trusted winbox key to match against"; return 1 }
  subnet=$(ipconfig getifaddr en0 2>/dev/null) || return 1
  subnet=${subnet%.*}
  for i in {1..254}; do
    (
      nc -z -G 1 -w 1 $subnet.$i 2222 2>/dev/null || exit
      [[ $(ssh-keyscan -T 2 -p 2222 -t ed25519 $subnet.$i 2>/dev/null \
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
    print -ru2 "win: $(_win_host) not answering — sweeping the subnet…"
    local found; found=$(_win_find | head -1)
    [[ -n $found ]] || { print -ru2 "win: winbox not found on this network"; return 1 }
    _win_write "$found" || return 1
  fi
  # LANG and -u are both about UTF-8: sshd there has no AcceptEnv, so the
  # LANG this Mac sends is dropped and tmux decides the client cannot do
  # UTF-8, drawing every Nerd Font glyph as "_".
  ssh -t winbox "LANG=en_US.UTF-8 tmux -u new -A -s main"
}
```

### 6.5 `os` is still down

Not asking you to act — you said to skip it — but for the record: Tailscale
is stopped on the Mac, `Host lifeos` resolves `os-vm` through MagicDNS only,
and so `os` currently fails with `cannot resolve os-vm`.

---

## Part 7 — What I dropped, and why

### 7.1 atuin — what it is, and no, you do not need it

Atuin replaces zsh's flat history file with a SQLite database and a
full-screen `Ctrl-R`. Each command is stored with its **directory, exit code,
duration, hostname and session**, so you can ask things a text file cannot
answer: "the command I ran *in this directory*", "the one that *succeeded*",
"the one that took *more than a minute*". Sync across machines is an opt-in
extra — it does nothing at all until you run `atuin login`, and
`atuin init zsh` on its own is a purely local tool.

I led with it in rev 1 for the wrong reason. You do not need sync, and more
importantly **your problem is not that history search is weak — it is that
history does not exist** (§0.1). Six lines of `setopt` fix that, cost
nothing, add no dependency, and work identically on all three boxes.

So: **do §5.1, skip atuin.** Fix history first, live with `Ctrl-R` over a
real 200,000-line file for a month, and only then ask whether you want
exit-code filtering. You very likely will not.

### 7.2 Also dropped

- **§3.1 bootstrap / Brewfile** — your call. Worth revisiting before machine
  four rather than during it.
- **§3.3 Tailscale on the Windows box** — replaced by §6.4, which fixes the
  same DHCP chore with no VPN on the office laptop and nothing installed.
- **§3.4 `os` auto-up** — your call; §6.5 notes the current state only.
- **All of §2B** — `push.autoSetupRemote`, `rebase.autoStash`,
  `rebase.updateRefs`, `pull.rebase`, plus `rerere.autoUpdate`,
  `core.fsmonitor`, `git maintenance start` and the `nuke` alias. Your call
  to skip the block, and I agree with it; `pull.ff = only` moved into §2A as
  the one setting that only ever makes git do less.
- **The sessionizer (§4)** — withdrawn by me, not by you. The payoff I
  claimed (two dev servers at once) is impossible: both checkouts bind 3000
  and 3001.
- **`custom.ticket` (§5.6)** — withdrawn by me. I could not get a starship
  custom module to render on 1.24.2, and the rev-2 snippet had a second bug
  besides.
- **The `zplug` clone-on-first-run loader** — replaced by distro and brew
  packages, because shell code that fetches and auto-updates itself from
  GitHub is the wrong default on an office laptop.
- **`fast-syntax-highlighting`** — replaced by `zsh-users/zsh-syntax-highlighting`,
  which is in Arch's official repos; `zdharma-continuum` is a community
  salvage of an organisation its maintainer deleted in 2021.

---

## Suggested order

You asked why it was ordered that way and whether steps 1–6 can all be done
at once. **Yes — do 1–6 in one sitting.** The numbering was payoff-ordered,
not dependency-ordered: I ranked them so you could stop early and still have
got the best of it. That was the wrong framing for someone who intends to do
all of it. There are only two real dependencies in this entire document:

- `compinit` must appear **before** `eval "$(fzf --zsh)"` in `.zshrc`, or fzf
  skips its own completions. That is ordering *within a file*, not ordering
  between tasks.
- Syntax highlighting must be sourced **last** in `.zshrc`, for the same
  reason.

And one soft one: autosuggestions is powered by history, so it is worth
nothing until §5.1 lands. In the same sitting is fine.

### Batch 1 — one sitting, all independent, all reversible

| | what | file |
|---|---|---|
| §5.1 | history: `HISTFILE`, sizes, six `setopt`s | `zsh/.zshrc` |
| §5.4 | `PATH` and `EDITOR`/`VISUAL`/`MANPAGER` moved to `.zshenv` | `zsh/.zshenv` (+ delete `path=(…)` from `.zshrc`) |
| §5.2 | `compinit`, zstyles, the two `zsh-users` plugins | `zsh/.zshrc` |
| §5.3 | `FZF_DEFAULT_COMMAND` on `fd`, previews, `rgf` | `zsh/.zshrc` |
| §3 | the GWR functions, `gch`, the `ls` companions | `local-wsl/.config/zsh/local.zsh`, `zsh/.zshrc` |
| §5.5 | the three popup bindings | `tmux/.tmux.conf` |
| §2A | the presentational git settings + `pull.ff = only` | `git/.config/git/config` |
| §2D | office-default identity with `includeIf` | `~/.gitconfig` on WSL (not stowed) |

Every one of those is a config file edit you can revert with `git checkout`.
The only step that touches anything outside the repo is §2D, which edits
`~/.gitconfig`.

`pacman -S zsh-autosuggestions zsh-syntax-highlighting` on WSL and
`brew install zsh-autosuggestions zsh-syntax-highlighting` on the Mac is the
only software installed.

**Do §5.1 first within the batch** for one practical reason: every command
you run while doing the rest of the work then gets recorded, so the new
history starts with the session that built it.

### Batch 2 — later, each a real decision rather than a fix

- **`fzf-tab`** (§5.2) — no signed package; decide after living with plain
  `compinit` for a week.
- **`HostKeyAlias winbox` + self-healing `win`** (§6.4) — the one-line
  `HostKeyAlias` is worth doing with Batch 1 honestly; the subnet sweep can
  wait until the next time DHCP moves the box.
- **`dot doctor`** (§6.1) — best written once you know which invariants you
  actually care about.
- **nvim 0.11.5 → 0.12.2 on the Mac** (§6.2), so the two boxes agree.
- **`snacks.terminal`** replacing the hand-rolled float terminal (§Part 5
  smaller wins) — deletes ~90 lines you maintain.

### Dropped entirely

atuin (§7.1), bootstrap/Brewfile, Tailscale on the Windows box, `os` auto-up,
the whole of §2B, the sessionizer (§4), and `custom.ticket` (§5.6). Six of
those were your call; the last two I withdrew after checking and finding my
own argument wrong.
