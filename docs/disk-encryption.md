# Disk encryption

This page covers two commands, `enroll-luks-tpm2` and `rotate-luks-key`. The first lets an encrypted Linux disk unlock itself at boot using your machine's TPM2 chip, optionally with a PIN. The second changes the disk's passphrase. Read the concepts and the threat model before you run either one. Linux only.

## The problem

You encrypt your laptop's disk so that a thief cannot read it. The cost is a passphrase at every boot, and in practice people choose a short one or stop rebooting.

A TPM2 chip can remove that cost. It holds a secret and releases it only when the machine boots the software it expects. The disk then unlocks by itself on your own machine, and not on a different machine or from a disk taken out of yours.

That convenience has a limit that matters, and it is the first thing to understand. If the thief takes the whole laptop, the laptop is still "your machine", and it unlocks. A PIN closes that gap.

## Concepts

### LUKS2 and key slots

**LUKS2** is the standard disk encryption format on Linux. Your files are encrypted with one random key, the **volume key**. The volume key is never typed. It is stored in the disk's header, and the header keeps a copy of it locked by each secret that is allowed to open the disk.

Each of those locked copies is a **key slot**. A slot is one way in. Any one of them unlocks the disk, and removing one does not re-encrypt your files. Removing the last one makes the disk unreadable for ever.

A typical disk has these slots:

| Type | What unlocks it |
|---|---|
| `password` | The passphrase you chose when you installed the system. |
| `recovery` | A long generated key you keep somewhere safe. |
| `tpm2` | A secret sealed inside the TPM2 chip. |

`systemd-cryptenroll`, the tool both commands use, lists slots by these types, and so does this module. Which slot number each one gets is decided by the tools and is not something you set.

### The TPM2 chip and PCRs

A **TPM2** is a small chip, or a function of your CPU's firmware, that stores secrets and can **seal** one: it will release the secret only if the machine is in a particular state.

The state comes from **PCRs**, platform configuration registers. As the machine boots, each stage (firmware, option ROMs, boot loader and so on) is measured into a PCR, which means a fingerprint of that stage is mixed in. The result is a value that depends on everything that ran. If any measured stage changes, the value changes.

When you enrol, the TPM seals the disk secret against the PCR values of that moment. At boot it releases the secret only if the values match. This module seals against four PCRs, written `0+2+5+7`:

| PCR | What it measures |
|---|---|
| 0 | The firmware code (UEFI, BIOS). |
| 2 | Extended executable code, such as option ROMs on add-in cards. |
| 5 | The disk's partition table. |
| 7 | The Secure Boot state: whether it is on, and which keys it trusts. |

A change to any of these stops the automatic unlock. That means a firmware update, a new add-in card with its own firmware, repartitioning the disk, or a change to Secure Boot keys or state. The disk then asks for your passphrase or your recovery key, and you can still get in. To restore automatic unlock for the new state, run `enroll-luks-tpm2` again. It replaces the old TPM2 slot.

PCR 4, which measures the boot loader, is not in this set. A boot loader or kernel update does not by itself change the values this module seals against.

### The recovery key

A **recovery key** is a long generated string that opens the disk when nothing else will. That is the day the TPM stops releasing the secret, or you forget the passphrase. It is shown once, when it is created. If you do not keep it, it does not exist anywhere.

Both commands make sure a recovery key exists before they touch anything else. When one is missing, they create it for you. They never replace or remove an existing one.

## The threat model

`enroll-luks-tpm2` on its own sets up TPM2-only unlock. The disk unlocks automatically whenever this machine boots its unmodified boot chain.

**What that protects against.** A disk that is removed from the machine. Without this machine's TPM2 and boot chain, the disk will not unlock.

**What it does not protect against:**

- **The whole machine being stolen.** A stolen, powered-off laptop boots to an unlocked root filesystem. Only the login screen protects the data.
- **Attacks on a running system.** DMA-capable ports, TPM bus sniffing on discrete TPMs, and flaws in the login or lock screen all remain.

`enroll-luks-tpm2` prints a reminder of the first point every time you run it without `--with-pin`.

