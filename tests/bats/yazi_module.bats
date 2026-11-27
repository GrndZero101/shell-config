#!/usr/bin/env bats

# Curated yazi module tests.
# A stub yazi records its arguments and writes TEST_YAZI_CWD to --cwd-file and
# TEST_YAZI_CHOSEN to --chooser-file, so no real yazi or terminal is needed.

load test_helper

setup() {
  setup_isolated_shell_config_env

  export STUB_BIN="$TEST_ROOT/bin"
  export TEST_YAZI_ARGS_FILE="$TEST_ROOT/yazi.args"
  export TEST_YA_ARGS_FILE="$TEST_ROOT/ya.args"
  mkdir -p "$STUB_BIN"

  cat > "$STUB_BIN/yazi" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$@" > "$TEST_YAZI_ARGS_FILE"
for arg in "$@"; do
  case "$arg" in
    --cwd-file=*) printf '%s' "${TEST_YAZI_CWD:-}" > "${arg#--cwd-file=}" ;;
    --chooser-file=*) printf '%s' "${TEST_YAZI_CHOSEN:-}" > "${arg#--chooser-file=}" ;;
  esac
done
EOF
  cat > "$STUB_BIN/ya" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$TEST_YA_ARGS_FILE"
EOF
  cat > "$STUB_BIN/zoxide" <<'EOF'
#!/usr/bin/env bash
[[ -n "${TEST_ZOXIDE_MATCH:-}" ]] || { echo 'zoxide: no match found' >&2; exit 1; }
printf '%s\n' "$TEST_ZOXIDE_MATCH"
EOF
  chmod +x "$STUB_BIN/yazi" "$STUB_BIN/ya" "$STUB_BIN/zoxide"
}

teardown() {
  teardown_isolated_shell_config_env
}

# Source the curated module in a plain zsh with the stubs first on PATH.
# The core functions directory provides git-root for yr, as the fortress
# profile does; PROMPT is preset because a non-interactive zsh leaves it empty.
run_yazi_module() {
  local repo_root module_dir
  repo_root="$(shell_config_repo_root)"
  module_dir="$repo_root/zsh-tll-citadel-dev-fortress/curated-modules/yazi"

  run env \
    PATH="$STUB_BIN:/usr/bin:/bin" \
    HOME="$HOME" \
    /bin/zsh -fc "fpath=(\"$module_dir/functions\" \"$repo_root/zsh-tll-citadel-dev-fortress/functions\" \$fpath); autoload -Uz git-root; PROMPT='%# '; source \"$module_dir/module.zsh\"; $1"
}

# Enable the curated module in an isolated, bootstrapped fortress profile.
enable_yazi_module_in_fortress() {
  local repo_root
  repo_root="$(shell_config_repo_root)"

  run_zsh_in_test_env "$repo_root/scripts/csm bootstrap"
  [ "$status" -eq 0 ]
  mkdir -p "$XDG_STATE_HOME/shell-config"
  printf 'zsh-tll-citadel-dev-fortress\n' > "$XDG_STATE_HOME/shell-config/active-profile"
  run_zsh_in_test_env "$repo_root/scripts/csm enable-module yazi zsh-tll-citadel-dev-fortress"
  [ "$status" -eq 0 ]

  # The fortress path setup puts ~/.local/bin first, so the stubs win there.
  mkdir -p "$HOME/.local/bin"
  cp "$STUB_BIN/yazi" "$STUB_BIN/ya" "$HOME/.local/bin/"
}

@test "yazi module defines nothing when yazi is not installed" {
  rm "$STUB_BIN/yazi"

  run_yazi_module "whence -w y yr yz ywt yazi-pick-widget"
  [ "$status" -ne 0 ]
  [[ "$output" == *"y: none"* ]]
}

@test "y passes its arguments to yazi and cds to the directory yazi quit in" {
  mkdir -p "$TEST_ROOT/target dir"

  TEST_YAZI_CWD="$TEST_ROOT/target dir" run_yazi_module "cd /; y some-entry; print -r -- \$PWD"
  [ "$status" -eq 0 ]
  [ "$output" = "$TEST_ROOT/target dir" ]
  [ "$(head -1 "$TEST_YAZI_ARGS_FILE")" = "some-entry" ]
  [[ "$(sed -n 2p "$TEST_YAZI_ARGS_FILE")" == --cwd-file=* ]]
}

@test "y stays put after Q (empty cwd file) or when the directory is gone" {
  run_yazi_module "cd /; y; print -r -- \$PWD"
  [ "$status" -eq 0 ]
  [ "$output" = "/" ]

  TEST_YAZI_CWD="$TEST_ROOT/deleted" run_yazi_module "cd /; y; print -r -- \$PWD"
  [ "$status" -eq 0 ]
  [ "$output" = "/" ]
}

@test "y removes its temporary cwd file" {
  TEST_YAZI_CWD="$TEST_ROOT" run_yazi_module "y"
  [ "$status" -eq 0 ]

  local cwd_file
  cwd_file="$(sed -n 's/^--cwd-file=//p' "$TEST_YAZI_ARGS_FILE")"
  [ -n "$cwd_file" ]
  assert_path_not_exists "$cwd_file"
}

