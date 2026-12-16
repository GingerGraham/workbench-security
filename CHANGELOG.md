# Changelog

All notable changes to `workbench-security` are documented here.

## [Unreleased]

## [1.4.0] - 2026-12-16

### Added

- **`bw-unlock` and `bw-lock`.** `bw-unlock` logs in to or unlocks the
  Bitwarden CLI, whichever it needs, sets `BW_SESSION` in the shell you are in
  and syncs. `bw-lock` locks the vault and clears it. When `enroll-luks-tpm2`
  or `rotate-luks-key` needs the vault and it is locked, it now offers to
  unlock it.
- **On WSL, `op` uses the 1Password app on Windows.** In a workbench shell,
  `op` runs the Windows CLI, `op.exe`, so it signs in through the app and
  Windows Hello. Your `OP_*` variables and file paths are carried across.
  `op run` and `op plugin` are not available this way. `wb tools install
  op-cli` offers to install `op.exe` with winget. To keep the Linux `op`, put
  `export WORKBENCH_OP_WSL_MODE=linux` in `settings.sh`.

## [1.3.2] - 2026-12-16

### Fixed

- **The TPM2 device check, the 1Password and Sonar Scanner version checks, and
  the LUKS token-type check could report a match as missing on a busy machine.**
  They passed text to `grep -q` through a pipe, which under `pipefail` fails at
  random when `grep` exits before the text is fully written. They now give
  `grep` the text directly.

## [1.3.1] - 2026-12-08

### Changed

- Updating documentation

## [1.3.0] - 2026-12-08

### Added

- **`wb tools list --status` and `wb tools upgrade` see Bitwarden desktop.**
  New `installed-bitwarden` recognises Flathub (either scope), snap, the
  `.deb`/`.rpm`, the AUR and Arch packages, the AppImage, and the Homebrew
  cask or another `Bitwarden.app` on macOS (workbench-core D148).
- **Biometric unlock for the Flathub app.** After a Flathub install or update
  the installer adds Bitwarden's polkit policy, which the sandboxed app can't
  add itself.

### Changed

- **Bitwarden prefers Flathub wherever flatpak and a Flathub remote are set
  up, on every distro, not only Fedora.** `WORKBENCH_BITWARDEN_SOURCE=native`
  keeps the release package. An existing install is updated the way it was
  installed and never gets a second copy. Flatpak installs are scoped (user,
  then system), and the installer no longer adds a Flathub remote itself.
  Administrator rights are needed only for the `.deb`/`.rpm` and the polkit
  policy.

## [1.2.1] - 2026-11-29

### Changed