### Why use `--with-pin`

`--with-pin` also requires a PIN at every boot. You type it before the system starts, and the TPM checks it. A thief who takes the whole laptop now faces a PIN before the disk unlocks, which is the case TPM2-only unlock leaves open.

The price is that you type something at every boot, much shorter than a full passphrase. If your laptop never leaves a locked room, TPM2-only may be enough. For a laptop that travels, use the PIN.

```sh
enroll-luks-tpm2 --with-pin
```

## How it works

For each LUKS2 disk it finds, `enroll-luks-tpm2` does this, and only after you say yes for that disk:

1. Checks that the tools and a TPM2 device exist.
2. If the disk already has a TPM2+PIN slot and you did not give `--with-pin`, asks before replacing it. See [A PIN is never dropped silently](#a-pin-is-never-dropped-silently).
3. Makes sure a recovery key exists, and creates one if not.
4. Removes the disk's existing `tpm2` slot, if it has one, and enrols a new one against PCRs `0+2+5+7`. Only the `tpm2` slot type is ever removed.
5. Shows the new slot table.

`rotate-luks-key` changes the passphrase through `cryptsetup luksChangeKey`. It then makes sure a recovery key exists, and offers TPM2 unlock when the disk has none yet and a TPM2 is present.

Both commands call `sudo`, and `sudo` asks for your password when it needs it.

## Walkthrough

Check that a TPM2 is present:

```sh
sudo systemd-cryptenroll --tpm2-device=list
```

A usable TPM2 appears as a `/dev/tpm…` path. With none listed, `enroll-luks-tpm2` stops with "no usable TPM2 device found".

Run the enrolment:

```sh
enroll-luks-tpm2 --with-pin
```

```text
[INFO] Found LUKS2 partition: /dev/nvme0n1p3
  Register TPM2 for /dev/nvme0n1p3? [y/N]: y
[INFO] disk-encryption: recovery key already enrolled for /dev/nvme0n1p3
[INFO] You will be asked to choose a PIN. It will be required at every boot.
[INFO] Successfully enrolled TPM2 for /dev/nvme0n1p3

[INFO] Current slot layout for /dev/nvme0n1p3:
    SLOT TYPE
       0 password
       1 recovery
       2 tpm2

[INFO] TPM2 enrollment complete. Enrolled 1 device(s).
```

Read the last line. The command finishes without an error status even when you answered no for every disk or a disk failed, so the count is the thing to check.

The slot table should hold all three types. Then test it, with your passphrase and recovery key to hand: reboot, enter the PIN, and check that the disk unlocks.

The module only enrols the key in the disk's header. It does not edit `/etc/crypttab`, the kernel command line or the initramfs. Whether your system then unlocks from the TPM2 at boot depends on how it was set up. If you still get the passphrase prompt after enrolling, that is why, and the setup guide for your distro and `systemd-cryptenroll` is where to look.

After a firmware update or another measured change, the PIN prompt is replaced by a passphrase prompt. Unlock with your passphrase or recovery key, then enrol again:

```sh
enroll-luks-tpm2 --with-pin
```

## Commands

### `enroll-luks-tpm2`

```text
enroll-luks-tpm2 [--with-pin]
```

Finds every LUKS2 partition, and for each one asks `Register TPM2 for <device>? [y/N]`. The default is no.

- Without `--with-pin`: TPM2-only unlock.
- With `--with-pin`: TPM2 unlock plus a PIN at every boot. You choose the PIN when prompted.
- A LUKS1 partition is found but skipped, with a warning. This module works with LUKS2 only.
- Any other argument prints the usage and stops.

It needs `cryptsetup`, `blkid`, `systemd-cryptenroll`, `systemctl` and `python3`, and a TPM2 device. Without the tools, `wb functions` lists it as waiting for them.

### `rotate-luks-key`

```text
rotate-luks-key [--with-pin]
```

Finds every LUKS2 partition, and for each one asks `Rotate the passphrase for <device>? [y/N]`. Then `cryptsetup` asks for the current passphrase, then the new one twice.

Type your usual passphrase as the current one. `cryptsetup` changes whichever slot the passphrase you type belongs to, so typing the recovery key there would change the recovery slot.

After a successful rotation it makes sure a recovery key exists. If a usable TPM2 is present and the disk has no TPM2 unlock, it asks whether to enrol it now. `--with-pin` applies to that enrolment, with the same meaning as above. Without it, that enrolment is TPM2-only. If the rotation fails, it says "no changes made" for that disk.

## Things neither command does

### A PIN is never dropped silently

Without `--with-pin`, if a disk already has a TPM2+PIN enrolment, both commands ask before changing anything:

```text
This replaces your TPM2+PIN unlock with TPM2-only. Continue? [y/N]
```

The default is no. If there is no terminal to ask at, for example in a script, the command refuses and says to re-run with `--with-pin` to keep a PIN. If the disk's header cannot be read to tell whether a PIN is in use, it warns and asks as well.

### A recovery or password slot is never removed

The only slot that is ever removed or replaced is the `tpm2` one. The recovery key is created only when missing and is never regenerated. `rotate-luks-key` changes the passphrase you supply and touches no other slot.

### Ctrl-C

While a new recovery key exists in a temporary file, pressing Ctrl-C removes that file and stops the command. The same applies to the temporary file used to save the key to 1Password. Any trap you had set for Ctrl-C is put back first.

The cleanup runs `sudo` without asking for a password, so it relies on your recent `sudo` authentication still being valid. If it has expired, the file may be left behind. It is root-only (mode 0600) and normally in `/dev/shm`, which is memory and clears at reboot. You can look for `tpm-recovery.*` there and delete it with `sudo shred -u`.

## Storing the recovery key in a password manager

After a recovery key is generated, the command offers to save it to a password manager. This happens only for a key created in this run, not for an existing one.

| Password manager | Offered when |
|---|---|
| Bitwarden | `bw` is installed and unlocked: `BW_SESSION` is set and `bw status` reports `unlocked`. |
| 1Password | `op` is installed and signed in: `op whoami` succeeds. |

Each offer is its own question, `Save this recovery key to Bitwarden as a secure note? [y/N]`, and you can answer yes to both. The note is called `LUKS Recovery Key — <host> — <mount point or device> — <first 8 characters of the disk's UUID>`, so several disks on one machine stay apart. Its body is what `systemd-cryptenroll` printed, with colour codes removed.

If neither is available, the command says the key was only shown on screen. Write it down or store it before you close the terminal.

To have a command-line tool ready, see [Password managers](password-managers.md). It covers `wb tools install bw-cli` and `op-cli`, and signing in. [Password managers](https://github.com/GingerGraham/workbench-gpg/blob/main/docs/password-managers.md) in workbench-gpg uses the same tools for GPG keys.

## Files and undoing it

The commands change only the disk's header: the `tpm2` slot, and the recovery key if one was missing. Temporary files:

| File | Holds | Removed |
|---|---|---|
| `tpm-recovery.XXXXXX` in `/dev/shm`, or `$TMPDIR` without it | What `systemd-cryptenroll` printed, including the new recovery key. Root-owned, mode 0600. | Right after it is read, with `shred -u`, and on Ctrl-C. |
| `wb-tpm.XXXXXX/` in `$XDG_RUNTIME_DIR`, `/dev/shm` or `$TMPDIR` | The 1Password item. Mode 0700. | Right after use, and on Ctrl-C. Leftovers of yours older than 60 minutes are swept on each use. |

There is no command to undo an enrolment. To remove TPM2 unlock yourself, which leaves your passphrase and recovery key in place:

```sh
sudo systemd-cryptenroll --wipe-slot=tpm2 /dev/nvme0n1p3
```

## Related

- [Password managers](password-managers.md): installing the Bitwarden or 1Password CLI, to store the recovery key.
- [Reference](reference.md): the two commands in one line each.
- [New identity](https://github.com/GingerGraham/workbench-git/blob/main/docs/new-identity.md) in workbench-git: another place where a password manager holds what you cannot lose.
