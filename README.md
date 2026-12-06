# dotfiles

**[CHEATSHEET.md](CHEATSHEET.md) is the keystroke reference** — what to press
and what to type. This file is the reasoning: why each thing is built the way
it is, and what broke the other ways.

GNU stow layout: each top-level directory is a *package* whose contents mirror
`$HOME`. `stow zsh` links `zsh/.zshrc` to `~/.zshrc`.

```sh
cd ~/dotfiles
stow zsh tmux starship bin nvim lazygit git bat fzf   # shared, on every machine
stow local-mac alacritty-mac      # ...plus what the machine adds: local-wsl
                                  # on the work laptop, nothing on lifeos
```

Use `stow -R <pkg>` to re-link after moving files, and `stow -D <pkg>` to unlink.
Links made by hand with `ln -s` are what caused `~/.config/starship.toml` to
silently point at a path that no longer existed — starship ran on its built-in
defaults for months. Let stow generate them.

To check that a package is really linked, compare **inodes**, not symlinks:
stow *folds* a directory whose every file belongs to one package, so
`~/.config/fzf` is the symlink and `~/.config/fzf/fzfrc` — reached through it
— is the repo's own file without being a symlink itself. A `test -L` on the
file says "not a symlink" and is useless here. `ls -Li` on both paths, or
`[ "$(stat -c %i a)" = "$(stat -c %i b)" ]`, is the real test.

## Packages

| Package             | Machine   | Links to                                             |
| ------------------- | --------- | ---------------------------------------------------- |
| `zsh`               | all       | `~/.zshrc`, `~/.zshenv`                               |
| `tmux`              | all       | `~/.tmux.conf`                                        |
| `starship`          | all       | `~/.config/starship.toml`                             |
| `bin`               | all       | `~/.local/bin/{lg,tmux-sessionizer,tmux-git-branch}`   |
| `nvim`              | all       | `~/.config/nvim`                                      |
| `lazygit`           | all       | `~/.config/lazygit`                                   |
| `git`               | all       | `~/.config/git/config` (delta only; identity stays in `~/.gitconfig`) |
| `bat`               | all       | `~/.config/bat` (theme for bat and delta; run `bat cache --build`) |
| `fzf`               | all       | `~/.config/fzf/fzfrc`                                 |
| `alacritty-mac`     | mac       | `~/.config/alacritty`                                 |
| `local-mac`         | mac       | `~/.config/zsh`, `~/.config/tmux-sessionizer`         |
| `local-wsl`         | WSL       | ...the same, plus `~/.config/nvim-local`, `~/.config/tmux/local.conf`, `~/.local/bin/{node,npm,npx,nvm,bun,dotnet,tmux-lg-zoom}` |
| `alacritty`         | —         | not stowed; imported by `alacritty-mac`, see below    |

The three machines are the Mac, the WSL box on the work laptop, and `lifeos`,
the GCP box reached with `os`. Stow at most one `local-*` per machine — they
target the same paths. `lifeos` takes none: it is reached over mosh, so it has
no terminal emulator of its own and nothing machine-specific to say. That is
the supported case, not an oversight — but it does mean anything you put in a
`local-*` package will never exist there.

**Never `stow local-wsl` on a native box.** It links Windows shims over
`node`, `npm`, `npx`, `nvm`, `bun` and `dotnet` in `~/.local/bin`, which is first on
`PATH`, so every one of those commands would exec a `/mnt/c` path that isn't
there. That split is the whole reason `bin` and `local-wsl` are separate
packages.

## Machine-local config

`zsh/.zshrc` is shared and holds nothing machine-specific. It sources
`~/.config/zsh/local.zsh` last, which comes from the `local-*` package: that is
where Windows paths, WSL mounts, and work checkouts live. A box with no
`local-*` package stowed still gets a complete shell.

`zsh/.zshenv` is sourced by *every* zsh, including non-interactive ones, and
holds only what a shell with no `.zshrc` still needs. Right now that is four
things. `PATH`, because it was in `.zshrc` and therefore existed only for
interactive shells — so `command -v delta` failed in git hooks, scripts and
anything an agent ran, and `core.pager` quietly resolved to `cat`. The
Windows toolchain shims in `~/.local/bin` are executables rather than aliases
precisely so non-interactive callers can find them, and this is what makes
that true. `EDITOR`/`VISUAL`/`MANPAGER`, because the callers that need an
editor most — `git commit` with no `-m`, `git rebase -i` — are not
interactive either; both were unset, so all of them opened BSD `vi`.
`FZF_DEFAULT_OPTS_FILE`, because tmux runs `<prefix> f` through a
non-interactive zsh, so fzf colours set in `.zshrc` never reached the picker.
And `_ZO_DOCTOR=0` when `$CLAUDECODE` is set. Claude Code runs its tool
commands in a shell rebuilt from a snapshot that restores functions but not
array state, so zoxide's `cd` exists while `chpwd_functions` is empty — the
shape zoxide reads as a misplaced `zoxide init`, making it print its doctor
warning before every command's output. The init is correctly placed; only the
agent sees the false positive, and only the agent silences it.

