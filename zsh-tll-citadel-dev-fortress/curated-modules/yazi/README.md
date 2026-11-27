# 📂 yazi module

Shell integration for the [Yazi](https://yazi-rs.github.io) file manager: quit
yazi and the shell lands where you were browsing, open it straight at a repo,
zoxide match, or worktree, and pick paths into the command line.

> [!NOTE]
> The module is opt-in and only loads when `yazi` is on `PATH`.
> Read this guide in the terminal with `csm docs yazi`.
> Yazi's own config (theme, keymap, plugins) is not part of shell-config; keep
> it in your dotfiles.

## Quick start

```zsh
csm enable-module yazi
exec zsh -l
```

## Commands

| Command | What it does |
| --- | --- |
| `y [path]` | open yazi; `q` quits and leaves the shell in yazi's directory, `Q` quits without moving |
| `yr` | `y` at the root of the current git repository |
| `yz <query>` | `y` at the best zoxide match; needs `zoxide` |
| `ywt` | pick a git worktree with `fzf`, then `y` there |
| `Ctrl-G y` | open yazi as a picker: `Enter` inserts the selected paths at the cursor, quoted and relative to the current directory when inside it; `q` cancels |

`y` is the upstream
[shell wrapper](https://yazi-rs.github.io/docs/quick-start/#shell-wrapper)
from Yazi's Quick Start. Plain `yazi` still works and never changes the shell's
directory.

## Yazi subshells

Yazi can start a shell from inside itself with the `shell "$SHELL" --block`
action. Its preset keymap has no key for that; bind one as in Yazi's
[Dropping to the shell](https://yazi-rs.github.io/docs/tips/#dropping-to-the-shell)
tip (`!`). In such a shell, Yazi sets `YAZI_LEVEL` and `YAZI_ID`, and the
module:

- marks the prompt with `󰇥 <level>`, so the subshell is not mistaken for a
  top-level shell: in front of the native prompt, or before `❯` on starship's
  input line, where the fortress `starship.toml` draws it (a prefix would push
  starship's full-width first line past the terminal edge)
- moves yazi to the subshell's directory when the subshell exits, using the
  upstream [DDS](https://yazi-rs.github.io/docs/dds/) `ya emit cd` recipe
  (needs `ya`, which ships with yazi)
- makes `y [path]` return to the parent yazi, at `path` when given, instead of
  starting a second yazi inside the first

> [!TIP]
> Run `command yazi` when you really do want a nested yazi.

> [!NOTE]
> `YAZI_LEVEL` is inherited by everything started from the subshell. A shell
> nested inside it (`zsh` from the subshell) is treated as a yazi subshell too,
> and its `exit` returns to the outer shell rather than to yazi.
