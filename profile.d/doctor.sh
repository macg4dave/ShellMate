#------------------------------------------------------------------------------
# shellmate_doctor: print effective configuration + load surfaces
#
# Safe to source:
# - defines a function + alias only
# - does not run external commands unless the user invokes the function
#------------------------------------------------------------------------------

# shellcheck shell=bash

# Usage: _doctor_packaged_note <root>
# Prints the first line of <root>/PACKAGED (how the distribution updates this
# copy), cleaned of control characters and capped, or N/A.
_doctor_packaged_note() {
    local line=""
    if [[ -f "$1/PACKAGED" && -r "$1/PACKAGED" ]]; then
        IFS= read -r line < "$1/PACKAGED" || true
        line="${line//[[:cntrl:]]/}"
        line="${line:0:200}"
    fi
    printf '%s\n' "${line:-N/A}"
}

shellmate_doctor() {
    local bash_ver="${BASH_VERSION:-unknown}"
    local os
    os="$(uname -s 2>/dev/null || echo 'Unknown')"

    # The real install root: the directory above this module, symlinks resolved.
    local root
    # builtin: in an interactive shell, cd is ShellMate's own listing wrapper.
    root="$(builtin cd -P -- "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd)" || root=""

    local version="unknown"
    if [[ -n "$root" && -r "$root/VERSION" ]]; then
        read -r version < "$root/VERSION" || true
    fi

    # Another, packaged copy that yielded to this one (see .bash_profile).
    local system_copy="${SHELLMATE_PACKAGED_ROOT:-}"
    [[ "$system_copy" != "$root" ]] || system_copy=""

    echo "ShellMate doctor"
    echo "shellmate_version=${version:-unknown}"
    echo "install_root=${root:-unknown}"
    echo "packaged=$(_doctor_packaged_note "$root")"
    if [[ -n "$system_copy" ]]; then
        echo "system_copy=${system_copy}"
        echo "system_copy_packaged=$(_doctor_packaged_note "$system_copy")"
    else
        echo "system_copy=N/A"
    fi
    echo "bash_version=${bash_ver}"
    echo "os=${os}"
    echo "home=${HOME:-}"
    echo "xdg_config_home=${XDG_CONFIG_HOME:-}"
    echo "xdg_cache_home=${XDG_CACHE_HOME:-}"
    echo "xdg_state_home=${XDG_STATE_HOME:-}"
    echo "modules_enable=${BASH_PROFILE_MODULES_ENABLE:-}"
    echo "modules_disable=${BASH_PROFILE_MODULES_DISABLE:-}"
    echo "netinfo_external_ip=${NETINFO_EXTERNAL_IP:-}"

    if [[ -e "$HOME/.bash_profile" || -L "$HOME/.bash_profile" ]]; then
        local target=""
        target="$(readlink "$HOME/.bash_profile" 2>/dev/null || true)"
        echo "bash_profile_path=$HOME/.bash_profile"
        echo "bash_profile_symlink_target=${target:-N/A}"
    fi

    # Surface check: are the main helpers defined?
    local fn
    for fn in sysinfo netinfo extract flushdns jd jdir pathinfo motd; do
        if declare -F "$fn" >/dev/null 2>&1; then
            echo "helper_${fn}=present"
        else
            echo "helper_${fn}=missing"
        fi
    done

    # Local override files.
    if [[ -n "$root" && -r "$root/profile.d/local.sh" ]]; then
        echo "local_override_repo=present"
    else
        echo "local_override_repo=missing"
    fi

    local xdg_local="${XDG_CONFIG_HOME:-$HOME/.config}/shellmate/local.sh"
    if [[ -r "$xdg_local" ]]; then
        echo "local_override_xdg=present"
    else
        echo "local_override_xdg=missing"
    fi
}

# Convenience alias for people who like kebab-case.
# (Functions with '-' are best avoided for portability.)
alias shellmate-doctor='shellmate_doctor'