`tmux/.tmux.conf` ends with `source-file -q ~/.config/tmux/local.conf`, also
from the `local-*` package; `-q` keeps a machine without one quiet.

`<prefix> f` (tmux-sessionizer) reads its search roots from
`~/.config/tmux-sessionizer/paths`, also from the `local-*` package:

```
/mnt/c/GWR/*    # a trailing /* offers each immediate child
~/dotfiles      # any other line is offered as-is
```

Roots that don't exist are skipped silently, so a stale line is harmless. With
no paths file at all, `~/dotfiles` is the only candidate.

Neovim does the same thing: `plugin/local.lua` loads every `*.lua` in
`~/.config/nvim-local`, and loads nothing when that directory is absent. The
floating terminal exposes `:FloatermRun <cmd>` rather than naming any project,
so a work runner is one machine-local keymap:

```lua
vim.keymap.set("n", "<space>gwr", function()
  vim.cmd("FloatermRun cd src/rendering && npm run start:connected_onpremise_ssl")
end, { desc = "Start GWR brochure site" })
```

## Colors

`nvim/.config/nvim/colors/zed-onedark.lua` is the **single source of truth** for
the palette — it is a port of Zed's `one.json`, and its `terminal_color_0..15`
block is the canonical 16-color ANSI ramp.

`alacritty/onedark.toml` is that ramp in Alacritty form. It is *imported*, never
copied — `alacritty-mac` pulls it in with `general.import`, and the Windows
Alacritty does the same across the share. `tmux/.tmux.conf` holds no hex at all:
it uses ANSI names (`yellow`, `brightblack`) plus `bg=default`, so it inherits
One Dark under `alacritty-mac`. On `lifeos` this matters more, not less: tmux
runs on the GCP box but its output is painted by whichever terminal you are
sitting in front of, so the remote session picks up the local palette for free.
That is why there is no per-machine tmux variant.

Accent is **yellow** — tmux status bar, starship prompt, the Snacks dashboard
keys, lazygit's active border, and fzf's prompt and pointer — chosen to match the Obsidian vault's accent. It was magenta,
picked because violet was the one ramp slot with no syntax load. Yellow does
carry syntax load (`constant`, `DiagnosticWarn`, `GitSignsChange`, and the
`IncSearch` background), but only inside a buffer, and none of the accented
surfaces are buffers — so the two never appear side by side.

The accent is named, never hex. `yellow` resolves to One Dark's `#e5c07b` under
`alacritty-mac`, and to whatever yellow the attached terminal defines anywhere
else, which is what keeps one tmux config serving every machine. Obsidian's accent is the exact gold `#eab308`,
set in `life-os` rather than here; it is the same colour family, not the same
hex, and matching them exactly would mean editing the ANSI ramp itself and
repainting every constant and warning in the editor along with it.

### lazygit

lazygit hardcodes `yellow` for commit hashes, ahead/behind arrows, rebase
states and half-staged files, and git's own log headings in its main panel are
yellow too. Left alone, the accent would mean nothing there. `lg`
(`bin/.local/bin/lg`) remaps ANSI 3 to `#bf956a` for its own tmux pane only,
via `pane-colours[3]`, and unsets it on exit; every other pane keeps the real
yellow. It is an executable rather than a `.zshrc` function for the same
reason the Windows toolchain shims are: `<prefix> g` runs it through tmux's
`default-shell` non-interactively, which reads `.zshenv` but not `.zshrc`, so
as a function it did not exist where it was needed and the popup exited
instantly — a flash and nothing more. `LG_CONFIG_FILE` is exported from
`.zshenv` for the same reason. The restore runs from a `trap ... EXIT HUP INT
TERM`, so a lazygit that is killed rather than quit still puts the pane back. `#bf956a` is the editor's `number` colour: hashes are numbers, and it
still reads as a warning. Started outside tmux, or as plain `lazygit`, it falls
back to stock yellow and nothing breaks.

Because yellow is remapped inside that pane, `lazygit/.config/lazygit/config.yml`
is the one place the accent is hex (`#e5c07b`). Its other hex values are greys
the ANSI ramp has no slot for: `#3e4451` (`bg_visual`, the selected line) and
`#464b57` (`border`, inactive panels), both from `zed-onedark.lua`.

Diffs go through delta, configured once in `git/.config/git/config` and read
by both terminal git and lazygit's pager. Its backgrounds are nvim's
`DiffAdd`/`DiffDelete`/`DiffText`; syntax is `zed-onedark`, generated from the
nvim colorscheme (below). Of the built-in themes, `TwoDark` paints C# closing
braces in its own background colour and markdown list items red, and
`OneHalfDark` colours every variable red. Hunk headers are omitted in favour of one grey new-side line-number
column, which costs five columns instead of a wrapped, git-truncated heading. Every pager line falls back to `cat` when delta is missing, so a machine
without it gets plain diffs, not errors. Install: `pacman -S git-delta`, `brew
install git-delta`, or the musl binary from GitHub into `~/.local/bin`.

