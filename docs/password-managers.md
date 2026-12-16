# Password managers

This page covers installing the Bitwarden and 1Password desktop apps and command-line tools, how each one is checked, and what each install changes on your system. Read it before you install one, and when you want to know why an update behaved as it did.

## The problem

Other workbench tasks lean on a password manager. A GPG key backup is stored in one. An SSH key can be served from one. A disk recovery key is saved to one. Each of those needs a tool installed and signed in, and each distro packages these tools differently: a vendor repository, a download, Flathub, the AUR or Homebrew.

The installers here pick the route for your system and say what they could and could not check. They also keep one copy of an app. If Bitwarden is already installed, an update goes through the way it was installed, and you never end up with two.

## The four installers

| Installer | What it is | Used by |
|---|---|---|
| `bitwarden` | The Bitwarden desktop app. | [workbench-ssh](https://github.com/GingerGraham/workbench-ssh/blob/main/docs/agents.md) can use it as your SSH agent. |
| `bw-cli` | `bw`, the Bitwarden command-line tool. | [workbench-gpg](https://github.com/GingerGraham/workbench-gpg/blob/main/docs/password-managers.md) key backup and restore, and [Disk encryption](disk-encryption.md) recovery keys. |
| `1password` | The 1Password desktop app. | workbench-ssh agents, as above. |
| `op-cli` | `op`, the 1Password command-line tool. | workbench-gpg key backup and restore, and disk recovery keys. |

Run them with `wb tools install <name>`. Running the command again upgrades. `wb tools list --status` shows which are installed.

The command-line tools are what backup and restore need. The desktop apps are what an SSH agent needs. Install the ones for the job you have.

## What "checked" means

"Unverified" means that nothing checks the content you download. "Checked" means the file is compared with a SHA-256 digest that GitHub publishes for that release file, and the installer stops if there is none: no published SHA-256, no install.

A checked download proves the file you got is the one that was published for that release. It was not corrupted or changed on the way. It does not prove the project's release is trustworthy.

A **pinned key** is a signing key the installer expects by its fingerprint. It downloads the vendor's key, keeps only a key with that exact fingerprint, and lets your package manager trust nothing else for that repository. If the vendor serves a different key later, the install stops instead of trusting it.

## Bitwarden desktop

```sh
wb tools install bitwarden
```

### Which source a new install uses

On Linux, `WORKBENCH_BITWARDEN_SOURCE` in `settings.sh` decides:

| Value | A new install comes from |
|---|---|
| `auto` (the default) | Flathub, when `flatpak` and a Flathub remote are set up. Otherwise Bitwarden's own release package. |
| `flatpak` | Flathub. It stops with an error if flatpak or the Flathub remote is missing. |
| `native` | Bitwarden's own release package. |

The installer never adds a Flathub remote itself. `wb tools install flatpak` from [workbench-desktop](https://github.com/GingerGraham/workbench-desktop) sets up flatpak and Flathub.

```sh
WORKBENCH_BITWARDEN_SOURCE=native   # or: flatpak, auto (the default)
```

Any other value is an error. On macOS the setting does not apply, and the app comes from the Homebrew cask `bitwarden`.

**Flathub** installs for your user first, then for the whole system if that fails.

**Bitwarden's own release package** depends on your package manager:

| Package manager | What is installed |
|---|---|
| `apt` | The `.deb`, **checked**, through `dpkg` and `apt-get install -f`, as root. |
| `dnf`, `yum`, `zypper` | The `.rpm`, **checked**, installed as root. |
| `pacman` | The AppImage, **checked**, at `~/Applications/Bitwarden.AppImage`, with no root. With `yay` and `WORKBENCH_ALLOW_AUR=true`, the AUR package `bitwarden-bin` instead. See [AUR packages](#aur-packages-on-arch). |
| Anything else | No package. The installer tells you to set up Flathub and run it again. |

The `.deb`, `.rpm` and AppImage are for x86-64 only. On another architecture the installer says there is no verified package, and does not guess. Only stable releases are installed. A beta or release candidate is never picked.

### Updating, and the "one copy" rule

Running `wb tools install bitwarden` when Bitwarden is installed updates it the way it was installed. It never adds a second copy. It recognises these:

| Installed as | Updated by |
|---|---|
| Flathub, user or system | `flatpak update`, and the biometric policy below. |
| `.deb` or `.rpm` | The same checked download as a new install. |
| AppImage | The same checked download. |
| AUR `bitwarden-bin` | `yay`, only with `WORKBENCH_ALLOW_AUR=true`. Otherwise it prints the command to run. |
| Homebrew cask | `brew upgrade --cask bitwarden`. |
| Snap | Left to snapd. |
| Arch's own `bitwarden` package | Left to `pacman -Syu`. |
| A `Bitwarden.app` that Homebrew does not manage | Left to the app, which updates itself. |

If Bitwarden is installed more than one way, the installer says so and updates each. Remove the copies you do not use.

To switch an existing install to another source, uninstall it first, then run `wb tools install bitwarden`.

### Biometric unlock with the Flatpak

Bitwarden asks the system for permission to unlock with your fingerprint or system login through a polkit policy. A native install writes that policy itself. The Flatpak cannot, because its sandbox cannot write to `/usr/share`.

After a Flathub install or update, the installer puts the same policy in place, as root: `/usr/share/polkit-1/actions/com.bitwarden.Bitwarden.policy`.

- It is skipped when polkit already has the action `com.bitwarden.Bitwarden.unlock`.
- A policy file that is already there is never replaced. If the file exists but polkit does not list the action, the installer warns and leaves it alone.
- It needs administrator rights. Without them, the installer warns, says what to do, and carries on. The app is installed and works, and only biometric unlock is missing.
- On SELinux systems it gives the file its default label.

Then, in the app, you turn it on yourself:

1. Settings, then Security: turn on "Unlock with system authentication".
2. After each start of the app, unlock once with your master password or PIN.
3. Optional, for the browser extension: Settings, Account security, "Synchronize unlock with desktop", with the app open and unlocked.

The snap has no polkit access, so biometric unlock is not available there.

## Bitwarden CLI

```sh
wb tools install bw-cli
bw-unlock
```

### `bw-unlock` and `bw-lock`

The Bitwarden CLI keeps your vault open only for commands that have a session key in `BW_SESSION`. `bw-unlock` gets one and sets it in the shell you are in:

```sh
bw-unlock              # log in or unlock, whichever is needed, then sync
bw-unlock --no-sync    # skip the sync
bw-lock                # lock the vault and clear BW_SESSION
```

- `bw` asks for your password and two-step code itself. `bw-unlock` never sees them.
- It syncs afterwards, so an item you added in the app or on another machine is there.
- If the vault is already unlocked in this shell, it says so and does nothing.
- If logging in or unlocking fails, `BW_SESSION` is left as it was.
- The key is set in this shell only and is never written to disk. Another shell needs its own `bw-unlock`.

Without this module, the same thing by hand is `export BW_SESSION="$(bw unlock --raw)"`.

| System | What is installed |
|---|---|
| macOS | `brew install bitwarden-cli`. Without Homebrew, it stops and says how to get it. |
| Linux, with npm | The npm package `@bitwarden/cli`. If npm is not installed, the installer first looks for nvm, then installs Node.js and npm with your package manager, as root. When npm's global folder is under `/usr` or `/opt`, it installs into `~/.local` instead, so no root is needed. **Workbench adds no check of its own to this route.** npm's own package integrity is all that applies. |
| Linux, no npm possible | The release zip from GitHub, **checked**, installed to `~/.local/bin/bw`. For x86-64 and ARM. |

If you use nvm, install it first so the CLI does not pull in a system Node. `bw` then lives in your default Node's `bin` folder, which workbench-devtools puts on `PATH` before nvm loads. See [Languages](https://github.com/GingerGraham/workbench-devtools/blob/main/docs/languages.md).

## 1Password desktop app

```sh
wb tools install 1password
```

After installing, open 1Password, then Settings, Developer, and turn on "Integrate with 1Password CLI". The SSH agent is in the same Developer settings.

| System | What is installed |
|---|---|
| Fedora, RHEL and similar | 1Password's `rpm` repository, with its key pinned. Installed with `dnf` (or `yum`), as root. |
| Debian, Ubuntu | 1Password's `apt` repository, with its key pinned, plus the pinned debsig keyring. Installed as root. |
| openSUSE | 1Password's `zypper` repository, with its key pinned. Installed as root. |
| Arch | Only the AUR `1password` package, and only with `WORKBENCH_ALLOW_AUR=true`. Without it, the installer prints the command to run yourself and stops. See [AUR packages](#aur-packages-on-arch). |
| Other distros | Flathub, `com.onepassword.OnePassword`. The installer adds the `flathub` remote first if it is missing. The Flatpak has no SSH agent and no system authentication integration. |
| macOS | The Homebrew cask. |

### What the pinned repositories change

The 1Password signing key is the one with fingerprint `3FEF9748469ADBE15DA7CA80AC2D62742012EA22`.

- **Fedora and RHEL.** A repository file at `/etc/yum.repos.d/1password.repo` holds your own local copy of that key. Packages and repository metadata are both signature-checked. The repository is limited to the two packages `1password` and `1password-cli`, so it cannot supply anything else. The file is rewritten on every run so older hosts catch up.
- **Debian and Ubuntu.** A keyring at `/usr/share/keyrings/1password-archive-keyring.gpg` holds only that key, and apt trusts the repository through it alone. A source file is written at `/etc/apt/sources.list.d/1password.list`. The debsig policy file for the `.deb` comes from 1Password with **no published checksum**. It is downloaded to a temporary file first so an HTTP error can never be installed as the policy. The same pinned key is installed as the debsig keyring.
- **openSUSE.** The pinned key is imported, and the repository is added once at `https://downloads.1password.com/linux/rpm/stable/x86_64`. The refresh runs non-interactively, so any other key the repository presents is rejected, not trusted.

## 1Password CLI

```sh
wb tools install op-cli
op signin
op vault list
```

Turn on "Integrate with 1Password CLI" in the desktop app first, so `op` can use the app to unlock.

| System | What is installed |
|---|---|
| Fedora, RHEL, Debian, Ubuntu, openSUSE | The same pinned 1Password repositories as the app, package `1password-cli`. |
| macOS | The Homebrew cask `1password-cli`. |
| WSL | The Windows CLI, through `winget.exe`, after asking you. See [1Password CLI on WSL](#1password-cli-on-wsl). |
| Any other distro, including Arch | The CLI zip from 1Password, installed to `~/.local/bin/op`, with no root. It is installed **only if its detached signature `op.sig` verifies** with `gpgv` against the pinned 1Password key. A missing signature, a missing `gpgv` (package `gnupg` or `gpgv`) or a failed check stops the install. |

A zip install lacks the `onepassword-cli` group and its setgid permission, so biometric unlock through the desktop app does not work, though `op` itself does. The installer warns about this. To get the full integration, install from a package repository on a distro that has one.

## 1Password CLI on WSL

On WSL, a Linux `op` cannot talk to the 1Password app on Windows. It has its own sign-in and no Windows Hello. So in a workbench shell on WSL, `op` means the Windows CLI, `op.exe`, and so does every workbench command that uses `op`.

```sh
wb tools install op-cli    # offers: winget.exe install --id AgileBits.1Password.CLI
op vault list
```

Then, in the 1Password app on Windows: Settings, Developer, turn on "Integrate with 1Password CLI".

What happens when you run `op`:

- `op.exe` is found on your `PATH`, or where winget or the 1Password installer put it.
- Your exported `OP_*` variables, such as `OP_FORMAT` and `OP_SERVICE_ACCOUNT_TOKEN`, are passed to it. WSL does not pass them to Windows programs by itself.
- Linux paths given to `--template`, `--out-file` (`-o`), `--in-file` (`-i`), `--env-file`, and the file of `document create` and `document edit`, are translated to Windows paths. Nothing else is rewritten.

The limits:

- **No `op run`.** It would start your command on Windows, not in WSL. Use `op read` or `op inject`.
- **No shell plugins** (`op plugin`). They wrap Windows programs.
- **Scripts started outside a workbench shell use the distro's Linux `op`**, on purpose. That `op` signs in on its own, or uses `OP_SERVICE_ACCOUNT_TOKEN`.

If `op.exe` is not found and a Linux `op` is installed, the Linux one runs, with a warning. If you already have your own `op` alias or function, it is left in place, with a warning.

To keep `op` as the Linux CLI everywhere, add this to `settings.sh`, with `export` so that `wb tools` sees it too, then open a new shell:

```sh
export WORKBENCH_OP_WSL_MODE=linux    # the default is: windows
```

The installer never removes a Linux `op` you already have. It tells you the command if you want to.

## AUR packages on Arch

AUR packages are build scripts nobody at workbench has reviewed, run as you and then installed as root. Installers use them only when you opt in, in `settings.sh`:

```sh
WORKBENCH_ALLOW_AUR=true
```

It is off by default for that reason. It applies to two installers here:

- **`bitwarden`:** `yay -S bitwarden-bin`, only if you have `yay`. Without the opt-in, the installer uses the checked AppImage instead and tells you the command for the AUR package.
- **`1password`:** `yay -S 1password`, or, without `yay`, a `git clone` of the AUR package and `makepkg -si --noconfirm`. `makepkg` verifies the 1Password tarball's signature against the key named in the package's `validpgpkeys`, so the 1Password key above must be in your keyring. A missing or wrong key stops the build.

## Files and undoing it

| What | Where | Owner |
|---|---|---|
| Vendor repository and key (Fedora, RHEL, openSUSE) | `/etc/yum.repos.d/1password.repo` and a local key file | The installer rewrites them on each run |
| Vendor repository and keyrings (Debian, Ubuntu) | `/etc/apt/sources.list.d/1password.list`, `/usr/share/keyrings/1password-archive-keyring.gpg`, the debsig policy and keyring | The installer |
| Biometric policy | `/usr/share/polkit-1/actions/com.bitwarden.Bitwarden.policy` | You after it is installed. It is never replaced. |
| AppImage | `~/Applications/Bitwarden.AppImage` | The installer, on a rerun |
| `bw`, `op` zip installs | `~/.local/bin/bw`, `~/.local/bin/op` | The installer, on a rerun |

Nothing here is removed by `wb remove security`. To remove an app or CLI, use the way it was installed: your package manager, `flatpak uninstall`, `brew uninstall`, or delete the file.

## Related

- [Disk encryption](disk-encryption.md): saves a new disk recovery key to Bitwarden or 1Password.
- [Password managers](https://github.com/GingerGraham/workbench-gpg/blob/main/docs/password-managers.md) in workbench-gpg: backing up and restoring GPG keys with these tools.
- [Agents](https://github.com/GingerGraham/workbench-ssh/blob/main/docs/agents.md) in workbench-ssh: using the Bitwarden or 1Password app as your SSH agent.
- [New identity](https://github.com/GingerGraham/workbench-git/blob/main/docs/new-identity.md) in workbench-git: setting up a client or employer end to end.
- [Languages](https://github.com/GingerGraham/workbench-devtools/blob/main/docs/languages.md) in workbench-devtools: nvm and the `bw` path.
- [workbench-desktop](https://github.com/GingerGraham/workbench-desktop): `wb tools install flatpak`.
