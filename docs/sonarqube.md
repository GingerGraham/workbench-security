# SonarQube

This page covers scanning code with SonarQube using a token kept in your system keyring, and the installers for the scanner and the SonarQube CLI. It also covers the macOS `secret-tool` that makes the keyring commands work on a Mac. Read it when you run `sonar-scanner` and want the token out of your shell history and dotfiles.

## The problem

SonarQube's scanner needs an authentication token. The usual places it ends up are `~/.bashrc`, a project file, a CI snippet or a command line. Each is somewhere the token can be read, committed or seen in a process list.

Your desktop already has a place for secrets: the system keyring, which is locked when you are logged out. This module keeps the token there, and `sq` hands it to the scanner through the environment when you run it.

## How it works

A **keyring** is the desktop's secret store. On Linux it is reached through `secret-tool`, the command-line side of libsecret, and it is served by GNOME Keyring, KeePassXC or whichever Secret Service your desktop runs. On macOS it is your login Keychain.

The token is stored with two attributes, `service sonarqube` and `account scanner`. The commands below and `sq` all use that same entry.

`sq` is a function, not an alias, and that is deliberate. An alias would read the token once, when your shell starts, and keep it for the rest of the session even after you rotate it. `sq` reads the token again every time you run it:

```sh
sq -Dsonar.projectKey=my-project
```

It runs `sonar-scanner -X` with your arguments after it, and puts the token in `SONAR_TOKEN` in the scanner's environment only. The token is never in the argument list, so it does not show in `ps`. Note the `-X`: it turns on the scanner's debug output, so `sq` is much more talkative than `sonar-scanner` alone.

`sq` exists only while `sonar-scanner` is installed.

Neither `sq` nor the helpers set the server address. Give the scanner `SONAR_HOST_URL`, for example in `settings.sh`, or `sonar.host.url` in a project's `sonar-project.properties`.

```sh
SONAR_HOST_URL=https://sonar.example.com
```

## Walkthrough

```sh
wb tools install sonar-scanner     # installs the scanner, and offers to store a token
sonar-token-set                    # or store one later
sq -Dsonar.projectKey=my-project   # scan, with the token read fresh from the keyring
```

If you run `sonar-token-set`, you see `SonarQube token (input hidden):` and paste the token. Nothing is echoed.

## Commands

### `sonar-token-set`

Asks for the token with the input hidden, and stores it. The token reaches `secret-tool` on standard input, never in an argument. An empty entry stores nothing. If `secret-tool` is missing, it says to run `wb tools install secret-tool`. A stored token is replaced.

### `sonar-token-get`

Prints the stored token. It is meant for capturing:

```sh
SONAR_TOKEN="$(sonar-token-get)" some-command
```

In a terminal it adds a newline. When its output is captured, it prints none. With nothing stored, it says `No SonarQube token stored` and points at `sonar-token-set`.

### `sonar-token-clear`

Removes the stored token.

The three commands exist only while `secret-tool` does. `wb functions` lists them as waiting for it otherwise.

## Installers

### `sonar-scanner`

```sh
wb tools install sonar-scanner
SONAR_SCANNER_VERSION=8.4.0.16527 wb tools install sonar-scanner
```

- **Linux.** The SonarScanner CLI zip, which carries its own Java runtime, so you need no Java. It needs `curl` and `unzip`. It is for x86-64 and ARM.
- **Which version.** The latest from Maven Central's metadata for the same release train. Sonar publishes no "latest" pointer and its directory listing is closed.
- **Verification.** The zip is checked against the `.sha256` file Sonar publishes beside it. This is an integrity check only. The checksum and the zip come from the same host, and the `.asc` signature is not checked because no signing key is pinned.
- **Where.** `~/.local/share/sonar-scanner/` (under `XDG_DATA_HOME` if you set it), linked from `~/.local/bin/sonar-scanner`. Older versions of the same platform are deleted after the new one is in place. No root.
- **A link of yours.** `~/.local/bin/sonar-scanner` is replaced only when it is already a link that workbench made. A file or link of your own is left alone and the installer stops with a message.
- **macOS.** Homebrew (`brew install sonar-scanner`).
- **`SONAR_SCANNER_VERSION`.** Installs that release. It must look like `8.4.0.16527`, four numbers separated by dots. Sonar's download host answers a version that does not exist with HTTP 403, so a 403 usually means a mistyped version.

