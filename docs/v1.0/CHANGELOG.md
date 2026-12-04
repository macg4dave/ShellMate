# Changelog

All notable changes to this project will be documented in this file.

This repo is a portable Bash login profile (macOS + Linux) with helper functions.

## Unreleased

## 4.0.1 — 2026-12-04

### Fixes

- `shellmate_doctor` in an interactive shell reported `shellmate_version=unknown`, `packaged=N/A` and an `install_root` containing a folder listing: it found its root with `$(cd ... && pwd)`, which ran ShellMate's own `cd` wrapper (list after cd). Reloading with `source ~/.bash_profile` in an interactive shell had the same problem when finding the install root. Both now use `builtin cd`; a regression test covers an interactive reload and the doctor output.

## 4.0.0 — 2026-12-04

### Upgrading

The last of the old *my-mac-bash-profile* names are gone. Re-run the installer
(or the one-line install): it installs into `~/.shellmate` and re-points
`~/.bash_profile` there without asking, keeping a backup. Then, if you had them,
move your own files across. There is no fallback to the old locations:

```bash
mv ~/.config/my-mac-bash-profile ~/.config/shellmate   # local.sh, motd message
rm -rf ~/.local/state/my-mac-bash-profile ~/.cache/my-mac-bash-profile
rm -rf ~/.my-mac-bash-profile                           # the old install dir
```

### Changes

- Renamed: install dir `~/.shellmate` (was `~/.my-mac-bash-profile`); config, state and cache under `…/shellmate/`; `shellmate_doctor` / `shellmate-doctor` (was `mm_bash_profile_doctor`). The `~/.bashrc` block now uses `shellmate` markers; an existing old block is kept and not duplicated.
- `SHELLMATE=0` skips ShellMate completely for one shell (`SHELLMATE=0 bash -l`). `BASH_PROFILE_SAFE_MODE=1` still loads the core.
- `PS1` is no longer set or exported in non-interactive shells (e.g. `bash -lc …`), where it leaked into child processes and made scripts think they were interactive. Interactive shells are unchanged. `BASH_PROFILE_EXPORT_PS1=0` sets it without exporting; `=1` brings back the old export-everywhere behaviour.
- Distribution packages: a packaged copy can ship a one-line `PACKAGED` file (how the system updates it). `shellmate_doctor` shows it along with the real install root, and the installer mentions the system copy and that your personal install takes precedence. A packaged copy does nothing if another copy already loaded in the shell; sourcing the same copy again still reloads it.
- The installer replaces a `~/.bash_profile` link to another ShellMate copy without asking (still backed up).
- Release archives now include `LICENSE`, `COMMIT` (the release commit) and `dependencies.tsv` (the external commands each helper uses and what happens without them). The release notes name the commit, and every release file gets a signed GitHub build-provenance attestation.
- ShellMate is now licensed under GPL-3.0-or-later (`LICENSE`).
- Downstream packaging guarantees (release files, tarball layout, read-only install root) are documented in `docs/v2.0/compatibility_contract.md`.
- Tests: `SHELLMATE_ROOT=<dir> make test` runs the suite against an installed copy; new `tests/packaged.sh` covers a read-only, renamed, system-sourced copy, and `tests/upgrade.sh` covers upgrade from the old layout, re-install, rollback and uninstall in a HOME with spaces.
- Modules that are only sourced are no longer executable; `.bash_profile` has no shebang (it is only sourced).

## 3.1.1 — 2026-11-17

- WSL: folders on Windows drives (`/mnt/c`, …) are now bright yellow on black in `ls`, so you can tell at a glance you're on a Windows drive; change it with `BASH_PROFILE_WSL_DIR_COLOR`. This also fixes folders still showing blue on green in terminals that start Bash as a non-login shell, where `~/.bashrc` set the system colours first.

## 3.1.0 — 2026-11-17

### Upgrading from 3.0

Re-run the installer (or the one-line install). Nothing changes for everyday
use. If you script the installer, note that it now **asks** before installing
system packages: they are skipped without a terminal or with `--yes`. Use
`--bootstrap auto` to install them without asking (what 3.0 did by default), or
`--bootstrap none` to skip the question.

### Changes

- Removed the GitHub CI test workflow; tests run locally (`make test`, `make docker-test`, or automatically before each commit via `make hooks`). Pushing a `v*` tag still publishes a release.
- WSL: `ls` on Windows drives (`/mnt/c`, …) now looks like it does on a normal Linux machine: folders are no longer blue on green, and files are no longer all bold green with a `*`. Drives mounted with the `metadata` option, and the Linux filesystem, are listed as before. Your own `ow=`/`tw=` entries in `LS_COLORS` are left alone.
- Installer: cleaner output (colour when the terminal supports it, one ✓ line per step, `~` paths) and a clear summary at the end.
- Installer: now **asks** before installing recommended tools with apt/dnf/yum/pacman/zypper/apk/Homebrew, and lists exactly which ones are missing first. Optional extras get their own question (default no). This replaces running the bootstrap without asking. Skipped when there's no terminal or with `--yes`; `--bootstrap auto` installs without asking, as before. The online installer asks too, instead of always skipping.
- Bootstrap scripts install only missing tools, add `--list`, and `bootstrap-macos.sh` gains `--full`. On Linux, optional extras a distro doesn't package (e.g. `unrar`) are skipped instead of failing the whole install.

