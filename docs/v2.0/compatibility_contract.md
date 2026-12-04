---
title: Compatibility Contract (v2)
repo: ShellMate
doc_version: v2.0
---

# Compatibility contract (v2)

This document defines what “compatible” means for this repo: what we support, what we test, and what we consider a breaking change.

## Supported vs best-effort

### Supported (must keep working)

- **Bash**: macOS system `/bin/bash` (**3.2**) and modern Linux Bash (4.x+).
- **OS**: current macOS and Linux (Ubuntu as the baseline).
- **Sourcing safety**: `source ~/.bash_profile` must not error, prompt, or hang.
- **Install paths**:
  - symlink install: `<repo>/.bash_profile` → `~/.bash_profile`
  - installer deploy: `scripts/install.sh` installs into `~/.shellmate` and links `~/.bash_profile`
  - packaged: a distribution installs the release files read-only and sources the entry file from a system file (see [Downstream packaging](#downstream-packaging))
- **Per-user state**: `${XDG_CONFIG_HOME:-~/.config}/shellmate/`, `${XDG_STATE_HOME:-~/.local/state}/shellmate/`, `${XDG_CACHE_HOME:-~/.cache}/shellmate/`

### Best-effort (should work, but not guaranteed)

- Linux distros other than the CI baseline, including **Debian** and **Fedora**.
- Environments missing optional tools (helpers should degrade gracefully to `N/A`).

## Hard guarantees (contracts)

### 1) Safe-to-source contract (non-negotiable)

When `.bash_profile` and `profile.d/*.sh` are sourced:

- No network calls.
- No interactive prompts.
- No long-running commands.
- No heavy subprocess pipelines.
- No writes outside normal shell behavior (no caches/config writes on source).

Anything that needs work must happen only when the user calls a helper (e.g., `netinfo`, `sysinfo`, `extract`).

### 2) Portability contract

- No Bash 4+ only syntax in code that is sourced by default (macOS Bash 3.2 compatibility).
  - Examples to avoid: associative arrays, `${var,,}`, `mapfile`, `globstar`, `declare -A`.
- Avoid GNU-only flags and behaviors where BSD tools differ (especially on macOS).
- OS-specific functionality must be guarded (by OS and/or `command -v` checks) and fail softly.

### 3) Helper behavior contract

For “core helpers” (currently: `sysinfo`, `netinfo`, `extract`, `flushdns`, `jd`, `jdir`):

- `--help` prints usage and exits 0.
- Unknown options exit 2 and print an error to stderr.
- Failures exit 1 and print an error to stderr.
- If an optional dependency is missing, output should degrade to `N/A` (or a clear message if the tool is required for the requested operation).
- Any machine-readable mode must be stable and conservative (baseline: `--kv` with `key=value` lines).
- The details and helper-by-helper inventory live in `docs/v2.0/helper_contract.md`, and `tests/helper_contract.sh` exercises every helper’s `--help` path plus the `--kv` ordering, so `make test` enforces this contract.

## Compatibility matrix (current)

### Shells

| Shell | Status | Notes |
|---|---:|---|
| Bash 3.2 (macOS `/bin/bash`) | Supported | Lowest common denominator; constrains syntax and completion patterns. |
| Bash 4.x+ (Linux) | Supported | Keep compatibility with Bash 3.2 anyway unless explicitly documented otherwise. |
| zsh | Not supported | macOS default shell; this repo targets Bash. Users can run `bash -l` if desired. |

### Operating systems

| OS | Status | Notes |
|---|---:|---|
| macOS | Supported | Must be safe on stock system tools + Bash 3.2. |
| Debian | Best-effort | Should work with standard packages; watch for missing `iwgetid`, `unrar`, `p7zip`. |
| Fedora | Best-effort | Terminals often start non-login shells; installer helps by sourcing `.bash_profile` from `.bashrc`. |

## macOS details

### Shell behavior

- `.bash_profile` is loaded for **login** shells.
- Many macOS terminals default to zsh; for Bash, run `bash -l` or set the terminal to start Bash as a login shell.

### Expected tools (best-effort)

Used only when helpers are invoked (not on source):

- `sysinfo`: `sw_vers`, `sysctl`, `vm_stat`, `top`, `netstat`, `route`, `diskutil` (all typically present), and optionally `numfmt` (usually not present unless coreutils installed; a built-in fallback produces the same output).
- `netinfo`: `route`, `ipconfig`, `networksetup`, `ifconfig` (typically present). External IP lookup uses `curl` if present (macOS ships `curl`).
- `extract`: `/usr/bin/tar` (bsdtar), `unzip` (usually present). `7z` / `unrar` may require Homebrew.
- `flushdns`: varies by macOS version; implementation must remain best-effort and guarded.

### BSD vs GNU differences (important)

- Do not assume GNU flags (for example, avoid requiring `readlink -f`, `sed -r`, `xargs -r`, `stat -c`, GNU `date`).
- Prefer portable patterns and guard where needed.

## Debian details

### Shell / login shell notes

- Many terminals start interactive **non-login** shells, which read `~/.bashrc` not `~/.bash_profile`.
- `scripts/install.sh` can add a guarded snippet to `~/.bashrc` to source `~/.bash_profile` for interactive non-login shells.

### Packages commonly needed for optional features

Not required for sourcing; only affects helper richness.

- `iproute2` (provides `ip`) for `netinfo`.
- `curl` or `wget` for `netinfo` external IP lookup.
- `p7zip-full` (provides `7z`) for `.7z` extraction support.
- `unrar` may be in non-free repositories depending on Debian configuration.

## Fedora details

### Shell / login shell notes

- Fedora commonly launches interactive **non-login** shells (so `~/.bashrc` matters).
- The installer’s `.bashrc` snippet is considered compatible on Fedora and is guarded to avoid recursion.

### Packages commonly needed for optional features

- `iproute` (provides `ip`) for `netinfo` (typically installed).
- `curl` is usually installed; `wget` may or may not be.
- `p7zip` provides `7z` support; `unrar` availability depends on enabled repos.

## Downstream packaging

Distributions may package ShellMate (for example as a Debian package that installs
into `/usr/share/shellmate` and loads it for every user's interactive Bash). They
don't use `scripts/install.sh` or the online installer. ShellMate itself stays a
per-user profile: there is no distribution-specific code upstream. This section
lists what packagers can rely on; changing any of it is a breaking change.

### Releases

- A stable release is a GitHub release tagged `vX.Y.Z` that is neither a draft nor a
  pre-release. Tags are never moved or re-tagged after publishing.
- Each release has the assets `shellmate-X.Y.Z.tar.gz` and `SHA256SUMS` (in
  `sha256sum` format: `<hash>  <file name>`). It also has `shellmate-X.Y.Z.zip` and `shellmate-install.sh`.
- Releases after 3.1.1 also have a signed GitHub build-provenance attestation for
  each asset (`gh attestation verify shellmate-X.Y.Z.tar.gz --repo macg4dave/ShellMate`),
  and their notes end with the commit they were built from.

### Tarball layout

- One top-level directory, `shellmate-X.Y.Z/`, holding only plain files and
  directories (no symlinks, devices or other special files).
- It contains at least:
  - `.bash_profile`: the entry file (only ever sourced; has no shebang)
  - `VERSION`: `X.Y.Z`, matching the tag
  - `profile.d/*.sh`, including `profile.d/10-common.sh`
  - `CHANGELOG.md`, `LICENSE` (GPL-3.0-or-later)
  - `COMMIT`: the full 40-character commit hash of the release
  - `dependencies.tsv`: the external commands each helper uses, whether it's optional,
    and what happens without it, for choosing `Recommends`/`Suggests`.
- `profile.d/sysinfo.sh`, `netinfo.sh`, `flushdns.sh` and `jdir.sh` keep their
  `#!/usr/bin/env bash` line because they can also be run directly
  (`bash profile.d/netinfo.sh --kv`); install them executable, or ignore the lint.
  The other modules are only sourced and have no shebang.
- `tests/release.sh` checks this layout on every `make test` where `zip`/`curl` are available.

### Running from a packaged copy

- `.bash_profile` finds its root from `BASH_SOURCE`, so it keeps working when
  installed under another name (e.g. `shellmate.bash`), in a read-only directory, and
  sourced from a system file instead of `~/.bash_profile`.
- Nothing ever writes into the install root: per-user files go only under the XDG
  directories above. `tests/packaged.sh` checks this with a `chmod -R a-w` copy.
- **`PACKAGED`** (optional, shipped by the distribution next to `VERSION`): one line
  saying how the system updates it, e.g. `ExampleOS (apt): sudo apt upgrade shellmate`.
  When it exists:
  - the loader exports `SHELLMATE_PACKAGED_ROOT=<root>`;
  - `shellmate_doctor` prints it (`install_root=`, `packaged=`, `system_copy=`);
  - `scripts/install.sh` (and so the online installer) says a system copy exists and
    that a personal install will take precedence. It still installs, only inside `$HOME`.
- **Double-load guard**: after loading, the loader sets `__SHELLMATE_LOADED=<root>`
  (never exported, so new shells start fresh). A packaged copy does nothing if another
  copy already loaded in the shell; a personal copy loaded after a packaged one takes
  over. Sourcing the same copy again reloads it, as before. To load the packaged copy
  anyway, `unset __SHELLMATE_LOADED` first.
- **Detecting a personal install**: the installer links `~/.bash_profile` to a
  directory containing `profile.d/10-common.sh` (`~/.shellmate`, or a checkout). This
  layout is stable, so a system hook can check it and skip loading.
- **Per-shell switches**:
  - `SHELLMATE=0` skips ShellMate completely (any other value, or unset, loads it).
  - `BASH_PROFILE_SAFE_MODE=1` still loads the core but no modules or local overrides.
- **Non-interactive shells**: the loader doesn't set or export `PS1`. Interactive
  shells still export it by default; `BASH_PROFILE_EXPORT_PS1=0` sets it without
  exporting, and `BASH_PROFILE_EXPORT_PS1=1` exports it everywhere (the old behaviour).

### Testing a packaged copy

The test suite can run against an installed copy instead of the checkout. Use a
source checkout (or GitHub's source archive) at the release's `COMMIT`:

```bash
SHELLMATE_ROOT=/usr/share/shellmate \
SHELLMATE_PROFILE=/usr/share/shellmate/shellmate.bash \
  make test
```

`SHELLMATE_PROFILE` defaults to `$SHELLMATE_ROOT/.bash_profile`. Installer and
release tests still use the checkout.

## What counts as a breaking change

Any of the following is a breaking change:

- `.bash_profile` fails to source on macOS Bash 3.2 or on Linux Bash.
- New network access, prompts, or noticeable latency during sourcing.
- Renaming/removing a helper that existed without a migration note.
- Changing `--kv` keys or meaning without a migration note.
- Making install/uninstall destructive by default (overwriting dotfiles without backups/opt-in).

## Testing expectations

This repo’s compatibility baseline is enforced by:

- `make lint` (ShellCheck)
- `make test` (smoke + perf + guard scripts that source the profile in a temp HOME)
- `tests/perf-startup.sh`, which measures `source ~/.bash_profile` and fails if the Linux baseline exceeds the 0.9 s budget.
- `tests/safe-source.sh`, which stubs dangerous commands and confirms sourcing the profile leaves only the documented XDG/cached files behind.
- `tests/packaged.sh`, which loads a read-only copy under another file name from a system file and checks the `PACKAGED` note, the double-load guard, `SHELLMATE=0`, `PS1` export rules and the installer's packaged-copy note.
- `tests/missing-deps.sh`, which hides optional utilities via a `command` shim and checks that `netinfo`/`sysinfo` still exit cleanly while emitting `N/A` for the blocked fields.
- `make docker-test` (Ubuntu, Debian, Fedora, Bash 3.2) plus a manual check on a real Mac
