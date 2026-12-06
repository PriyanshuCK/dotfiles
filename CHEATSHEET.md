# Cheatsheet

Everything this setup gives you, as keystrokes and commands. `README.md` says
*why* each thing is built the way it is; this says *what to press*.

Machine column: **both** = Mac and the WSL box, **mac** / **wsl** = that box only.

---

## Do this once, in every shell that is already open

Nothing below is live in a shell that started before the change.

```bash
exec zsh
```

tmux also caches its config; reload it in the running server:

```bash
tmux source-file ~/.tmux.conf
```

---

## 1. tmux — popups

A popup floats over the current window and vanishes with the command. No split
to close, no window to clean up. This is the part that looks like magic from
across the room, because the pane you were working in never moves.

| Keys | Where | What |
|---|---|---|
| `<prefix> g` | both | **lazygit** over whatever you were doing, in that pane's directory, 90%×90%. Quit it and your editor is exactly where you left it. |
| `<prefix> Enter` | both | **Scratch shell**, 80%×70%. Press it again to dismiss, again to come back — and whatever you started is still running. |
| `<prefix> f` | both | **Project picker** — fzf over this machine's project roots; attaches the session or creates it, named after the directory. |
| `<prefix> Space` | both | **Last session**, the session-level `<prefix> C-l`. |
| `M-s` | both | **Peek at the status bar** — no prefix, one keystroke, toggles. The bar is off by default because it is a permanent one-row tax; peek when you want the session name or the window list. |

Your prefix is `M-a` (Alt-a).

The scratch popup runs a real tmux *session* inside itself, which is why it
scrolls (wheel, and `<prefix> [` for copy-mode) and why it persists. A bare
popup shell has no scrollback at all — anything that scrolled past the top was
simply gone. It keeps the directory it was first opened in rather than
following you; use `<prefix> |` or `<prefix> -` when you want a split that
starts where you are.

### The rest of tmux

| Keys | What |
|---|---|
| `<prefix> h/j/k/l` | Move between panes, vim-style. Repeatable — hold the key. |
| `<prefix> H/J/K/L` | Resize, 5 cells at a time. Repeatable. |
| `<prefix> \|` and `<prefix> -` | Split, in the current directory. The key looks like the split it makes. |
| `<prefix> C-l` | Last window. |
| `<prefix> [` then `v`, `C-v`, `y` | Copy-mode that actually behaves like vim: visual, block-visual, yank. `y` copies to your **system clipboard** over OSC 52 — through ssh, through nested tmux, no `pbcopy` or `clip.exe` involved. |
| `<prefix> ,` | Rename a window. Names you set yourself win; otherwise each window is labelled by its directory, not by "zsh". |
| `<prefix> r` | Reload the config. |

Scrollback is 50,000 lines. One verbose build used to blow past the old 2,000.

---

## 2. fzf — the four keys worth muscle memory

| Keys | What |
|---|---|
| `Ctrl-R` | **Search your shell history.** This is the big one — see §6. |
| `Ctrl-T` | Insert a file path at the cursor, with a `bat` preview of the file (or an `eza` tree for a directory). Works mid-command: type `nvim `, hit `Ctrl-T`. |
| `Alt-C` | `cd` into a directory, with a tree preview. |
| `**<TAB>` | Fuzzy-complete anything — `ssh **<TAB>`, `kill **<TAB>`, `git switch **<TAB>`. |

All of them search hidden files and follow symlinks, and skip `.git`.

---

## 3. Commands that are new

### Git

| Command | Where | What |
|---|---|---|
| `gch` | both | **Switch branch by fuzzy search.** Local *and* remote branches, newest first, with the last 15 commits previewed as you move. Picking a remote-only branch creates a tracking branch for it. If the branch is checked out in a worktree it refuses and tells you which directory to `cd` to, instead of git's bare error. |
| `lg` | both | lazygit, with yellow remapped for its pane only (see §7). Now a real program, so anything can call it. |
| `git s` | both | `status --short --branch` |
| `git l` | both | Last 20 commits, one line each, with the graph |
| `git brs` | both | Branches newest-first, each with its subject line and relative date |
| `git last` | both | The last commit with its diffstat |
| `git amend` | both | `commit --amend --no-edit` |
| `git fixup <sha>` | both | A fixup commit that `rebase --autosquash` will fold in |
| `git unstage <path>` | both | The opposite of `git add`, under a name you can guess |
| `git wt` / `git wtl` | both | `worktree` / `worktree list` |

