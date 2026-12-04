# Engineering handoff

Keep durable technical findings, not session logs or duplicate documentation.

## Existing constraints

Bash 3.2 and 4+ are contractual targets; container Bash 3.2 does not establish native macOS compatibility. See `AGENTS.md` and the compatibility/helper contracts in `docs/v2.0/`.

Superseded (2026-12-04, v4.0.0): "runtime identifiers intentionally retain the legacy name". The legacy `my-mac-bash-profile` / `mm_bash_profile_doctor` / `__MMBP_*` names were removed by owner decision, with no fallback. The only remaining reference is the installer recognising an old `~/.bashrc` block, so it doesn't add a duplicate.

## Decisions (v4.0.0, downstream packaging)

Context: a distribution packages ShellMate read-only in `/usr/share/shellmate`, sources it for all interactive Bash from a system hook, and builds from the latest stable release. The contract is in `docs/v2.0/compatibility_contract.md` ("Downstream packaging").

- **Double-load guard**: only a copy with a `PACKAGED` file yields (when `__SHELLMATE_LOADED`, never exported, names another root). Rejected alternative: skip every second source. That would break the documented reload (`source ~/.bash_profile`) and stop a personal copy from overriding the system copy, which loads first from `/etc`.
- **PS1**: non-interactive shells no longer set/export it; interactive shells still export it by default, so nested `bash` keeps the prompt. `BASH_PROFILE_EXPORT_PS1=0|1` chooses either extreme.
- **Packaged-copy detection in the installer** uses `SHELLMATE_PACKAGED_ROOT`, which the loader exports, rather than probing distro paths: no distribution-specific code upstream.
- **Shebangs**: `sysinfo.sh`, `netinfo.sh`, `flushdns.sh` and `jdir.sh` keep `#!/usr/bin/env bash` because they're documented as directly runnable. Other modules and `.bash_profile` have none.
- **Release attestations** use `actions/attest-build-provenance@v2`; first exercised by the v4.0.0 tag.

## Recording findings

Record date, source identity, environment, observed behaviour, evidence (command, issue, test or report), unresolved uncertainty and next verification. For architectural decisions record alternatives, rationale and affected contracts. Supersede stale findings explicitly; never commit personal data, credentials or private runtime fixtures.

## Open verification

- Native macOS (Bash 3.2 + BSD tools) has not been run for v4.0.0; only the Linux containers (including Bash 3.2 on Alpine) and native WSL Debian. Next: `make test` on a Mac.