After the scanner is installed, the installer sets up the token. On Linux it installs `secret-tool` first if it is missing. When there is a terminal and no token is stored yet, it asks `Store a SonarQube token in the keyring now? [y/N]`. Answering no is fine. An existing token is never replaced by the installer. On macOS there is nothing to install, because a new shell has the Keychain-backed `secret-tool` below.

### `sonar`

```sh
wb tools install sonar
sonar auth login
```

The SonarQube CLI, which SonarSource currently describes as beta.

- **How it is installed.** SonarSource's own `install.sh`, taken from the `master` branch of its repository, downloaded to a file and run. It is never piped into a shell.
- **Nothing checks it.** The script does not verify the binary it downloads. **The script and the binary are unverified.**
- **Your shell config.** Workbench runs it with `PROFILE=/dev/null`, so it does not edit your shell's startup file. It links the binary into `~/.local/bin`.
- **Platforms.** Apple silicon Macs and Linux (x86-64 or ARM). An Intel Mac is refused, because the script assumes Apple silicon on every Mac.
- **A link of yours.** `~/.local/bin/sonar` is replaced only when it is already a link that workbench made.

### `secret-tool`

```sh
wb tools install secret-tool
```

The libsecret command-line tool. Linux only. The package is `libsecret` on Fedora, RHEL and Arch, and `libsecret-tools` on Debian, Ubuntu and openSUSE. It is installed as root. On a distro it does not know, it stops and tells you to install your distro's libsecret tools. On macOS it refuses, because the module already provides one.

## `secret-tool` on macOS

On macOS, the module defines a `secret-tool` shell function that keeps secrets in your login Keychain. It takes libsecret's arguments, so `sonar-token-set`, `sonar-token-get`, `sq` and any script you wrote for Linux use it unchanged. Nothing is installed. It loads with the module in a new shell, and only on macOS.

```sh
printf '%s' "$value" | secret-tool store --label="Example" service example account me
secret-tool lookup service example account me     # prints the secret, no trailing newline
secret-tool clear service example account me
```

`store` reads the secret from standard input, or asks for it with the input hidden when standard input is a terminal. `lookup` prints nothing and exits 1 when there is no such item. Items show up in Keychain Access under the `--label` you gave, or the service name.

- **The secret never appears in a command's arguments.** `store` passes it to `security -i` on standard input, so it is not visible in `ps`.
- **Only `service` and `account` are accepted, and both are required.** A Keychain item has fixed fields, not libsecret's free-form attributes. Any other attribute is refused with a message.
- **Values cannot contain a double quote, a backslash or a newline.** That includes the label.
- **`search` and `--collection` are not supported.**
- **`store` refuses an empty secret.** It then reads the item back, and fails if the Keychain does not hold what you gave it.
- **Keychain prompts.** The first read from a different program, such as a terminal other than the one that stored the item, may ask you to allow it.

## Files and undoing it

| What | Where | Removed by |
|---|---|---|
| The token | Your keyring, `service sonarqube`, `account scanner` | `sonar-token-clear` |
| The scanner | `~/.local/share/sonar-scanner/`, and a link `~/.local/bin/sonar-scanner` | Deleting them |
| The SonarQube CLI | `~/.local/share/sonarqube-cli/`, and a link `~/.local/bin/sonar` | Deleting them |

## Related

- [Reference](reference.md): every function, installer and setting in this module.
- [Scanners and signing](scanners.md): the other scanners in this module.
- [Password managers](password-managers.md): keeping other secrets, such as a recovery key.
