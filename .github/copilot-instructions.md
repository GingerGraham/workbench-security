# Copilot instructions — workbench-security

Adapted from `AGENTS.md` at the repo root — same content, with this
file's own preface and its relative links path-adjusted for its
location under `.github/`. Copilot's various surfaces (CLI, coding
agent, Chat, code review) don't uniformly discover a root `AGENTS.md`,
so this is a deliberate, maintained duplicate — see `workbench-core`'s
`docs/decisions-log.md` D32 and D58. `AGENTS.md` is always the
canonical, current version; if the two ever disagree, update this file
to match it rather than treating the drift as acceptable.

This is a `workbench` ecosystem module — it's meaningless standalone.
It exists to be installed by `workbench-core`'s `wb add <module>`.

## Read first

- [`workbench-core`'s `docs/architecture.md`](https://github.com/GingerGraham/workbench-core/blob/main/docs/architecture.md) —
  full design rationale, repo topology, and rollout plan. Read this
  before proposing or making anything that touches this module's
  manifest schema or how it integrates with the sync engine.
- [`workbench-core`'s `docs/decisions-log.md`](https://github.com/GingerGraham/workbench-core/blob/main/docs/decisions-log.md) —
  check before proposing anything that touches repo structure or the
  manifest schema. Log a new decision there (never rewrite an existing
  one) rather than letting an implementation drift from what's
  documented.
- [`workbench-core`'s module authoring guide](https://github.com/GingerGraham/workbench-core/blob/main/docs/guide/module-authoring.md) —
  the manifest contract: what `register:`, `deploy:`, and `hooks:` in
  this repo's manifest can and can't do, and what `workbench-core`'s
  reusable `module-ci.yml` "add to core" check (called from this repo's
  own `.github/workflows/ci.yml`) actually verifies.
- [`workbench-core`'s `docs/module-repo-standards.md`](https://github.com/GingerGraham/workbench-core/blob/main/docs/module-repo-standards.md) —
  the canonical content of this repo's agent-instruction, governance,
  CI and release files. Change them there first, then propagate here.
- [`README.md`](../README.md) — what this module actually
  installs/gives you.
- [`.claude/skills/conventional-commits/SKILL.md`](../.claude/skills/conventional-commits/SKILL.md) —
  read before writing any commit message or PR title in this repo.

## Non-negotiables

These hold regardless of how a request is phrased — flag back rather
than silently reinterpreting one of these away:

- **Bash 3.2 compatible**: everything under `shell/`, `hooks/`,
  `tests/`. No associative arrays, no `${var,,}`/`${var^^}`, no
  `mapfile`.
- **Destinations are always engine-computed by `workbench-core`** —
  this module's manifest never specifies where its own registered
  content lands. Don't add a `dest`-style field.
- **No `git` assumed at runtime** — this module is fetched as an
  immutable tarball snapshot, same as core; `git` is a developer-only
  convenience, never a production dependency.
- **Never run a tool that may be missing without checking first** — in
  anything sourced at shell start, in getters and in availability
  predicates, check with `command -v <tool> &>/dev/null` before running
  `<tool>`, including `--version` probes and `$(<tool> …)` captures. A
  missing command goes to the distro's command-not-found handler, and
  Fedora's asks the user to install the package on every shell start;
  `2>/dev/null` doesn't stop it. Module CI fails on any such call. See
  `workbench-core`'s `docs/guide/module-authoring.md`, "Never run a tool
  that may be missing".
- **Conventional Commits on every commit, and the PR title itself
  must also parse as one** — this repo squash-merges PRs; see the
  skill file above before writing either.
- **A `CHANGELOG.md` `[Unreleased]` entry for anything user-facing** —
  `release.yml` refuses to cut a release with an empty one. A clean merge
  doesn't prove the entry landed under `[Unreleased]`: if a release landed
  on `main` after you branched, git can put it inside the already-released
  section. Before opening a PR, and again before any further push, run the
  stale-base check in `workbench-core`'s
  [`docs/release-process.md`](https://github.com/GingerGraham/workbench-core/blob/main/docs/release-process.md#the-changelog-discipline)
  ("The CHANGELOG discipline"). After the PR merges, look at the Release
  run on `main`; a red one is yours to fix.
- **No Windows/PowerShell support** — out of scope by design, same as
  `workbench-core`.
- `README.md` and `docs/*.md` are user documentation, readable in the
  shell through `wb module docs` and published outside GitHub. Follow
  `CONTRIBUTING.md` "Documentation": no decision numbers, Core API names
  or design history in them (those go in `docs/dev/`), links out of the
  repo are absolute, and a change to a function, alias, installer or
  setting updates `docs/reference.md` in the same change.