### Finding things

| Command | Where | What |
|---|---|---|
| `rgf` | both | **Live grep the whole tree, land in the editor on the line.** Type and results update per keystroke; the preview shows the file with the hit highlighted in place; Enter opens nvim at that exact line. This replaces the grep→squint→retype-the-path→count-lines loop. |
| `ll` / `la` / `lt` | both | Long listing / including dotfiles / a 3-level tree that respects `.gitignore`. `ls` stays as it was. |
| `cd <anything>` | both | zoxide. `cd dot` from anywhere reaches `~/dotfiles` once you have been there. Still a normal `cd` for real paths. |

### Machines

| Command | Where | What |
|---|---|---|
| `win` | mac | **Attach the WSL box's tmux session.** If the cached address is dead it sweeps all 254 addresses on your subnet in ~1.2s and keeps the one whose SSH host key matches the key already trusted for `winbox` — so it cannot land on the wrong machine, and a DHCP lease change costs you nothing. `win 112` sets the address by hand. |
| `os` / `lifeos` | mac | The GCP box over mosh, one persistent session. **Needs Tailscale running** — it is stopped right now, so this fails until you start it. |
| `oss` | mac | Same box over plain ssh, for when mosh is the problem. |

### GWR (wsl)

Every one of these means the **upgrade worktree** when called bare, exactly as
before. `main` is the new part. Nothing below changes your directory any more —
`rlb` used to leave you parked three levels down in `src/rendering`.

| Command | What |
|---|---|
| `gcd` / `gcd main` | `cd` to a checkout |
| `gcr` / `gcr main` | `cd` to its `src/rendering` |
| `gn` / `gn main` | Open it in nvim |
| `gc` / `gc main` | Open Claude there |
| `glint` / `glint main` | `npm run lint` |
| `gbuild` / `gbuild main` | `npm run build` |
| `rlb` / `rlb main` | lint, then build if lint passed |
| `gwr` / `gwr main` | The dev server |
| `cdg` | `cd /mnt/c/GWR` |

`rlb` also writes what it printed to `/tmp/gwr-lint.log` and
`/tmp/gwr-build.log`, so you can `rg -i error /tmp/gwr-build.log` instead of
re-running a build to read its output. tmux captures that, not npm — see §7.

---

## 4. Things that now just work, that you never have to think about

- **`git commit` with no `-m` opens nvim.** So does `git rebase -i`, `git
  config --edit`, `crontab -e`. `EDITOR` was unset on both machines, so every
  one of those used to drop you into BSD `vi`.
- **`man` pages open in nvim** — real search, your colour scheme.
- **Tab completion exists.** `git switch <TAB>`, `npm run <TAB>`, `--vers<TAB>`.
  `compinit` was never called on either machine, so there were *zero*
  completions; one call provides 1,722. Case-insensitive, and it completes in
  the middle of a word. This also switched fzf's own completions back on.
- **A faint grey suggestion** of the rest of the line as you type, from your
  history. `→` accepts it.
- **Commands are coloured as you type them** — a typo'd command name is red
  before you press Enter.
- **`git diff` is paged through delta with moved-code detection**, in git hooks
  and scripts too. `core.pager` is `command -v delta && delta || cat`, and
  because `~/.local/bin` was only on `PATH` for *interactive* shells, that test
  used to fail and silently fall back to `cat` — no colour, no paging — for
  everything that was not you typing at a prompt.
- **`git pull` can only fast-forward.** No more surprise merge commits.
- **Conflicts show the common ancestor** (`zdiff3`), so you can see what each
  side actually changed rather than guessing.
- **A conflict you resolve once is replayed automatically** next time the same
  one appears (`rerere`) — during a long rebase this is the difference between
  resolving a conflict once and resolving it eight times. It records and
  replays, but does not stage for you, so you always see what it did.
- **`git stauts` asks "did you mean status?"** instead of guessing.
- **Deleted remote branches disappear on fetch**; branch and tag lists are
  sorted usefully; `git commit` shows you the diff in the message buffer.
