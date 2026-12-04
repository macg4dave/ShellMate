# shellcheck shell=bash
# Sourced by the tests: where the ShellMate under test lives.
#
#   repo_root   this checkout (installer, release tooling, docs)
#   sm_root     the runtime under test: profile.d/, VERSION, ...
#   sm_profile  its entry file, sourced like ~/.bash_profile would be
#
# By default both point at this checkout. To test an installed copy instead
# (e.g. a distribution package), set:
#
#   SHELLMATE_ROOT=/usr/share/shellmate make test
#   SHELLMATE_ROOT=/usr/share/shellmate SHELLMATE_PROFILE=/usr/share/shellmate/shellmate.bash make test
#
# SHELLMATE_PROFILE defaults to $SHELLMATE_ROOT/.bash_profile.

repo_root="$(cd -P -- "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ -n "${SHELLMATE_ROOT:-}" ]]; then
  sm_root="$(cd -P -- "$SHELLMATE_ROOT" 2>/dev/null && pwd)" || {
    echo "tests: SHELLMATE_ROOT is not a directory: $SHELLMATE_ROOT" >&2
    exit 2
  }
else
  sm_root="$repo_root"
fi
sm_profile="${SHELLMATE_PROFILE:-$sm_root/.bash_profile}"
if [[ -r "$sm_profile" ]]; then
  # Absolute, so the tests can symlink to it from a throwaway HOME.
  sm_profile="$(cd -P -- "$(dirname "$sm_profile")" && pwd)/$(basename "$sm_profile")"
fi

if [[ ! -r "$sm_profile" || ! -r "$sm_root/profile.d/10-common.sh" ]]; then
  echo "tests: no ShellMate found at $sm_root (profile: $sm_profile)" >&2
  exit 2
fi

# Start every test from a clean slate, whatever the calling shell had loaded.
unset SHELLMATE SHELLMATE_PACKAGED_ROOT __SHELLMATE_LOADED