`bat/.config/bat/config` makes plain `bat` use the same theme.
`bat/.config/bat/themes/zed-onedark.tmTheme` is generated by
`tools/zed-onedark-tmtheme.py` (not a stow package) from the palette variables
at the top of `zed-onedark.lua`; rerun it after changing the palette. delta
cannot load a theme file, only bat's compiled cache, so every machine needs
`bat` at the version delta was built with (0.26.1 for delta 0.23, from delta's
`Cargo.lock`) and, after `stow bat` or any regeneration, `bat cache --build`.
Without that cache delta prints a `[bat warning]` above every diff and falls
back to its default theme. Highlighting matches nvim
where nvim has a tree-sitter parser (JS/JSX, TS/TSX, JSON, YAML, markdown, and
C# and CSS, which `nvim/.config/nvim/lua/plugins/treesitter.lua` adds to
LazyVim's list). Known misses: imported names in plain JS, and C# member access
(`Result.Valid`), which delta's grammars label like any variable. PowerShell has
no nvim parser and is left as is.
`~/.gitconfig` is read after this file and wins: it must not set `core.pager`.

On WSL, lazygit gets a smaller font than everything else. Alacritty on Windows
has no per-window font size and no `alacritty msg` IPC, so `tmux-lg-zoom` (in
`local-wsl`) presses its keys instead: `Ctrl+0 Ctrl+- Ctrl+-` to shrink, `Ctrl+0` to
restore, through `wscript` and `local-wsl/.local/share/tmux-lg-zoom/sendkeys.vbs`
(~0.3 s; PowerShell takes ~1 s). Shrinking always resets first, so it can't
drift. `lg` calls it on start and exit when it is installed; tmux hooks in
`local-wsl/.config/tmux/local.conf` (window and session changes) call it with no
argument, which shrinks only if the newly active pane is running
lazygit. `@lg_font` remembers the last state so unchanged switches send nothing,
and `client-attached` resets it because a new Alacritty starts at full size. The
keys go to whichever Windows app has focus, which is Alacritty whenever a tmux
key caused the switch. Other machines have neither the script nor the hooks;
the Mac could do the same cleanly with `alacritty msg config font.size=…`.

LazyVim's `<leader>gg` runs lazygit in a float and by default writes its own
lazygit theme from nvim highlight groups over this one (a white active border).
`nvim/.config/nvim/lua/plugins/lazygit.lua` turns that off and sets the float's
`b:terminal_color_3` to `#bf956a`, nvim's equivalent of the tmux pane swap. The
other thing Snacks configured, opening files in the parent nvim, comes from
`editPreset: nvim-remote` in the lazygit config, which also works outside nvim.
The font zoom does not apply there, since the tmux pane is running nvim.

`LG_CONFIG_FILE` is exported because lazygit on macOS reads
`~/Library/Application Support/lazygit`, not `~/.config/lazygit`.

## The Option key on macOS

Alacritty defaults `window.option_as_alt` to `"None"` on macOS, which makes
Option a compose key: Option-a types `å` rather than sending `ESC a`. Every Alt
binding in tmux — the `M-a` prefix, the `M-s` status toggle — is swallowed
before tmux ever sees it. `alacritty-mac` sets `option_as_alt = "Both"`. Any new
macOS terminal needs the equivalent setting or the tmux prefix will not work.

## The Windows exception

The Alacritty that launches the WSL setup is a Windows application and reads
`%APPDATA%\alacritty\alacritty.toml`, which cannot be stowed from inside WSL.
That file stays where Windows expects it and pulls the palette across the share:

```toml
[general]
import = ['\\wsl.localhost\archlinux\home\priyanshu\dotfiles\alacritty\onedark.toml']
```

Shell, font, and window settings stay inline there deliberately: if the import
ever fails, Alacritty still starts a usable terminal, just with default colors.

## Windows toolchain under WSL

`node`, `npm`, `npx`, `nvm`, `bun`, and `dotnet` are **shims** in `~/.local/bin` from
the `local-wsl` package, not aliases. An alias only exists at the command
position of an interactive zsh, so npm scripts, git hooks, and separate
processes like starship never saw one — which is why the prompt could never show
a node version.

There is deliberately no WSL-native node and no WSL nvm. Node lives on the
Windows side only, managed by nvm4w (`/mnt/c/nvm4w/nodejs` → `AppData/Local/nvm/<version>`).

The `nvm` shim is that same nvm4w, run as `nvm.exe` across interop, so
`nvm list`, `nvm install` and `nvm use` work from a WSL prompt. It finds its
settings through `NVM_HOME` and `NVM_SYMLINK`, which the WSL session inherits
from Windows. `nvm use` repoints the `C:\nvm4w\nodejs` junction, so the switch
is global: every Windows terminal and every WSL shell moves to the new version
together, and Windows may raise a UAC prompt to allow it.

Known wart: Windows npm crashes with `EISDIR` when its stdout is a WSL *pipe*
(`npm run lint | grep …`). Redirect to a file instead. Plain runs are fine.
