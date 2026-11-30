#!/bin/bash
# jit.sh — what a route calls for a dependency it cannot assume: jit_check (is it present) and
# jit_offer (offer to install it now, on consent). Presence, not the row's class, is the trigger: a
# row setup offered can be declined or lost later. Installs go through deps.sh's install_dep by name,
# so jit.sh is no second installer and asks no question of its own.
#
# Sourced, never executed:  . "${CLAUDE_PLUGIN_ROOT}/scripts/lib/jit.sh"

declare -F bionic_need >/dev/null 2>&1 || case "${BASH_SOURCE[0]}" in */*) . "${BASH_SOURCE[0]%/*}/loader.sh" ;; *) . ./loader.sh ;; esac
bionic_need deps.sh check_dep

# ─── jit_check ───────────────────────────────────────────────────────────

# _jit_fix_line <dep-name> -> the one command that would resolve the absence, from deps.sh's own plan.
_jit_fix_line() {  # <dep-name>
  local name="$1" mech line
  local -a argv=()
  mech="$(dep_field "$name" install_fn_or_check 2>/dev/null)" || { echo "see /bionic:setup"; return 0; }
  # The statusline fix names both halves in order, the install and the executable name to record,
  # never the npx form Claude Code re-resolves over the network on every render.
  if [ "$mech" = "statusline" ]; then
    local sl_pkg; sl_pkg="$(_dep_locator_target "$(dep_field "$name" source_url)")"
    echo "npm install -g ${sl_pkg}, then record '$(_dep_pkg_unversioned "$sl_pkg")' as the statusline"
    return 0
  fi
  # A native row has no argv of bionic's but has a command the user can run.
  if [ "$mech" = "native" ]; then
    echo "claude plugin install ${name}@$(dep_marketplace "$name") --scope user"
    return 0
  fi
  while IFS= read -r line; do argv+=("$line"); done < <(_dep_install_argv "$name" 2>/dev/null) || true
  if [ "${#argv[@]}" -gt 0 ]; then
    printf '%s\n' "${argv[*]}"
  else
    echo "see /bionic:setup"
  fi
}

# jit_check <dep-name> -> 0 present, 1 absent; an unreadable presence counts as absent, the safe
# direction for an offer. Prints the one-line named fix on the absent arm only.
jit_check() {  # <dep-name>
  local name="${1:-}" raw present
  raw="$(check_dep "$name")" || return 1
  present="${raw#present=}"; present="${present%%|*}"
  [ "$present" = "yes" ] && return 0
  echo "  ${name} is not installed — fix: $(_jit_fix_line "$name")"
  return 1
}

# ─── jit_offer ───────────────────────────────────────────────────────────

# jit_offer <dep-name> <route> <capability> <what-changes-on-decline> -> install_dep's own exit when
# it installs; otherwise the degradation line on stdout and nonzero. A native row goes to
# install_plugin_native and returns nonzero even when installed, since the session that asked has
# not read the plugin yet.
jit_offer() {  # <dep-name> <route> <capability> <what-changes>
  local name="${1:-}" route="${2:-}" capability="${3:-}" degrade="${4:-}"
  echo "  ${route}: ${capability} needs ${name}, which is not installed."
  if [ "$(dep_field "$name" kind 2>/dev/null)" = "native" ]; then
    install_plugin_native "$name"
    echo "  ${route} continues without ${capability}: ${degrade}"
    return 1
  fi
  if install_dep "$name"; then
    return 0
  fi
  echo "  ${route} continues without ${capability}: ${degrade}"
  return 1
}