- **The prompt names the host and only over ssh**, so a window that is `winbox`
  looks different from a local one — and tells you how long the last command
  took, whenever it took more than 2 seconds.
- **Your work email is the git default on the office laptop**, and anything
  under `~/` there uses your personal noreply address instead. Per-directory,
  not per-machine, so you cannot author a work commit as yourself by accident.
- **ssh stops asking about winbox's host key** every time the lease changes
  (`HostKeyAlias`).

---

## 5. Shell startup

| Command | What |
|---|---|
| `cl`, `oc`, `cx` | claude, opencode, codex |
| `ccc` / `ccr` | `claude --continue` / `--resume` |
| `cpr file.cpp` | Compile with sanitizers at C++23 and run it, feeding it `input.txt` beside the source if there is one |

A leading **space** keeps a command out of your history. Useful for anything
with a token in it.

Startup is ~70ms on the Mac and ~220–300ms on the WSL box. The three tool
inits that cost 157ms of subprocesses (`starship`, `fzf`, `zoxide`) are cached
to `~/.cache/zsh/init.zsh` and regenerated only when one of those binaries is
newer than the cache, so you never have to think about it — but if one of them
ever behaves like an old version, `rm ~/.cache/zsh/init.zsh && exec zsh`.

---

## 6. The one habit worth forming

**`Ctrl-R`.**

You had no usable history on either machine, for two different reasons. macOS's
`/etc/zshrc` quietly caps it at 1,000 lines — your file held 1,000 of which 276
were unique, every exit truncating the rest away. Arch ships no system zshrc at
all, so on the WSL box `HISTFILE` was *empty* and `SAVEHIST` was `0`: no history
file existed, `fc -l` had no events, and `Ctrl-R` had never once found anything.

It is now 200,000 entries, deduplicated, timestamped, and **shared live between
panes** — a command you run in one pane is in the other pane's history
immediately, not after you exit. So `rlb`, the long `npm` invocation, the
`ssh` with six flags, the `ffmpeg` line you worked out last month: `Ctrl-R`,
three characters, Enter.

This is the single largest change in the whole batch, and it is the one that
needs a habit rather than a keystroke.

---

## 7. Two things that bit you, and what they taught

Both are the same bug in different clothes, and both are worth knowing because
they will happen again.

**`<prefix> g` flashed and did nothing.** tmux runs a popup's command through
`default-shell` **non-interactively**, which reads `.zshenv` but never
`.zshrc`. `lg` was a function in `.zshrc`, so the popup ran `zsh -c lg`, got
`command not found`, and exited before it could draw a frame. It is now a real
executable at `bin/.local/bin/lg` — which is exactly why the Windows toolchain
shims in `local-wsl` are executables and not aliases, and the same reason
`PATH`, `EDITOR` and `FZF_DEFAULT_OPTS_FILE` live in `.zshenv`. **If something
other than you typing at a prompt needs it, `.zshrc` is the wrong place.**

**`rlb` printed nothing.** To dodge the documented crash when Windows npm's
stdout is a WSL pipe (`npm run lint | grep error` dies with `Error: open
EISDIR` before npm starts), the wrapper sent stdout to a log file and echoed it
with a background `tail -f`. Measured on the box, a file redirect is no better
than a pipe: npm exits 1 and writes **zero bytes**, on `/tmp` and on `/mnt/c`
alike. Only the pane's own terminal works. So nothing touches npm's stdout any
more — it passes straight through, as your original aliases did. The log is
tmux's job instead: `pipe-pane` copies what the *pane* prints, so npm keeps the
terminal and the capture costs it nothing. The log is raw terminal output now,
escape sequences included, which `rg` handles fine.

**lazygit's yellow.** lazygit hardcodes `yellow` for commit hashes, ahead/behind
arrows and rebase states, and the accent would mean nothing there — so `lg`
remaps ANSI 3 to `#bf956a` for its own pane only and unsets it on exit. On WSL
it also shrinks Alacritty's font while lazygit is up, since Alacritty on
Windows has no per-window font size. Both restore from a signal trap, so
killing lazygit rather than quitting it still puts the pane back.
