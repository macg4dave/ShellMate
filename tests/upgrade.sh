#!/usr/bin/env bash
# Install lifecycle in a throwaway HOME whose path has spaces: upgrade from the
# old ~/.my-mac-bash-profile layout, re-install, rollback, uninstall. Also
# checks login vs non-interactive startup, local overrides and repeated sourcing.

set -euo pipefail

# shellcheck source=_root.sh
source "$(dirname "${BASH_SOURCE[0]}")/_root.sh"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

fail() {
  echo "upgrade: $*" >&2
  exit 1
}

home="$tmp/home with spaces"
mkdir -p "$home"
home="$(cd -P -- "$home" && pwd)"

# Usage: login_shell <script>  -- a login shell (reads ~/.bash_profile), non-interactive.
login_shell() {
  env -i HOME="$home" PATH="$PATH" TERM=dumb NETINFO_EXTERNAL_IP=0 BASH_PROFILE_MOTD=0 \
    bash -l -c "$1" 2>&1
}

# Usage: install [args...]  -- the installer from this checkout, no terminal.
install() {
  HOME="$home" bash "$repo_root/scripts/install.sh" --repo "$repo_root" --bootstrap none "$@" </dev/null
}

# --- an install from before the rename ------------------------------------------

old="$home/.my-mac-bash-profile"
mkdir -p "$old"
cp -p "$sm_profile" "$old/.bash_profile"
cp -R "$sm_root/profile.d" "$old/profile.d"
rm -f "$old/profile.d/local.sh"
ln -s "$old/.bash_profile" "$home/.bash_profile"
if [[ "$(uname -s)" != Darwin ]]; then
  cat > "$home/.bashrc" <<'EOF'
# my own line
# >>> my-mac-bash-profile (source .bash_profile for non-login shells) >>>
if [[ $- == *i* ]] && [[ -z "${__MMBP_BASHRC_SOURCED_PROFILE:-}" ]] && [[ -f "$HOME/.bash_profile" ]]; then
  __MMBP_BASHRC_SOURCED_PROFILE=1
  source "$HOME/.bash_profile"
fi
# <<< my-mac-bash-profile <<<
EOF
fi
mkdir -p "$home/.config/shellmate"
printf 'export MY_OVERRIDE=kept\n' > "$home/.config/shellmate/local.sh"

# --- upgrade: no terminal and no --yes still works (the old link is ShellMate's) ---

install >/dev/null || fail "upgrade from the old layout failed without --yes"
[[ "$(readlink "$home/.bash_profile")" == "$home/.shellmate/.bash_profile" ]] || fail "the profile link was not moved to the new install dir"
backup=""
for b in "$home"/.bash_profile.bak.*; do backup="$b"; break; done
[[ -L "$backup" && "$(readlink "$backup")" == "$old/.bash_profile" ]] || fail "the old profile link was not backed up"
[[ -d "$old" ]] || fail "installer removed the old install dir"
if [[ "$(uname -s)" != Darwin ]]; then
  grep -q '^# my own line$' "$home/.bashrc" || fail "installer lost the user's own .bashrc line"
  [[ "$(grep -c '^# >>> ' "$home/.bashrc")" == 1 ]] || fail "installer duplicated the .bashrc block"
fi

# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
out="$(login_shell 'for f in sysinfo netinfo extract pathinfo motd shellmate_doctor; do declare -F "$f" >/dev/null || echo "MISSING $f"; done
  echo "override=${MY_OVERRIDE:-}"; env | grep -q "^PS1=" && echo PS1_EXPORTED; shellmate_doctor | grep "^install_root="')"
[[ "$out" != *MISSING* ]] || fail "login shell is missing helpers: $out"
[[ "$out" == *"override=kept"* ]] || fail "local override not loaded: $out"
[[ "$out" != *PS1_EXPORTED* ]] || fail "non-interactive login shell exported PS1"
[[ "$out" == *"install_root=$home/.shellmate"* ]] || fail "doctor install_root wrong: $out"

# Interactive login shell: silent apart from bash's job-control noise, PS1 exported.
# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
out="$(env -i HOME="$home" PATH="$PATH" TERM=dumb NETINFO_EXTERNAL_IP=0 BASH_PROFILE_MOTD=0 \
  bash -l -i -c 'env | grep -c "^PS1="' 2>&1 | grep -vE 'job control|terminal process group' || true)"
[[ "$out" == 1 ]] || fail "interactive login shell: unexpected output or PS1 not exported: $out"

# Repeated sourcing in one shell: no errors, PATH unchanged, helpers still there.
# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
out="$(login_shell 'p1="$PATH"; source "$HOME/.bash_profile"; source "$HOME/.bash_profile"; [[ "$PATH" == "$p1" ]] || echo "PATH_CHANGED $PATH"; declare -F sysinfo >/dev/null || echo MISSING')"
[[ -z "$out" ]] || fail "repeated sourcing: $out"

# --- re-install over ~/.shellmate ------------------------------------------------

# No terminal, no --yes: keeps the existing install, still succeeds.
install >/dev/null 2>&1 || fail "re-install without --yes failed"
# --yes: replaces it, keeping a backup.
install --yes >/dev/null || fail "re-install with --yes failed"
ls -d "$home"/.shellmate.bak.* >/dev/null 2>&1 || fail "re-install did not back up the previous ~/.shellmate"
[[ -r "$home/.config/shellmate/local.sh" ]] || fail "re-install touched the local override"

# A real (non-link) ~/.bash_profile is never replaced without --yes.
rm -f "$home/.bash_profile"
printf '# mine\n' > "$home/.bash_profile"
if install >/dev/null 2>&1; then
  fail "installer replaced a user's own ~/.bash_profile without --yes"
fi
[[ "$(cat "$home/.bash_profile")" == "# mine" ]] || fail "user's own ~/.bash_profile was modified"

# --- rollback: restore the old link -------------------------------------------------

rm -f "$home/.bash_profile"
mv "$backup" "$home/.bash_profile"
# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
out="$(login_shell 'declare -F sysinfo >/dev/null && shellmate_doctor | grep "^install_root="')"
[[ "$out" == "install_root=$old" ]] || fail "rollback to the old install did not load it: $out"

# --- uninstall (as the readme describes) ---------------------------------------------

rm -f "$home/.bash_profile"
rm -rf "$home/.shellmate" "$old"
if [[ -f "$home/.bashrc" ]]; then
  sed '/^# >>> /,/^# <<< /d' "$home/.bashrc" > "$tmp/bashrc" && cat "$tmp/bashrc" > "$home/.bashrc"
fi
# shellcheck disable=SC2016  # expanded by the inner shell, on purpose
out="$(login_shell 'declare -F sysinfo || true')"
[[ -z "$out" ]] || fail "after uninstall a login shell still loads ShellMate or prints: $out"

echo "upgrade: ok"
