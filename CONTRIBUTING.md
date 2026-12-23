# Contributing to workbench-security

This is a `workbench` ecosystem module — it doesn't stand alone. It's
installed into a machine via `workbench-core`'s `wb add security`. Full
design rationale lives in `workbench-core`'s
[`docs/architecture.md`](https://github.com/GingerGraham/workbench-core/blob/main/docs/architecture.md)
and [`docs/decisions-log.md`](https://github.com/GingerGraham/workbench-core/blob/main/docs/decisions-log.md)
— check both before proposing anything that touches this module's
manifest schema or how it integrates with the sync engine.

## Non-negotiables

- **Bash 3.2 compatible** — see [below](#bash-32-compatibility).
- **Destinations are always engine-computed by `workbench-core`** — this
  module's manifest never specifies where its own registered content
  lands. Don't add a `dest`-style field to `register.shell[]` entries.
- **No `git` assumed at runtime** — this module is fetched as an
  immutable tarball snapshot; `git` is a developer-only convenience.
- **No Windows/PowerShell support** — out of scope by design, same as
  `workbench-core`.

## Dev setup

This repo isn't installed standalone. To develop against your own
working branch, from a machine that already has `workbench-core`
installed:

```sh
git clone https://github.com/GingerGraham/workbench-security.git
cd workbench-security

# if not already registered on this machine:
wb add security

# point this module's tracking at your working branch:
wb dev security
# — or directly:
wb track security --branch <your-branch>
```

`wb dev`/`wb track --branch` fetches a **separate**, independently
synced snapshot of your branch — your own editing clone and
workbench's fetched snapshot are two copies on disk by design, not
drift. See `workbench-core`'s `docs/architecture.md` §9.6.

## Making a change

### Commit messages

Every commit is [Conventional Commits](https://www.conventionalcommits.org/):

```
<type>[!]: <subject>

[optional body]

[BREAKING CHANGE: <description>]
```

- `type` is one of `feat` (minor bump), `fix`/`perf` (patch bump), or
  `refactor`/`docs`/`test`/`chore`/`ci`/`build` (no version effect).
- A `!` right after `type`, or a `BREAKING CHANGE:` footer, forces
  **major** regardless of `type`.
- No `scope` convention here — unlike `workbench-core`, this repo has no
  per-file registered-script version to bump individually, so there's
  nothing for a scope to disambiguate.
- This repo squash-merges PRs, and the **PR title itself** must also
  parse as Conventional Commits — `module-pr-check.yml`'s
  `pr-title-format` job fails the PR otherwise.

### CHANGELOG

Add an entry to `CHANGELOG.md`'s `## [Unreleased]` section, under the
[Keep a Changelog](https://keepachangelog.com/) heading it belongs
under, in the same PR that makes the change. `release.yml` refuses to
cut a release if a real version bump is pending but `[Unreleased]` is
still empty. If a release landed on `main` after you branched, check that
your entry still sits under `[Unreleased]` before you push; a clean merge
doesn't prove it. See the stale-base check in `workbench-core`'s
[`docs/release-process.md`](https://github.com/GingerGraham/workbench-core/blob/main/docs/release-process.md#the-changelog-discipline).

### Documentation

`README.md` and `docs/*.md` are user documentation. `wb module docs`
prints them in the shell and they're published outside GitHub. For the
layout, see the
[Module documentation](https://github.com/GingerGraham/workbench-core/blob/main/docs/module-repo-standards.md#module-documentation)
section of `workbench-core`'s `docs/module-repo-standards.md`.

These rules extend the "Documentation" section of `workbench-core`'s
`CONTRIBUTING.md`:

- **Write for someone using the module.** Explain why before how. Say what a command does for them, not how it's built.
- **Plain, literal language.** Short sentences and short paragraphs. Address the reader as "you". British spelling, matching core.
- **Nothing from design or history in `README.md` or `docs/*.md`.** That means:
  - no D-numbers;
  - no `ARCHITECTURE.md`, `decisions-log`, `contracts/` or "principle N";
  - no Core API function or variable names (`workbench_alias_define`, `_wb_layers_settle`, `WORKBENCH_PROMPT_SET`);
  - no manifest field names (`register:`, `overrides_src`, `layers:`, `deploy:`);
  - no `workbench-precursor`, `dotfiles`, Ansible or `host_vars` history;
  - no decision dates such as "2026-10 decision".

  Replace a dated decision with a plain statement of what happens, for example "Nothing checks this script's contents. Its project publishes no signature or checksum." The material itself moves to `docs/dev/`, the only place D-numbers, Core API names and design rationale may appear.
- **Safety statements survive the rewrite.** Keep their full meaning, with every condition attached:
  - what runs as root;
  - what is downloaded unverified;
  - what a checksum does and doesn't prove;
  - opt-ins such as `WORKBENCH_ALLOW_AUR` and `WORKBENCH_GIT_CONTEXT_EXPORT_TOKEN`, and why each is off by default;
  - threat models (TPM2-only unlock, the multiplexing window, an exported token being readable by child processes);
  - anything that is never touched or never deleted.

  Cut words around them, never the statement.
- **Behaviour comes from the code, not the old README.** Before writing about a function, read it. Where the README and the code disagree, write what the code does and flag the mismatch in the PR.
- **Links:**
  - Within a module, use relative links.
  - To another module or to core, use absolute `https://github.com/GingerGraham/workbench-<x>/blob/main/...` URLs.
  - To core, link to `docs/guide/` pages only, never `docs/architecture.md`, `docs/decisions-log.md` or `contracts/`.
  - `docs/dev/` may link anywhere.
- **Consistent example names in every module:**
  - Contexts: `Personal` and `Acme`.
  - Providers: `GitHub` and `AzureDevOps`.
  - Emails: `you@example.com` and `you@acme.example`.
  - Key IDs: obviously fake hex such as `0xABCD1234EF567890`.
  - Projects base: `~/Projects`.
- **Standalone wording:** "Needs workbench-core only." Never "meaningless standalone".

A change that adds, removes or changes a function, alias, installer or setting updates `docs/reference.md` and the concept page for it in the same PR.

### Tests

If this module has a `tests/` suite, run its `check-*.sh` scripts
directly before pushing — `module-ci.yml` runs the same suite on
`ubuntu-latest` and `macos-latest`. A pull request that changes only
documentation, and every run on `main`, runs `ubuntu-latest` only.
Validate the manifest with
`lib/manifest/validate.sh` from a `workbench-core` checkout (or let CI
do it for you).

### Release candidates

A merge to `main` that carries a `feat`, `fix`, `perf` or `!` is
released straight away. To let people try a change first, cut a release
candidate from your branch when you open the PR:

1. Merge `main` into your branch. A branch that would release as a
   version that is already out can't have a candidate.
2. Title the PR with the type of your branch's highest-severity commit,
   and `!` if any commit is breaking. The candidate's version comes from
   your commits and the release's from the title, so a mismatch is
   refused.
3. Open the PR as a **draft**, and write "Pending" under "Release
   candidate" in the description.
4. Start the candidate: `gh workflow run release-candidate.yml --ref
   <your-branch>`, or **Actions → Release candidate → Run workflow** on
   your branch. It runs this module's full CI on every platform, then
   publishes `vX.Y.Z-rc.N` as an immutable pre-release.
5. The workflow comments the candidate and its link on your PR. Copy the
   link into "Release candidate", newest first.
6. Testers run `wb track security --rc`, and `wb track security --latest`
   to go back. After a change that needs testing again, cut another
   candidate; each one counts up (`-rc.2`, `-rc.3`).
7. Once a candidate has been tried, mark the PR ready for review. Merging
   it releases `vX.Y.Z`, and everyone on `--rc` moves to it by themselves.

A PR that wouldn't release (`docs`, `chore`, `ci`, `test`, `refactor`,
`build`) opens as a normal PR, with "None: nothing here releases".

### Bash 3.2 compatibility

Everything under `shell/`, `tests/` must run under Bash 3.2:
no associative arrays, no `${var,,}`/`${var^^}`, no `mapfile`. This
mirrors `workbench-core`'s own constraint — see its `CONTRIBUTING.md`
for the full rationale.
