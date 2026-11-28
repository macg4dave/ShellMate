# Engineering handoff

Keep durable technical findings, not session logs or duplicate documentation.

## Existing constraints

Bash 3.2 and 4+ are contractual targets; container Bash 3.2 does not establish native macOS compatibility. Runtime identifiers intentionally retain the legacy name. See `AGENTS.md` and the compatibility/helper contracts in `docs/v2.0/`.

These are documentation-derived observations, not new runtime evidence.

## Recording findings

Record date, source identity, environment, observed behaviour, evidence (command, issue, test or report), unresolved uncertainty and next verification. For architectural decisions record alternatives, rationale and affected contracts. Supersede stale findings explicitly; never commit personal data, credentials or private runtime fixtures.
