#!/bin/bash
# shell.sh — the one answer to which rc file bionic writes; detect.sh's `_detect_shell_rc` and remove.sh's
# `_rm_shell_rc` both wrap it. Sourced, never executed:  . "${CLAUDE_PLUGIN_ROOT}/scripts/lib/shell.sh"

# shell_rc_file -> $BIONIC_SHELL_RC when set, else ~/.zshrc for zsh and ~/.bashrc for any other shell, an unset
# $SHELL included. env.sh's `rc_file` is a separate, stricter resolver: it refuses a shell it does not know.
shell_rc_file() {
  if [ -n "${BIONIC_SHELL_RC:-}" ]; then echo "$BIONIC_SHELL_RC"; return; fi
  local shell_name="${SHELL:-/bin/bash}"
  case "${shell_name##*/}" in
    zsh) echo "$HOME/.zshrc" ;;
    *)   echo "$HOME/.bashrc" ;;
  esac
}

# The shell that parses an rc, asked with `-n` on a staged copy (markers.sh `bionic_rc_alone`): zsh for a .zshrc,
# bash for a .bashrc, any other name by $SHELL as shell_rc_file decides. remove.sh carries a copy of the same name.
bionic_rc_shell() {  # <rc> — zsh or bash
  local shell_name="${SHELL:-/bin/bash}"
  case "${1##*/}" in
    .zshrc)  echo zsh ;;
    .bashrc) echo bash ;;
    *) case "${shell_name##*/}" in zsh) echo zsh ;; *) echo bash ;; esac ;;
  esac
}
