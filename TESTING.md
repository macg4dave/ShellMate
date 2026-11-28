# Risk-based verification

Choose the highest applicable tier from the actual changes. Existing mandatory checks still apply; the tiers add evidence, not exceptions.

| Tier | Change | Evidence |
|---|---|---|
| 0 | Prose/comments | Review diff and links. |
| 1 | Helper internals | `make lint`, `make test`; add a failing regression case. |
| 2 | Shell/profile/helper contract | Tier 1 plus `make docker-test TARGETS=bash32` and relevant Linux container targets; check output/exit codes, safe sourcing, missing tools and startup budget. |
| 3 | Installer, bootstrap, OS-specific or performance changes | Tier 2 plus `make docker-test`, disposable HOME install/upgrade/rollback, measured startup comparison; native macOS/WSL checks when affected. |

Treat login, interactive and non-interactive shell startup as distinct paths. Test sourcing, install/upgrade/uninstall in a temporary HOME; preserve existing profiles, local overrides and stable helper output. Verify missing tools, quoting, paths with spaces, repeated sourcing and failure exits. Do not install into a real home directory for testing.

Record the tested commit or dirty source identity, OS/tool/game versions, exact commands and observed exit status, actual passed/failed/ignored/skipped counts (if provided), scenarios and outcomes, baseline comparisons when relevant, missing coverage, full-diff findings and verdict (ready for review or not yet, with reason). Disclose the AI tool/model and role if used. Do not report unrun checks as passes. Required missing evidence blocks a readiness claim.
