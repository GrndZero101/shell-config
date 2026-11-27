# Curated yazi local module.
# Adds the upstream `y` cd-on-quit wrapper, launchers, a Ctrl-G y path picker,
# and subshell awareness (yazi follows the subshell's cd; a prompt marker).
# tags: files, navigation, ui
# environments: workstation, local, container
# requires: yazi

(( $+commands[yazi] )) || return 0

autoload -Uz y yr yz ywt yazi-pick-widget

# Ctrl-G y inserts paths chosen in yazi into the command line.
if (( $+functions[fortress-register-module-operator-binding] )); then
  fortress-register-module-operator-binding yazi \
    $'^Gy\tCtrl-G y\tyazi-pick-widget\tinsert paths picked in yazi\tEnter opens the chosen paths into the command line; q cancels'
fi

# Yazi sets YAZI_LEVEL and YAZI_ID in the shells it starts (! or the shell
# action), so the rest only applies inside one of those subshells.
if [[ -n "${YAZI_LEVEL:-}" ]]; then
  # Mark the prompt so a yazi subshell is never mistaken for a top-level shell.
  # Starship draws the marker itself (env_var.YAZI_LEVEL in starship.toml):
  # a prefix here would push its full-width $fill line past the terminal edge.
  if [[ "${SHELL_FORTRESS_ACTIVE_PROMPT_ENGINE:-native}" != starship ]]; then
    PROMPT="%F{220}󰇥 ${YAZI_LEVEL}%f ${PROMPT}"
  fi

  if [[ -n "${YAZI_ID:-}" ]] && (( $+commands[ya] )); then
    # Upstream DDS recipe: when the subshell exits, move yazi to its last
    # directory, so cd in the subshell carries back to yazi.
    #
    # Arguments:
    #   None.
    # Returns:
    #   ya's exit status.
    # Side effects:
    #   Sends a cd action to the parent yazi instance.
    yazi-subshell-sync-cwd() {
      command ya emit cd "${PWD}"
    }

    autoload -Uz add-zsh-hook
    add-zsh-hook zshexit yazi-subshell-sync-cwd
  fi
fi
