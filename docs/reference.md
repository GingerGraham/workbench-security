# Reference

Every function, alias, installer, setting and file this module provides. Functions and aliases link to the page that explains them. Installers are explained in the page for their topic, with one line each here.

## Functions

| Function | What it does | Explained in |
|---|---|---|
| `bw-unlock [--no-sync]` | Logs in to or unlocks Bitwarden and sets `BW_SESSION` in this shell. Defined; listed while `bw` exists. | [Password managers](password-managers.md#bw-unlock-and-bw-lock) |
| `bw-lock` | Locks the Bitwarden vault and clears `BW_SESSION`. | [Password managers](password-managers.md#bw-unlock-and-bw-lock) |
| `op` | On WSL only: runs the Windows 1Password CLI, `op.exe`. | [Password managers](password-managers.md#1password-cli-on-wsl) |
| `enroll-luks-tpm2 [--with-pin]` | Adds TPM2 unlock to a LUKS2 disk. Creates a recovery key if the disk has none. | [Disk encryption](disk-encryption.md#enroll-luks-tpm2) |
| `rotate-luks-key [--with-pin]` | Replaces the disk's passphrase, then offers to re-enrol TPM2. | [Disk encryption](disk-encryption.md#rotate-luks-key) |
| `sonar-token-set` | Stores a SonarQube token in the keyring. Defined while `secret-tool` exists. | [SonarQube](sonarqube.md#sonar-token-set) |
| `sonar-token-get` | Prints the stored token. Defined while `secret-tool` exists. | [SonarQube](sonarqube.md#sonar-token-get) |
| `sonar-token-clear` | Removes the stored token. Defined while `secret-tool` exists. | [SonarQube](sonarqube.md#sonar-token-clear) |
| `sq [scanner arguments]` | Runs `sonar-scanner -X` with the token read from the keyring. Defined while `sonar-scanner` exists. | [SonarQube](sonarqube.md#how-it-works) |
| `secret-tool` | A Keychain-backed version of libsecret's tool. Defined on macOS only. | [SonarQube](sonarqube.md#secret-tool-on-macos) |
| `get-security-functions` | Lists the functions and aliases this module defines. | |

`wb functions` shows everything above and lists the commands that are waiting for a tool.

## Aliases

Each alias exists only while the tool it runs is installed.

| Alias | Runs | Needs | Explained in |
|---|---|---|---|
| `av`, `clam`, `scan` | `sudo clamscan -r` | `clamscan` | [Scanners](scanners.md#clamav) |
| `av-home`, `clam-home` | `sudo nice -n 15 clamscan --bell -i -r /home` | `clamscan` | [Scanners](scanners.md#clamav) |
| `av-update`, `clam-update` | `sudo freshclam` | `freshclam` | [Scanners](scanners.md#clamav) |
| `netcat`, `telnet` | `nc` | `nc` | Below |

### `netcat` and `telnet`

Both are plain aliases of `nc`. `telnet` is not a telnet client. It is `nc`, which takes a host and a port in the same order, so `telnet example.com 25` opens a raw connection. It does not negotiate telnet options.

## Installers

Run installers with `wb tools install <name>`. Running the command again upgrades the tool. `wb tools list --status` shows which are installed. [Commands](https://github.com/GingerGraham/workbench-core/blob/main/docs/guide/commands.md#wb-tools) in the core guide explains `wb tools`.

"Unverified" means that nothing checks the content you download. "Checked" means the file is compared with a SHA-256 digest published by its project or by GitHub, and the installer stops if there is none to compare with. A **pinned key** is a signing key the installer expects by its fingerprint. A checked download proves the file arrived intact. It does not prove the project's release is trustworthy.

| Installer | Installs | Verification | Explained in |
|---|---|---|---|
| `cosign` | cosign, a Sigstore signature tool | **Checked** on Linux. Homebrew on macOS. | [Scanners](scanners.md#cosign) |
| `trivy` | trivy, a vulnerability scanner | A package from Trivy's repository, with a pinned key. Homebrew on macOS. | [Scanners](scanners.md#trivy) |
| `bitwarden` | The Bitwarden desktop app | Depends on the route. Flathub, a package, a checked AppImage, or a Homebrew cask. | [Password managers](password-managers.md#bitwarden-desktop) |
| `bw-cli` | `bw`, the Bitwarden CLI | npm, with no check added by workbench. Otherwise a **checked** zip. | [Password managers](password-managers.md#bitwarden-cli) |
| `1password` | The 1Password desktop app | A package from 1Password's repository, with a pinned key. | [Password managers](password-managers.md#1password-desktop-app) |
| `op-cli` | `op`, the 1Password CLI. On WSL, the Windows `op.exe`. | A package with a pinned key, or a zip whose signature is verified. On WSL, winget's own checks. | [Password managers](password-managers.md#1password-cli) |
| `sonar-scanner` | SonarScanner CLI | **Checked** on Linux, against the checksum Sonar publishes beside it. Homebrew on macOS. | [SonarQube](sonarqube.md#sonar-scanner) |
| `sonar` | The SonarQube CLI | **Unverified.** | [SonarQube](sonarqube.md#sonar) |
| `secret-tool` | libsecret's `secret-tool`, on Linux | A distro package. | [SonarQube](sonarqube.md#secret-tool) |

Packages that these installers add from your distro or a vendor repository are installed as root, through `sudo`, or `run0` where `sudo` is not available to you. Zip and binary installs go under your home folder and need no root.

## Settings

Settings for this module go in `settings.sh` (`wb settings edit`). A setting that only one command reads can instead be put in front of that command.

| Name | Default | Effect | Where to set it |
|---|---|---|---|
| `WORKBENCH_OP_WSL_MODE` | `windows` | On WSL, what `op` means: `windows` for `op.exe`, `linux` for a Linux `op`. See [Password managers](password-managers.md#1password-cli-on-wsl). | `settings.sh`, with `export` |
| `WORKBENCH_BITWARDEN_SOURCE` | `auto` | Where a new Linux install of the Bitwarden desktop app comes from: `auto`, `flatpak` or `native`. See [Password managers](password-managers.md#which-source-a-new-install-uses). | `settings.sh` |
| `WORKBENCH_ALLOW_AUR` | `false` | Lets installers use AUR packages on Arch. Off because an AUR package is an unreviewed build script. See [Password managers](password-managers.md#aur-packages-on-arch). | `settings.sh` |
| `SONAR_SCANNER_VERSION` | the latest release | The scanner release `wb tools install sonar-scanner` installs, such as `8.4.0.16527`. | Before the command |
| `SONAR_HOST_URL` | unset | The SonarQube server. The scanner reads it. Nothing in this module sets it. | `settings.sh` |
| `BW_SESSION` | unset | A Bitwarden session key, set by `bw-unlock`. A new disk recovery key is offered to Bitwarden once the vault is unlocked. | Your shell, per session |
| `TMPDIR` | `/tmp` | Where the disk commands put their short-lived files when `/dev/shm` is not usable. | Your environment |
| `XDG_DATA_HOME` | `~/.local/share` | Where the SonarScanner and SonarQube CLI installs go. | Your environment |

### Variables the module sets

| Name | When | Value |
|---|---|---|
| `SONAR_TOKEN` | Only inside the one `sonar-scanner` process that `sq` starts | The token from the keyring |
| `BW_SESSION` | After `bw-unlock`, until `bw-lock` or the shell ends | The session key from `bw` |
| `WSLENV` | On WSL, only for the one `op.exe` process that `op` starts | Your `WSLENV`, plus each exported `OP_*` name |

## Files

| File or folder | Who owns it | Does an update touch it? |
|---|---|---|
| The module's shell files | workbench, loaded at shell start | Yes. Do not edit them. |
| `~/.config/workbench/local/settings.sh` | You | No |
| The `sonarqube` / `scanner` keyring entry | You, through `sonar-token-set` and `sonar-token-clear` | No |
| `~/.local/bin/cosign`, `bw` and `op` (zip installs) | The installers, so a rerun replaces them | Only by running the installer again |
| `~/.local/share/sonar-scanner/`, `~/.local/share/sonarqube-cli/`, and their links in `~/.local/bin` | The installers | Only by running the installer again |
| `~/Applications/Bitwarden.AppImage` | The installer | Only by running it again |
| Vendor repository files and keyrings under `/etc` and `/usr/share/keyrings` | The installers, rewritten on each run | Only by running the installer again |
| `/usr/share/polkit-1/actions/com.bitwarden.Bitwarden.policy` | You, once installed | Never replaced |
| Temporary files of the disk commands | The commands, deleted after use | Not applicable. See [Disk encryption](disk-encryption.md#files-and-undoing-it). |

Removing the module (`wb remove security`) does not uninstall anything the installers added, does not remove a keyring entry and does not touch your `settings.sh`.

## Related

- [Disk encryption](disk-encryption.md), [Password managers](password-managers.md), [SonarQube](sonarqube.md) and [Scanners and signing](scanners.md): the concepts behind these entries.
