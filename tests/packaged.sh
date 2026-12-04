#!/usr/bin/env bash
# A packaged (system-wide) copy, the way a distribution installs it: under
# another file name, in a read-only directory, sourced from a system file, with
# a PACKAGED note. Also covers the per-shell switches and the double-load guard.

set -euo pipefail

# shellcheck source=_root.sh
source "$(dirname "${BASH_SOURCE[0]}")/_root.sh"

tmp="$(mktemp -d)"
cleanup() {
  chmod -R u+w "$tmp" 2>/dev/null || true
  rm -rf "$tmp"
}
trap cleanup EXIT

fail() {
  echo "packaged: $*" >&2
  exit 1
}

# --- a read-only system copy, entry file renamed --------------------------------

sys="$tmp/usr/share/shellmate"
mkdir -p "$sys"
cp -p "$sm_profile" "$sys/shellmate.bash"
cp -R "$sm_root/profile.d" "$sys/profile.d"
rm -f "$sys/profile.d/local.sh"
cp -p "$sm_root/VERSION" "$sys/VERSION"
printf '%s\n' 'ExampleOS (apt): sudo apt upgrade shellmate' > "$sys/PACKAGED"
sys="$(cd -P -- "$sys" && pwd)"
version="$(tr -d '[:space:]' < "$sys/VERSION")"

# The system hook a distribution would ship (e.g. in /etc/profile.d).
hook="$tmp/etc/shellmate-hook.sh"
mkdir -p "${hook%/*}"
printf '# shellcheck shell=bash\nsource %q\n' "$sys/shellmate.bash" > "$hook"

chmod -R a-w "$sys"
listing_before="$(cd "$sys" && find . -print | sort)"

home="$tmp/home"
mkdir -p "$home"

# Usage: in_shell [-i] <script> [VAR=value ...]
# Runs <script> in a clean bash; $1 is the hook, $2 the system copy's root.
in_shell() {
  local flags=()
  if [[ "$1" == "-i" ]]; then
    flags=(-i)
    shift
  fi
  local script="$1"
  shift
  env -i HOME="$home" PATH="$PATH" TERM=dumb NETINFO_EXTERNAL_IP=0 BASH_PROFILE_MOTD=0 "$@" \
    bash --noprofile --norc ${flags[@]+"${flags[@]}"} -c "$script" _ "$hook" "$sys" 2>&1 \
    | grep -vE 'job control|terminal process group' || true
}

# Loads, silently, in non-interactive and interactive shells.
for mode in "" -i; do
  # shellcheck disable=SC2016  # expanded by the inner shell, on purpose
  out="$(in_shell $mode 'source "$1"; for f in sysinfo netinfo extract pathinfo motd shellmate_doctor; do declare -F "$f" >/dev/null || echo "MISSING $f"; done')"
  [[ -z "$out" ]] || fail "loading the system copy (${mode:-non-interactive}) printed or missed something: $out"
done

# Using it must not write next to profile.d (caches, state, generated files).
# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
in_shell -i 'source "$1"; sysinfo --kv; netinfo --kv; netinfo; motd; motd --off; motd --on; shellmate_doctor' BASH_PROFILE_MOTD=1 >/dev/null
listing_after="$(cd "$sys" && find . -print | sort)"
[[ "$listing_before" == "$listing_after" ]] || fail "something was written into the install root"

# shellmate_doctor reports the real root and the PACKAGED note.
# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
doctor="$(in_shell 'source "$1"; shellmate_doctor')"
[[ "$doctor" == *"install_root=$sys"* ]] || fail "doctor did not report install_root=$sys: $doctor"
[[ "$doctor" == *"packaged=ExampleOS (apt): sudo apt upgrade shellmate"* ]] || fail "doctor did not report the PACKAGED note"
[[ "$doctor" == *"shellmate_version=$version"* ]] || fail "doctor did not report shellmate_version=$version"

# --- per-shell switch: SHELLMATE=0 --------------------------------------------

# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
out="$(in_shell -i 'source "$1"; declare -F sysinfo; alias ls 2>/dev/null; echo "loaded=${__SHELLMATE_LOADED:-}"' SHELLMATE=0)"
[[ "$out" == "loaded=" ]] || fail "SHELLMATE=0 still loaded ShellMate: $out"
# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
[[ "$(in_shell 'source "$1"; declare -F sysinfo' SHELLMATE=1)" == *sysinfo* ]] || fail "SHELLMATE=1 did not load"

# --- PS1: never exported from a non-interactive shell -----------------------------

# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
ps1_exported='source "$1"; if env | grep -q "^PS1="; then echo exported; elif [[ -n "${PS1:-}" ]]; then echo set; else echo unset; fi'
[[ "$(in_shell "$ps1_exported")" == unset ]] || fail "non-interactive shell set PS1"
[[ "$(in_shell -i "$ps1_exported")" == exported ]] || fail "interactive shell no longer exports PS1 by default"
[[ "$(in_shell -i "$ps1_exported" BASH_PROFILE_EXPORT_PS1=0)" == set ]] || fail "BASH_PROFILE_EXPORT_PS1=0 still exported PS1"
[[ "$(in_shell "$ps1_exported" BASH_PROFILE_EXPORT_PS1=1)" == exported ]] || fail "BASH_PROFILE_EXPORT_PS1=1 did not export PS1"
[[ "$(in_shell -i "$ps1_exported" BASH_PROFILE_SET_PS1=0)" != exported ]] || fail "BASH_PROFILE_SET_PS1=0 still set PS1"