- **Installing `cosign`, `trivy`, `bw-cli`, `1password`, `op-cli` or
  `sonar-scanner` on a Mac without Homebrew now says how to get it.** The stop
  used to read only "brew is required on macOS" (or "Homebrew required on
  macOS"). On a host that has workbench-distro it now names
  `wb tools install brew`; anywhere else it links https://brew.sh.

## [1.2.0] - 2026-11-23

### Added

- **A Keychain-backed `secret-tool` on macOS.** New `shell/macos.sh`, loaded
  only on macOS, defines `secret-tool store`, `lookup` and `clear` over the
  login Keychain with libsecret's own syntax, so `sonar-token-set`,
  `sonar-token-get`, `sq` and scripts written for Linux work unchanged on a
  Mac. The secret is never in a command's arguments, `store` reads the item
  back to confirm it, and only the `service` and `account` attributes are
  accepted. `wb tools install secret-tool` still refuses on macOS, now
  saying why. See "`secret-tool` on macOS" in the README.

## [1.1.1] - 2026-11-22

### Fixed

- **The ClamAV aliases (`av`, `clam`, `scan`, ...) and the `netcat` and `telnet` aliases no longer replace an alias or function you already
  have.** They are now defined through workbench-core's
  `workbench_alias_define`. When your shell already uses a name, yours is
  kept and workbench's isn't defined; the first interactive shell says so
  once, and `wb status` lists it. Before, an alias here could silently
  replace a function of the same name, and made `bashsource` fail with
  `syntax error near unexpected token '('` when a file of yours
  re-defined that function. Same names and values when nothing is in the
  way. Needs workbench-core 2.30.0 or later (`core_api: ">=1.10 <2.0"`);
  `wb update core` first.

## [1.1.0] - 2026-11-21

### Added

- **Installers for the SonarQube tools, and keyring helpers for the token.**
  `wb tools install sonar-scanner` installs the SonarScanner CLI (Linux zip
  with its bundled JRE, checked against the `.sha256` Sonar publishes;
  Homebrew on macOS; `SONAR_SCANNER_VERSION=<version>` pins a release).
  `wb tools install sonar` installs the SonarQube CLI by running
  SonarSource's own `install.sh` from a file, with `PROFILE=/dev/null` so it
  doesn't edit your shell rc file, and links it into `~/.local/bin`; that
  script does not verify the binary it downloads. `wb tools install
  secret-tool` installs libsecret's `secret-tool`. After a scanner install,
  the installer offers to store a SonarQube token in the keyring. New
  `sonar-token-set`, `sonar-token-get` and `sonar-token-clear` manage the
  token that `sq` already reads. (workbench-devtools#36)

### Changed

- **Agent and contributor guidance covers the stale-base CHANGELOG trap
  (workbench-core D115).** `AGENTS.md`, `.github/copilot-instructions.md`,
  `CONTRIBUTING.md`, the PR template and the conventional-commits skill
  checklist now say to check, before opening a PR and before any later
  push, that a release which landed on `main` since you branched hasn't
  left your `[Unreleased]` entry inside the released section, and to look
  at the Release run after merging.

## [1.0.1] - 2026-11-12

### Fixed

- **No more host aliases inside module code (workbench-core D110).**
  `shell/disk-encryption.sh` found the module directory with a bare `cd`,
  so a host `cd` function or zoxide left `_de_module_dir` wrong and the
  TPM2 enrolment could not find its PTY worker script. It and the 1Password
  Arch fallback now use `builtin cd`, and the stale-temp-dir sweep uses
  `command find`. Adds `tests/check-no-bare-cd.sh` and
  `tests/check-cd-wrapper.sh` to keep it that way.

### Changed

- **Bug report template asks for OS family and environment separately.**
  The single "Platform" dropdown is replaced by an "Operating system"
  dropdown (Fedora/RHEL, Debian/Ubuntu, Arch, SUSE, other Linux, macOS),
  an optional distribution and version field, and an "Environment"
  dropdown (directly on the OS, container, or WSL2), so a report says
  which distro it ran on and whether that was WSL2 or a container.

## [1.0.0] - 2026-10-27

### Security

- **The Trivy repository key is now pinned.** `install-trivy` trusts only the
  key with fingerprint `825AD9036F7C850E6A6FED4935B8ACA44FD9CA9F`: on
  rpm hosts the repository file points at a pinned local key
  (`gpgkey=file://…`) and stays limited to the `trivy` package; on Debian
  hosts the keyring holds only the pinned key and is rewritten on every run,
  so a host with the pre-rotation key converges. A served key without the
  pinned fingerprint stops the install before anything is written
  (workbench-core D79).
- **The 1Password CLI zip fallback is now verified.** On distros without a
  1Password repository, `install-op-cli` installs `op` only when the `op.sig`
  inside the zip verifies with `gpgv` against the pinned 1Password key, and
  refuses without `gpgv`.
- **BREAKING: AUR installs are opt-in** (workbench-core D100). On Arch,
  `install-1password` uses the AUR only with `WORKBENCH_ALLOW_AUR=true` in
  `~/.config/workbench/local/settings.sh`; without it, it prints the `yay` or
  `makepkg` command to run and fails. `install-bitwarden` uses the verified
  AppImage unless the opt-in is set. The `gpg --receive-keys` step, whose
  failure was ignored, is gone: makepkg's own `validpgpkeys` check is the
  verification. `install-1password` now also reports a failed distro install
  instead of "installation complete".
- **Interrupting `enroll-luks-tpm2`/`rotate-luks-key` removes the recovery
  key's temporary files.** Ctrl-C or TERM while the PTY transcript or the
  1Password item file exists removes it, restores your own `INT`/`TERM`
  traps, and stops the command (N17).
- **A TPM2+PIN enrollment is no longer replaced silently.** Without
  `--with-pin`, `enroll-luks-tpm2` asks before replacing an existing TPM2+PIN
  enrollment with TPM2-only (default no), and refuses with no terminal.

### Added

- **`rotate-luks-key --with-pin`**, with the same meaning as
  `enroll-luks-tpm2 --with-pin`, for the TPM2 enrollment it offers after a
  rotation.
- Listings say what each tool-gated name needs: ClamAV aliases need
  `clamscan`/`freshclam`, `sq` needs `sonar-scanner`, `netcat`/`telnet` need
  `nc`, and the disk-encryption commands name their Linux tools.

### Fixed

- **`enroll-luks-tpm2` and `rotate-luks-key` work in zsh.** The PTY worker
  was looked up with `BASH_SOURCE` inside a function, which zsh leaves
  empty, so both stopped at "worker not found".

- **`get-security-functions` now lists this module's names in zsh.** The
  hand-written getter is gone; workbench-core's generated one (Core API 1.8)
  reads the registered files instead of `BASH_SOURCE`. Its headers now read
  `<label> — functions:` / `<label> — aliases:`. The module now needs
  `core_api: ">=1.8 <2.0"`.
- **`install-op-cli`'s zip fallback no longer reports failure on success**
  when `~/.local/bin` is already on `PATH`, and its messages say
  `wb tools install op-cli`.

## [0.4.1] - 2026-10-13

### Security

- **1Password's Debian keyrings are now pinned.** `install-1password` and
  `install-op-cli` on Debian-family hosts install only the key whose
  fingerprint matches the pinned 1Password value, for both the apt
  `signed-by` keyring and the debsig-verify keyring, instead of
  `gpg --dearmor`-ing whatever the download returned; a mismatch aborts
  before apt is touched. The debsig policy is now downloaded to a temp file
  and installed only if the download succeeds (workbench-core D79).
- **The pacman Bitwarden AppImage is now verified, and the 1Password CLI
  binary fallback validates its version.** Without `yay`, `install-bitwarden`
  on Arch downloads the AppImage from the `bitwarden/clients` release and
  checks it against the SHA-256 GitHub publishes, instead of fetching it
  through a bitwarden.com redirect (aarch64 errors, since no arm64 AppImage
  is built). `install-op-cli`'s no-package-manager fallback now uses
  `curl -fsS` for the version lookup and accepts only a plain dotted version
  number before putting it in the download URL. The 1Password CLI zip itself
  is still not verified; see the pull request for why.

### Fixed

- **`install-bitwarden` no longer picks a pre-release desktop build.** The
  Bitwarden desktop asset lookup now accepts only stable `desktop-vX.Y.Z`
  releases (a `-beta.N` release listed first used to be chosen), and both it
  and the `install-bw-cli` binary fallback read 100 releases instead of 50 so
  a busy release list cannot hide the newest desktop or CLI release.
- **`enroll-luks-tpm2` no longer fails under `set -u` on bash older than
  4.4.** The optional `systemd-cryptenroll` flag arrays are now expanded with
  the empty-safe `${arr[@]+"${arr[@]}"}` idiom, since an empty array counted
  as unbound there.

## [0.4.0] - 2026-10-10

### Security

- **Downloads are now verified against the SHA-256 GitHub publishes.**
  `install-cosign` resolves the release explicitly and verifies the binary
  (falling back to cosign's checksums file), installing via temp file and
  rename so a re-install cannot splice old and new binaries; the
  `install-bw-cli` binary fallback refuses to install without a published
  digest; `install-bitwarden` (apt, dnf/yum, zypper) fetches the desktop
  package from the `bitwarden/clients` release with digest verification
  instead of an unsigned bitwarden.com redirect, and on dnf/yum prefers the
  Flathub build when `flatpak` is present. Desktop deb/rpm on aarch64 now
  errors instead of guessing. Requires Core API 1.4 (`core_api` floor
  raised to `>=1.4 <2.0`) (security review M2, M3).
- **LUKS recovery keys and the SonarQube token no longer appear in
  process argv or on disk in the clear.** The Bitwarden path pipes the item
  through `bw encode | bw create item` on stdin instead of passing the
  recovery key to `python3` and `bw` as arguments and writing it to a
  `mktemp` file; the 1Password path builds the item from `op item template
  get` and passes it with `--template` from a private 0700 directory under
  `$XDG_RUNTIME_DIR` (or `/dev/shm`) that is removed afterwards, instead of
  `notesPlain=<key>` in argv; `sq` passes the token as `SONAR_TOKEN` in the
  scanner's environment instead of `-Dsonar.token=<token>` (security
  review M5, M6).
- **1Password's repository key is now pinned and local.** On RHEL-family
  hosts, `install-1password` and `install-op-cli` write one shared repo
  definition through core's `_wb_dnf_vendor_repo`: the key is a pinned local
  copy (`gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-workbench-1password`),
  `includepkgs=1password 1password-cli` restricts what the repo can supply,
  and `repo_gpgcheck=1` is kept; it is rewritten on every run so existing
  hosts converge. On SUSE the key is imported only if it matches the pinned
  fingerprint, and `zypper --gpg-auto-import-keys refresh` is replaced by
  `zypper --non-interactive refresh`, which rejects any other key the repo
  presents. A vendor key rotation now fails the install until this module
  releases an updated pin (workbench-core D79; security review M4, R1, R2).
  Requires Core API 1.5 (`core_api` floor raised to `>=1.5 <2.0`).
- **The Trivy RPM repository is now limited to the `trivy` package and
  rewritten on every run.** `/etc/yum.repos.d/trivy.repo` gains
  `includepkgs=trivy`, and `_trivy-repo-rpm` no longer returns early when the
  file already exists, so existing hosts converge. The Trivy release lookup
  uses `curl -fsS` and reports a clear error on an HTTP failure. The repo key
  itself is not yet pinned: Aqua publishes no fingerprint for it (security
  review R1, M3).

### Added

- **`enroll-luks-tpm2 --with-pin`** enrolls TPM2 unlock that also requires a
  PIN at every boot, and plain `enroll-luks-tpm2` now says that TPM2-only
  unlock leaves a stolen, powered-off laptop booting to an unlocked disk.
  README documents the threat model (security review L8).

## [0.3.1] - 2026-09-25

### Security

- **1Password's zypper repo key refresh is now scoped to that one repo,
  not every configured repo on the host.** `zypper --gpg-auto-import-keys
  refresh` with no repo argument auto-accepts new signing keys for every
  repo configured on the system, not only the one just added (security
  review M4). Both `_1password-install-suse` and `_op-install-suse` now
  pass the `1password` repo alias explicitly.

## [0.3.0] - 2026-09-23

### Added

- **Manual `workflow_dispatch` release override.** `release.yml` now
  accepts a `bump_type` (patch/minor/major) input to force a release
  through `workbench-core`'s reusable `module-release.yml`, regardless of
  what Conventional Commits since the last tag would compute — a floor,
  never a downgrade of a higher severity already pending. Manual dispatch
  only runs from `main`. See `workbench-core`'s `docs/decisions-log.md` D67.

## [0.2.2] - 2026-09-16

### Fixed

- `enroll-luks-tpm2` and `rotate-luks-key` no longer show up in
  `wb functions`/module-getter listings on a host missing one of their
  required tools (`cryptsetup`, `blkid`, `systemd-cryptenroll`,
  `systemctl`, `python3`). Both now declare an availability predicate
  via `workbench-core`'s `_wb_alias_availability`, backed by a new
  quiet `_tpm_tools_present` twin of the existing `_tpm_require_tools`
  preflight check — no behavior change to either function's runtime
  preflight, which still logs which specific tool is missing.

## [0.2.1] - 2026-09-15

### Added

- **Agent-instruction files** (`AGENTS.md`, `CLAUDE.md`,
  `.github/copilot-instructions.md`,
  `.claude/skills/conventional-commits/SKILL.md`) — ports
  `workbench-core`'s D32 agent-instruction topology to this repo. See
  `workbench-core`'s `docs/decisions-log.md` D58.
- **Repo governance files** (`.github/PULL_REQUEST_TEMPLATE.md`,
  `.github/ISSUE_TEMPLATE/{bug_report,feature_request,config}.yml`,
  `.github/CODEOWNERS`, `CONTRIBUTING.md`, `SECURITY.md`) — ports
  `workbench-core`'s D31 governance-file topology to this repo,
  piloted on `workbench-git` first. See `workbench-core`'s
  `docs/decisions-log.md` D60.

### Fixed

- Suppressed a `gitleaks` false positive on `install-1password`'s
  documentation comment: the entropy-based `generic-api-key` rule flagged
  1Password's own published GPG signing-key fingerprint as a possible
  secret. It's meant to be public — that's how fingerprint verification
  works — so marked with an inline `gitleaks:allow` rather than treated
  as a real credential.

## [0.2.0] - 2026-09-09

### Added

- Added `installed-cosign`, `installed-trivy`, `installed-bw-cli`,
  `installed-1password`, `installed-op-cli` — reports install status to
  `wb tools upgrade`/`wb tools list --status` (workbench-core §12 D43).
  `installed-1password` also checks the flatpak-fallback install path.
  `install-bitwarden` deliberately has no predicate — see
  shell/installers.sh comment for why.

## [0.1.0] - 2026-09-09

### Added

- Initial decomposition from `workbench-precursor` (Wave C): ClamAV/netcat
  aliases, `sq`, LUKS2+TPM2 enrollment and passphrase rotation
  (`enroll-luks-tpm2`/`rotate-luks-key`) with its Python PTY-capture
  worker, and `install-cosign`/`install-trivy`/`install-bitwarden`/
  `install-bw-cli`/`install-1password`/`install-op-cli`.

### Fixed

- `sq` was an alias with `secret-tool lookup ...` baked in via command
  substitution at *definition* time — the token was captured once, when
  the file was sourced, and never refreshed for the rest of the shell
  session even if the secret rotated. Converted to a function that
  re-reads the token on every invocation.
- `_op-install-binary` used `grep -oP` (GNU-only PCRE lookbehind) to parse
  the latest 1Password CLI version, which errors on BSD grep. Replaced
  with a portable `sed` capture group (same class of issue Copilot review
  caught in `workbench-gpg`'s `_gpg_bw_logged_in`).

### Changed

- The Python PTY-capture worker is read directly from this module's own
  fetched snapshot (`workers/disk-encryption-pty-capture.py`, resolved via
  `BASH_SOURCE`) rather than deployed anywhere — `~/.ssh/`-style denylist
  concerns don't apply here, but there's no reason to deploy a file only
  one script in the same repo ever calls.
- `WORKBENCH_OS`/`WORKBENCH_DISTRO`/`WORKBENCH_ARCH` replace
  `DOTFILES_OS`/`DOTFILES_DISTRO` throughout.
- `90-local.sh` PATH-warning references now point at
  `~/.config/workbench/local/settings.sh` (D22 in `workbench-core`).