## 3.0.0 — 2026-11-17

**Install in one line** (macOS + Linux):

```bash
curl -fsSL https://github.com/macg4dave/ShellMate/releases/latest/download/shellmate-install.sh | bash
```

Each release also ships `shellmate-3.0.0.tar.gz`, `shellmate-3.0.0.zip` and `SHA256SUMS`.

### Upgrading from 2.x

Most people need to do nothing: re-run the installer (or the one-liner above);
your old `~/.my-mac-bash-profile` is backed up first. Things that changed in a
way scripts could notice:

- `netinfo --kv`: `local_ip` on Linux has no `/prefix` any more (`192.168.1.5`, not `192.168.1.5/24`)
- `sysinfo --kv`: `cpu_*` are current usage, not the average since boot
- `jd` / `jdir`: unknown options before the URL now fail (exit 2); `wget` options go after the URL
- `extract` without `--force` fails (exit 1) when files already exist, instead of overwriting or skipping
- `sysinfo` no longer defines `main`, `find_os`, `human_bytes`, etc. in your shell
- The unused env-var deprecation helper and `docs/v2.0/deprecation_policy.md` are gone

### Changes

- Online installer (`shellmate-install.sh`): fetches a release, verifies its SHA256, runs the normal installer; the tarball/zip are built by `scripts/release.sh` (`make dist`) and published by CI when a `v*` tag is pushed
- `VERSION` file; `mm_bash_profile_doctor` prints `shellmate_version=`
- Startup can't be killed by a mistake in a module or `local.sh`: `exit`/`logout` and `set -e` there are ignored with a warning; `BASH_PROFILE_SAFE_MODE=1` skips modules and overrides for recovery
- `motd`: your message is cleaned before display (escape codes, `\r`, tabs) and capped (40 lines, 200 chars per line), so a bad paste can't garble the terminal or slow logins
- New `motd` module: the first 3 interactive shells show a colourful boxed welcome listing each command with a short description (rows striped like `sysinfo --box`); `motd --edit` sets your own login message (`#` lines are notes; the starter file explains how to turn it off and shows nothing until you write something), `motd --off`/`--on` toggles it
- Fix: `extract` without `--force` now stops with an error (exit 1) when files already exist in the destination, instead of silently skipping them and reporting success (macOS tar, zip, 7z, rar)
- Fix: `extract foo.zip` now actually extracts (it used to only list the archive)
- Fix: `extract <archive> <dest>` honours `dest`; output is quiet unless `-v`; zip/7z/rar and single-file formats no longer overwrite existing files without `--force`; `.Z` files work (falls back to `gzip`); `--list` and unsupported formats no longer create a directory
- Fix: `extract` path-traversal check now works for 7z archives
- Fix: on first login, `ls`/`PS1`/PATH setup ran before OS detection (wrong `ls` alias on macOS, non-existent `/opt/local` dirs added to PATH)
- Fix: `pathinfo` shows a trailing `:` in PATH (an implicit current-directory entry)
- Fix: `netinfo` makes one ipinfo request per run instead of up to three when offline
- `extract`, `jd` and `jdir` follow the helper contract for unknown flags (`<helper>: unknown option`, exit 2)
- `sysinfo` no longer leaks internal functions/variables (`main`, `find_os`, `human_bytes`, `os_name`, `ram_total`, ...) into your shell; all are now `_sysinfo_*`
- `sysinfo` CPU percentages are current usage (short sample) instead of the average since boot
- `sysinfo` on macOS: correct uptime and load average (via `sysctl`), network counters for the default-route interface instead of hard-coded `en0`, human-readable sizes without `numfmt`, disk "used" computed from exact byte counts, boot volume name from `diskutil` (no Finder automation prompt)
- `netinfo --kv`: `local_ip` on Linux is now a bare address (was `192.168.1.5/24`), matching macOS, and comes from the default interface
- `netinfo`: external IP must look like an IP (captive-portal HTML is no longer shown or cached); control characters are stripped from network-provided text; macOS VPN list ignores the IPv6-only `utun` interfaces macOS creates itself; Linux default route parsed by keyword
- `flushdns --dry-run` now prints the best-effort commands it used to hide
- Removed the unused deprecation helper (`__bp_deprecated_env`) and `docs/v2.0/deprecation_policy.md`
- Auto testing: `make hooks` enables a pre-commit hook running `make lint` + `make test`; CI also runs weekly and on demand
- CI pins ShellCheck (v0.10.0) so lint results don't change with runner images
- Lint/test tooling: shared `.shellcheckrc`, `make lint` works across ShellCheck 0.9–0.11, `make docker-test` works with Podman, new `tests/regressions.sh`
- Project renamed to **ShellMate** (runtime paths such as `~/.my-mac-bash-profile` are unchanged)
- `AGENTS.md` / `CLAUDE.md` agent rules shared by Codex, Claude Code and Copilot
- Docker test targets (ubuntu, debian, fedora, bash 3.2) via `make docker-test`, also run in CI
- P1: macOS Bash 3.2 compatibility fixes and CI for lint + smoke tests
- P2: `--help` and machine-readable `--kv` modes for helpers
- P3: module toggles and local override support
- P4: installer script (`scripts/install.sh`) with `--dry-run` and backups
- P5: `extract` aborts on obvious path traversal by default (`--force` to override)