# --- double-load guard -----------------------------------------------------------

# A personal install: its own copy, no PACKAGED file, linked from ~/.bash_profile.
personal="$tmp/personal"
mkdir -p "$personal"
cp -p "$sm_profile" "$personal/.bash_profile"
cp -R "$sm_root/profile.d" "$personal/profile.d"
rm -f "$personal/profile.d/local.sh"
cp -p "$sm_root/VERSION" "$personal/VERSION"
personal="$(cd -P -- "$personal" && pwd)"
ln -s "$personal/.bash_profile" "$home/.bash_profile"

# The marker is never exported.
# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
[[ "$(in_shell 'source "$1"; env | grep -c "^__SHELLMATE_LOADED=" || true')" == 0 ]] || fail "__SHELLMATE_LOADED is exported"

# Personal first, then the system copy: the system copy yields.
# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
out="$(in_shell 'source "$HOME/.bash_profile"; source "$1"; echo "loaded=$__SHELLMATE_LOADED"; echo "packaged=${SHELLMATE_PACKAGED_ROOT:-}"')"
[[ "$out" == *"loaded=$personal"* ]] || fail "system copy loaded over a personal copy: $out"
[[ "$out" == *"packaged=$sys"* ]] || fail "system copy did not export SHELLMATE_PACKAGED_ROOT: $out"

# System first (as /etc hooks run), then personal: the personal copy takes over.
# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
out="$(in_shell 'source "$1"; source "$HOME/.bash_profile"; echo "loaded=$__SHELLMATE_LOADED"; shellmate_doctor')"
[[ "$out" == *"loaded=$personal"* ]] || fail "personal copy did not take over from the system copy: $out"
[[ "$out" == *"system_copy=$sys"* ]] || fail "doctor did not mention the system copy: $out"

# Sourcing the same copy again still reloads it (the documented way to reload).
# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
out="$(in_shell 'source "$1"; unset -f sysinfo; source "$1"; declare -F sysinfo')"
[[ "$out" == *sysinfo* ]] || fail "re-sourcing the same copy no longer reloads it"

# Forcing the system copy after a personal one.
# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
out="$(in_shell 'source "$HOME/.bash_profile"; unset __SHELLMATE_LOADED; source "$1"; echo "loaded=$__SHELLMATE_LOADED"')"
[[ "$out" == *"loaded=$sys"* ]] || fail "unset __SHELLMATE_LOADED did not let the system copy load: $out"

rm -f "$home/.bash_profile"

# --- installer: mentions the system copy, never touches it --------------------------

inst_home="$tmp/inst-home"
mkdir -p "$inst_home"
out="$(HOME="$inst_home" SHELLMATE_PACKAGED_ROOT="$sys" bash "$repo_root/scripts/install.sh" \
  --repo "$repo_root" --bootstrap none --dry-run </dev/null)" || fail "install.sh --dry-run failed"
[[ "$out" == *"A system copy of ShellMate is installed in $sys"* ]] || fail "installer did not mention the system copy: $out"
[[ "$out" == *"managed by ExampleOS (apt): sudo apt upgrade shellmate"* ]] || fail "installer did not show the PACKAGED note"
[[ "$out" == *"take precedence"* ]] || fail "installer did not say the personal install takes precedence"
[[ "$out" == *"$inst_home/.shellmate"* || "$out" == *"~/.shellmate"* ]] || fail "installer default dir is not ~/.shellmate: $out"

# A ~/.bash_profile that links to another ShellMate copy is replaced without
# asking (it is backed up); anything else still needs --yes.
ln -s "$sys/shellmate.bash" "$inst_home/.bash_profile"
HOME="$inst_home" bash "$repo_root/scripts/install.sh" --repo "$repo_root" --bootstrap none </dev/null >/dev/null \
  || fail "installer refused to replace a link to another ShellMate copy"
[[ "$(readlink "$inst_home/.bash_profile")" == */.shellmate/.bash_profile ]] || fail "installer did not relink ~/.bash_profile"
ls "$inst_home"/.bash_profile.bak.* >/dev/null 2>&1 || fail "installer did not back up the old link"

if [[ "$(uname -s)" != Darwin ]]; then
  # A .bashrc block from before the rename counts as already there.
  rc_home="$tmp/rc-home"
  mkdir -p "$rc_home"
  printf '# >>> my-mac-bash-profile (source .bash_profile for non-login shells) >>>\n# <<< my-mac-bash-profile <<<\n' > "$rc_home/.bashrc"
  HOME="$rc_home" bash "$repo_root/scripts/install.sh" --repo "$repo_root" --bootstrap none --yes </dev/null >/dev/null \
    || fail "installer failed with an old .bashrc block"
  [[ "$(grep -c '^# >>> ' "$rc_home/.bashrc")" == 1 ]] || fail "installer added a second .bashrc block"
fi

listing_after="$(cd "$sys" && find . -print | sort)"
[[ "$listing_before" == "$listing_after" ]] || fail "something was written into the install root"

echo "packaged: ok"
