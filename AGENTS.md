# AGENTS.md — rules for AI coding agents (Codex, Claude Code, Copilot, …)

This is the **single source of truth** for AI agent instructions in this repo.
`CLAUDE.md` imports it and `.github/copilot-instructions.md` points to it, so edit
rules here, not there.

## What ShellMate is

ShellMate is a version-controlled **Bash** login profile for **macOS and Linux**:
a small set of safe, opt-in helpers (`sysinfo`, `netinfo`, `extract`, `flushdns`, `motd`,
`jd`/`jdir`, `pathinfo`, macOS-only `cdf`/`gosu`) loaded from `~/.bash_profile`.
Priorities, in order: **never break the user's shell → portable → fast startup → features.**

## Layout

| Path | Purpose |
| --- | --- |
| `.bash_profile` | Entry point. Resolves its own dir (even via symlink), loads `profile.d/*.sh`, honors toggles + local overrides. |
| `profile.d/*.sh` | One module per feature. `10-common.sh` = shared helpers (`has_cmd`, `path_prepend`); `osx.sh` / `linux.sh` are OS-gated. |
| `scripts/install.sh` | Conservative installer (copy or `--link-repo`, backups, `--dry-run`, `--yes`). |
| `scripts/bootstrap-*.sh` | Optional dependency installers; must support `--dry-run`. |
| `tests/*.sh` | Plain-bash tests run by `make test`. All use a throwaway `$HOME` and source `tests/_root.sh`, so `SHELLMATE_ROOT=<dir> make test` tests an installed copy: use `$sm_root`/`$sm_profile` for runtime files, `$repo_root` for repo tooling. |
| `docker/`, `scripts/docker-test.sh` | Disposable Linux test containers (ubuntu, debian, fedora, bash 3.2). |
| `docs/v2.0/` | Contracts and roadmap — read before changing behavior. |

## Contracts you must not break

Read the relevant doc before touching that area:

- **`docs/v2.0/compatibility_contract.md`** — Bash **3.2** (macOS `/bin/bash`) and 4.x+ are both supported; install paths are part of the contract.
- **`docs/v2.0/helper_contract.md`** — `-h/--help` exits 0; unknown flag exits 2 with `<helper>: unknown option`; runtime error exits 1; missing optional tool ⇒ `N/A`, never a failure; `--kv` keys and **key order** are stable API.

### Safe-to-source (non-negotiable)

Sourcing `.bash_profile` or any `profile.d/*.sh` must **not**: make network calls,
prompt, hang, run slow/heavy pipelines, write outside normal shell state, or print
to stdout. Warnings go to stderr and only in interactive shells (`__bp_warn`).
Every file is loaded between `__bp_guard_on`/`__bp_guard_off`, which neutralise `exit`, `logout` and `set -e` so a mistake can't close the user's terminal.
Startup has a time budget enforced by `tests/perf-startup.sh` — do expensive work
lazily inside the helper function, not at source time.

## Bash rules

- **Bash 3.2 compatible.** No associative arrays (`declare -A`), `mapfile`/`readarray`, `${var,,}`/`${var^^}`, `|&`, `&>>`, `coproc`, negative array indices, or `declare -n`. Guard `"${arr[@]}"` on possibly-empty arrays under `set -u`.
- Guard every non-portable command: `command -v foo >/dev/null 2>&1` (or `has_cmd foo`) and/or `[[ "$(uname -s)" == Darwin ]]`. Fail soft with a clear message.
- macOS ships BSD tools (`sed -i ''`, `stat -f`, `date` without `%N`, no `numfmt`/`timeout` by default). Don't assume GNU flags.
- Module files are **sourced**: no `set -e`/`set -u`/`exit` at top level; use `local` in functions; prefix private helpers `_<module>_…` to avoid polluting the user's namespace.
- Quote expansions, avoid `eval`, keep `shellcheck --shell=bash` clean. Disable a check only inline, with a reason.
- Function style matches the file you're in; keep banner-comment grouping.
- No new heavy dependencies. No secrets, tokens, or personal hostnames/IPs in any file.

## Workflow

```bash
make lint          # shellcheck (needs shellcheck installed)
make test          # full suite: smoke, perf, safe-source, missing-deps, helper contract, hygiene
make docker-test   # same suite + a real install, in ubuntu/debian/fedora/bash3.2 containers
make docker-test TARGETS="bash32"   # quickest way to catch Bash 4+ syntax
```

- Run `make lint` and `make test` before calling work done (`make hooks` makes git run them on every commit); run `make docker-test TARGETS=bash32` for anything touching shell syntax if Docker is available. Report failures honestly — don't weaken a test to make it pass.
- New helper or new `--kv` key ⇒ update `docs/v2.0/helper_contract.md` **and** `tests/helper_contract.sh`. Ask before adding flags that aren't in the helper contract.
- User-visible change ⇒ update `readme.md` (keep it beginner-friendly) and add a line under `## Unreleased` in `docs/v1.0/CHANGELOG.md`.
- Roadmap status markers: ✅ done, ⏳ in progress, 🟡 not started.
- Small, focused commits. Don't commit or push unless asked.

## Naming and downstream packaging

The project was renamed from *My-Mac-Bash-profile* to **ShellMate**, and the old
runtime names are gone: `~/.shellmate`, `~/.config/shellmate/` (and the state/cache
equivalents), `shellmate_doctor`, `__SHELLMATE_*`. These names, the `BASH_PROFILE_*`
and `SHELLMATE*` variables, and the release tarball layout are part of the
compatibility contract. Don't rename them ad hoc; ask first.

Distributions package ShellMate read-only (see "Downstream packaging" in
`docs/v2.0/compatibility_contract.md`). Never write into the install root, keep
`.bash_profile` working under any file name, and add no distribution-specific code.
A helper that starts using a new external command ⇒ update `docs/v2.0/dependencies.tsv`.

## When unsure

Follow existing patterns in neighboring code. If the intended behavior or a
contract question is ambiguous, ask instead of guessing.

## Engineering scope and evidence

- Inspect the implementation, tests, current diff and relevant open issues/PRs before changing code. Preserve unrelated work and report when GitHub is unavailable.
- Keep one owner for each policy or operation. Search for reusable helpers before adding code; combine real duplication and remove superseded implementations without breaking public contracts.
- Make only the requested change and necessary tests/docs. Prefer one logical change per PR; around 400 changed lines is a review signal, not a hard limit. Explain larger reviewable stages first.
- Add a regression test that fails before a bug fix where the available tooling permits; new behaviour needs verification. Never weaken assertions, hide failures or invent test results.
- Review the entire diff. Record exact commands, source identity, environment, actual pass/fail/ignored/skipped counts where available, missing coverage and a readiness verdict. A successful build or static check alone is not functional verification.
- Commit, push, publish or open/merge PRs only within the user's authorisation. Do not make live system changes to prove a fix.
- Record durable discoveries and decisions in the handoff; avoid duplicating existing contracts, and keep user documentation consistent with visible behaviour.

Treat login, interactive and non-interactive shell startup as distinct paths. Test sourcing, install/upgrade/uninstall in a temporary HOME; preserve existing profiles, local overrides and stable helper output. Verify missing tools, quoting, paths with spaces, repeated sourcing and failure exits. Do not install into a real home directory for testing.

Read [testing](TESTING.md) and [handoff](HANDOFF.md) before changing or verifying behaviour. Preserve all existing project-specific contracts and checks.