@test "inside a yazi subshell, y returns to the parent yazi instead of nesting" {
  mkdir -p "$TEST_ROOT/next"

  YAZI_LEVEL=1 YAZI_ID=42 run_yazi_module "cd /; y \"$TEST_ROOT/next\"; print reached"
  [ "$status" -eq 0 ]
  [[ "$output" == *"already inside yazi"* ]]
  [[ "$output" != *"reached"* ]]
  assert_path_not_exists "$TEST_YAZI_ARGS_FILE"
  [ "$(cat "$TEST_YA_ARGS_FILE")" = "emit cd $TEST_ROOT/next" ]
}

@test "a yazi subshell marks the prompt and syncs its cwd to yazi on exit" {
  YAZI_LEVEL=2 YAZI_ID=42 run_yazi_module "print -r -- \$PROMPT; cd /"
  [ "$status" -eq 0 ]
  [ "$output" = "%F{220}󰇥 2%f %# " ]
  [ "$(cat "$TEST_YA_ARGS_FILE")" = "emit cd /" ]
}

@test "with the starship prompt the module leaves the marker to starship.toml" {
  SHELL_FORTRESS_ACTIVE_PROMPT_ENGINE=starship YAZI_LEVEL=1 YAZI_ID=42 \
    run_yazi_module "print -r -- \$PROMPT"
  [ "$status" -eq 0 ]
  [ "$output" = "%# " ]
}

@test "outside a yazi subshell the prompt and exit hook are untouched" {
  run_yazi_module "print -r -- \$PROMPT"
  [ "$status" -eq 0 ]
  [ "$output" = "%# " ]
  assert_path_not_exists "$TEST_YA_ARGS_FILE"
}

@test "yr opens yazi at the git root and fails outside a repository" {
  mkdir -p "$TEST_ROOT/repo/sub/dir"
  git -C "$TEST_ROOT/repo" init -q

  run_yazi_module "cd \"$TEST_ROOT/repo/sub/dir\"; yr"
  [ "$status" -eq 0 ]
  [ "$(head -1 "$TEST_YAZI_ARGS_FILE")" = "$TEST_ROOT/repo" ]

  run_yazi_module "cd /; yr"
  [ "$status" -eq 1 ]
  [[ "$output" == *"yr: not inside a git repository"* ]]
}

@test "yz opens yazi at the zoxide match and stops when there is none" {
  TEST_ZOXIDE_MATCH="$TEST_ROOT" run_yazi_module "yz proj"
  [ "$status" -eq 0 ]
  [ "$(head -1 "$TEST_YAZI_ARGS_FILE")" = "$TEST_ROOT" ]

  rm "$TEST_YAZI_ARGS_FILE"
  run_yazi_module "yz nothing"
  [ "$status" -eq 1 ]
  [[ "$output" == *"no match found"* ]]
  assert_path_not_exists "$TEST_YAZI_ARGS_FILE"
}

@test "the fortress registry lists Ctrl-G y and binds it when the module is enabled" {
  enable_yazi_module_in_fortress

  run_interactive_zsh_in_test_env "fortress-keybinds; bindkey -M viins '^Gy'; bindkey -M vicmd '^Gy'"
  [ "$status" -eq 0 ]

  local clean_output
  clean_output="$(strip_ansi "$output")"
  [[ "$clean_output" == *"Ctrl-G y"*"insert paths picked in yazi"* ]]
  [[ "$clean_output" == *'"^Gy" yazi-pick-widget'*'"^Gy" yazi-pick-widget'* ]]
}

@test "a module cannot take a Ctrl-G key the registry already uses" {
  enable_yazi_module_in_fortress

  run_interactive_zsh_in_test_env "fortress-register-module-operator-binding demo \$'^Gh\tCtrl-G h\tdemo-widget\tdemo\tnone'; print status=\$?; print -rl -- \$SHELL_FORTRESS_STARTUP_WARNINGS; bindkey -M viins '^Gh'"
  [ "$status" -eq 0 ]
  [[ "$output" == *"status=1"* ]]
  [[ "$output" == *"module demo: Ctrl-G h is already bound; skipped"* ]]
  [[ "$output" == *'"^Gh" fortress-keybinds-widget'* ]]
}

@test "Ctrl-G y inserts the picked paths, relative and quoted, at the cursor" {
  local repo_root
  repo_root="$(shell_config_repo_root)"
  enable_yazi_module_in_fortress
  mkdir -p "$HOME/pick"
  : > "$HOME/pick/a file.txt"
  : > "$TEST_ROOT/outside.txt"

  pushd "$HOME" >/dev/null
  TEST_YAZI_CHOSEN="$HOME/pick/a file.txt"$'\n'"$TEST_ROOT/outside.txt" \
    PTY_INPUT=$'print -rl -- PICKED \x07y\rexit\r' \
    run env \
    HOME="$HOME" \
    TERM=xterm-256color \
    XDG_CONFIG_HOME="$XDG_CONFIG_HOME" \
    XDG_STATE_HOME="$XDG_STATE_HOME" \
    XDG_CACHE_HOME="$XDG_CACHE_HOME" \
    XDG_DATA_HOME="$XDG_DATA_HOME" \
    XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
    /bin/zsh "$repo_root/tests/support/run-in-pty.zsh" /bin/zsh -i
  popd >/dev/null
  [ "$status" -eq 0 ]

  local clean_output
  clean_output="$(strip_ansi "$output")"
  [[ "$clean_output" == *$'PICKED\npick/a file.txt\n'"$TEST_ROOT/outside.txt"* ]]
}
