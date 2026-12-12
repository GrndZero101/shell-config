# Test Harness

This directory contains the repo-native test harness for `shell-config`.

Current layers:

- `tests/bats/` for the main `bats-core` suite surface
- `tests/bats/test_helper.bash` for isolated XDG-home fixtures and assertions
- `tests/docker/` for clean-room container smoke wrappers
- `tests/run.zsh` for the repo-owned runner

Design intent:

- keep the actual behavior under test shell-native and agent-friendly
- use `bats-core` for readable suite output and structured test files
- keep `gum` optional and limited to local human-friendly runner polish
- avoid making Dev Fortress a dependency of the shell-config test harness

Current covered flows:

- `csm bootstrap`
- `csm select`
- curated module enable, install, sync, and removal
- `csm reset-profile`
- `csm tmux-profile` switching, brownfield refusals, and live reload on an
  isolated tmux socket
- fortress live-shell module resolution in `fortress-hud` and `fortress-debug-interactive`
- curated `aws`, `brew`, and `yazi` module helpers, using stub CLIs that record calls

> [!WARNING]
> A stub must be the CLI that actually runs. The brew tests start a plain (not login)
> `zsh -c`, pin the stub first on `PATH`, and refuse with exit 97 unless `brew` resolves
> to it (`stub_pin_guard` in `test_helper.bash`); `setup()` fails otherwise. A login
> shell's profile (macOS's `path_helper`) once put the real Homebrew first, and
> `brew-sync`'s confirmation uninstalled every formula. Use `stub_pin_guard` for any
> new stubbed CLI that can change the host.

- real zsh tab completion via `tests/support/capture-completion.zsh`, which drives
  `zsh -f -i` in a pseudo-terminal and prints the offered candidates
- terminal-only code paths such as `csm docs` rendering via
  `tests/support/run-in-pty.zsh`, which runs a command with a pseudo-terminal
  as stdout (`PTY_INPUT` types keys, for example `q` to quit a pager)

Run the suite from the repo root with:

```sh
./tests/run.zsh
```

Run the Ubuntu clean-room smoke path with:

```sh
./tests/run.zsh --docker-ubuntu
```

Run the opt-in checks against real Homebrew (`brew bundle` edits a temp Brewfile;
package installs stay stubbed) with:

```sh
SHELL_CONFIG_TEST_REAL_BREW=1 ./tests/run.zsh
```

If `gum` is unavailable, the suite still runs with plain terminal output.

Current gap:

- the clean-room smoke layer currently focuses on Ubuntu first
- fuller TTY-heavy interaction coverage is still milestone work
