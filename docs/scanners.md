# Scanners and signing

This page covers the ClamAV aliases, and the installers for `trivy` (a vulnerability scanner) and `cosign` (a signature checker). Read it when you want to scan a machine for malware, scan an image or a folder for known vulnerabilities, or check that a download was signed.

## ClamAV

ClamAV scans files for malware. This module does not install it. Install `clamav` with your distro's package manager. The aliases below exist only while `clamscan` is installed, and the update aliases only while `freshclam` is.

Every alias runs with `sudo`, so it can read files owned by other users.

| Alias | Runs | Use it for |
|---|---|---|
| `av`, `clam`, `scan` | `sudo clamscan -r` | Scanning a path you name, recursively. Prints every file it checks. |
| `av-home`, `clam-home` | `sudo nice -n 15 clamscan --bell -i -r /home` | Scanning all of `/home`. Prints only infected files. |
| `av-update`, `clam-update` | `sudo freshclam` | Updating the signature database. |

The three names in the first row are the same command. So are the pairs in the other rows. Pick whichever you remember.

```sh
av ~/Downloads             # scan one folder, listing every file
av-home                    # scan every home directory, quietly
av-update                  # fetch the latest signatures
```

Details worth knowing:

- `av-home` prints `[INFO] Scanning /home` first. It runs at low priority (`nice -n 15`), so the machine stays usable while it works. `-i` limits the output to infected files, and `--bell` sounds the terminal bell for each one.
- `av` needs a path. With none, `clamscan` scans the current directory.
- Signatures go out of date. Run `av-update` before an important scan.
- ClamAV only reports. Nothing here deletes or quarantines a file.

## trivy

```sh
wb tools install trivy
trivy image alpine:3.20        # scan a container image
trivy fs .                     # scan a project folder
```

Trivy scans images, folders, repositories and infrastructure code for known vulnerabilities, secrets and misconfigurations. This module only installs it. Its commands are Trivy's own.

- **Fedora, RHEL and similar.** It adds Trivy's package repository for `dnf` or `yum`, and installs `trivy` from it. The repository's key is pinned to a fingerprint stored in this module, so a different key is refused. The repository is limited to the one package `trivy`. The repository publishes no signed metadata, so only the package signature is checked.
- **Debian and Ubuntu.** The same, with `apt`. The key goes in `/usr/share/keyrings/trivy.gpg`, and only that repository may use it.
- **macOS.** Homebrew (`brew install trivy`, or `brew upgrade trivy`).
- **Updating.** Run the installer again. It asks GitHub for the latest release, and does nothing when that version is already installed. Otherwise the package manager upgrades it.
- **Other distros.** It stops with a message. Install Trivy by the method on its own site.

Installing on Linux needs root, through `sudo` or `run0`. Nothing else here does.

## cosign

```sh
wb tools install cosign
cosign version
```

Cosign checks and creates signatures made with Sigstore. The iac module uses it to check the Terraform and OpenTofu downloads that `tenv` fetches. See [Terraform](https://github.com/GingerGraham/workbench-iac/blob/main/docs/terraform.md).

- **Linux.** It downloads the release binary for x86-64 or ARM to `~/.local/bin/cosign`. No root.
- **Why not verify it with cosign.** It cannot check itself. The binary is **checked** against the SHA-256 that GitHub publishes for the release file. When GitHub shows none, it uses `cosign_checksums.txt` from the same release. With no digest from either, nothing is installed. Both checks prove the file arrived intact. They do not prove who built it.
- **Replacing it.** The new binary is written beside the old one and renamed over it, so a failed update never leaves half of each.
- **macOS.** Homebrew (`brew install cosign`).
- **On the path.** `~/.local/bin` must be on your `PATH`. The installer says so when it is not.

## Related

- [Reference](reference.md): every alias, installer and setting in this module.
- [SonarQube](sonarqube.md): scanning code quality with a keyring token.
- [Terraform](https://github.com/GingerGraham/workbench-iac/blob/main/docs/terraform.md): where `cosign` is used.
