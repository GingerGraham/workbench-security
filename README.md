# workbench-security

Security tools for your workstation: password manager apps and command-line tools, signing and scanning tools, a SonarQube token kept in your keyring, and commands that set up TPM2 unlock and key rotation for an encrypted disk.

## Why use it

- You install Bitwarden or 1Password, and their command-line tools, the same way on every distro. The installer says what it checked and what it could not.
- You can unlock an encrypted disk without typing a passphrase at every boot, and `enroll-luks-tpm2 --with-pin` keeps a PIN in front of it. Neither command ever removes your recovery key or password.
- A new recovery key is offered to your password manager, so it does not live only on a piece of paper.
- Your SonarQube token sits in the system keyring instead of in a shell history, a dotfile or a project.
- `av`, `scan` and `av-home` run ClamAV scans, and `trivy` and `cosign` install without piping a script into a shell.

## Install

Needs [workbench-core](https://github.com/GingerGraham/workbench-core) only. Only the `full` bundle includes it, so most people add it with `wb add`.

```sh
wb add security
```

New to workbench? Start with [Getting started](https://github.com/GingerGraham/workbench-core/blob/main/docs/guide/getting-started.md).

## Quick start

```sh
wb tools install bw-cli        # the Bitwarden command-line tool (or op-cli for 1Password)
bw-unlock                      # log in or unlock Bitwarden in this shell
wb tools install trivy cosign  # a vulnerability scanner, and a signature checker
av-home                        # scan /home with ClamAV, if ClamAV is installed
sonar-token-set                # keep a SonarQube token in your keyring (needs secret-tool)
enroll-luks-tpm2 --with-pin    # TPM2 unlock plus a PIN, for each LUKS2 disk you choose (Linux)
```

## What it does

### Disk encryption

`enroll-luks-tpm2` adds TPM2 unlock to a LUKS2 disk, so the disk opens at boot without your passphrase when the machine's boot chain is unchanged. `rotate-luks-key` changes the disk's passphrase. Both make sure a recovery key exists first. Without a PIN, a stolen powered-off laptop still boots to an unlocked disk. See [Disk encryption](docs/disk-encryption.md).

### Password managers

Installers for the Bitwarden desktop app and CLI, and the 1Password desktop app and CLI. A Bitwarden install is updated the way it was installed and never duplicated. `bw-unlock` opens your Bitwarden vault for the shell you are in. On WSL, `op` uses the 1Password app on Windows. See [Password managers](docs/password-managers.md).

### SonarQube

`sonar-scanner`, the SonarQube CLI, and a keyring helper. `sq` re-reads your token from the keyring each time it runs. On macOS the module provides a Keychain-backed `secret-tool`. See [SonarQube](docs/sonarqube.md).

### Scanners and signing

ClamAV aliases, and installers for `trivy` and `cosign`. See [Scanners and signing](docs/scanners.md).

## Guides

| Page | Read it when | In the shell |
|---|---|---|
| [Disk encryption](docs/disk-encryption.md) | You want TPM2 unlock for a LUKS2 disk, or to rotate its passphrase. | `wb module docs security disk-encryption` |
| [Password managers](docs/password-managers.md) | You install Bitwarden or 1Password, or their CLIs. | `wb module docs security password-managers` |
| [SonarQube](docs/sonarqube.md) | You scan code with SonarQube and want the token in your keyring. | `wb module docs security sonarqube` |
| [Scanners and signing](docs/scanners.md) | You use ClamAV, trivy or cosign. | `wb module docs security scanners` |
| [Reference](docs/reference.md) | You want every function, alias, installer, setting and file. | `wb module docs security reference` |

## Works with

- [workbench-gpg](https://github.com/GingerGraham/workbench-gpg): `bw-cli` and `op-cli` back up and restore GPG keys. See [Password managers](https://github.com/GingerGraham/workbench-gpg/blob/main/docs/password-managers.md).
- [workbench-ssh](https://github.com/GingerGraham/workbench-ssh): the Bitwarden and 1Password apps can serve your SSH keys. See [Agents](https://github.com/GingerGraham/workbench-ssh/blob/main/docs/agents.md).
- [workbench-git](https://github.com/GingerGraham/workbench-git): setting up a new identity uses a password manager. See [New identity](https://github.com/GingerGraham/workbench-git/blob/main/docs/new-identity.md).
- [workbench-desktop](https://github.com/GingerGraham/workbench-desktop): `wb tools install flatpak` sets up Flathub, which Bitwarden prefers.
- [workbench-devtools](https://github.com/GingerGraham/workbench-devtools): `bw-cli` installs through npm, which needs Node from nvm. See [Languages](https://github.com/GingerGraham/workbench-devtools/blob/main/docs/languages.md).
- [workbench-iac](https://github.com/GingerGraham/workbench-iac): tenv uses `cosign` to check the Terraform and OpenTofu binaries it downloads. See [Terraform](https://github.com/GingerGraham/workbench-iac/blob/main/docs/terraform.md).
- [workbench-distro](https://github.com/GingerGraham/workbench-distro): on macOS, most installers here need Homebrew, and that module installs it.

## Requirements

Needs workbench-core only. Every tool is optional, and installers run only when you ask.

- Disk encryption: Linux, with `cryptsetup`, `blkid`, `systemd-cryptenroll`, `systemctl` and `python3`, and a TPM2 chip for `enroll-luks-tpm2`.
- The installers need `curl`. Distro packages are installed as root, through `sudo` or `run0`.
- `secret-tool` for the SonarQube token: the `libsecret` tools on Linux, and nothing to install on macOS.

## Working on this module

See [CONTRIBUTING.md](CONTRIBUTING.md), [CHANGELOG.md](CHANGELOG.md) and [SECURITY.md](SECURITY.md). Design notes are in [docs/dev/disk-encryption.md](docs/dev/disk-encryption.md).
