# Working agreements for this workspace

Claude-related material for this repository lives in this `.claude/`
directory (the owner's choice): these project instructions, and memory notes
in `memory/`.

- @memory/owner-preferences.md — standing instructions from the owner
- @memory/environment-notes.md — facts about the cloud build environment

## Delegate to cheaper sub-agents (owner's standing preference, 2026-12-17)

The owner asked that work the latest **Opus** model can do well on its own be
handed to a sub-agent / sub-session running on Opus instead of being done in
the main session, to keep cost down. Apply this by default:

- **Delegate:** writing or updating documentation and reports, reviewing
  diffs (for example the platform code that cannot be built here), drafting
  CI workflows, and any self-contained coding task with a clear brief.
- **Keep in the main session:** work that depends on live build or test state
  (building, running the integration tests, packaging, committing and
  exporting the three source repositories) and decisions that span the whole
  project.
- Give each sub-agent a self-contained brief — goal, the files to read, what
  is already known, what it must not touch — and check what it returns before
  relying on it. Do not let two agents edit the same files at the same time.

## Orientation

- Resume from `reports/PROJECT_STATUS.md`; it lists what is done and what is next.
- The client (`veestadesk/`), the server (`veestadesk-server/`) and the
  `hbb_common/` fork are separate Git repositories and are **not** tracked
  here. Restore them with `scripts/setup/fetch-sources.sh`; export them with
  `scripts/release/export-sources.sh` before pushing this repository.
- Pinned upstream revisions and tool versions: `scripts/env.sh`.
- Rebranding is rule-driven: `scripts/branding/rules.py` (mapping and protected
  references), `scripts/branding/rebrand.py` (apply, idempotent),
  `scripts/test/branding-audit.py` (must report zero unexplained references).
- Never report a build or test as passing unless it was actually run.
