# Sentinel OS

A Debian 13 based system for a single-user bare-metal machine. After **3 consecutive failed logins** it securely wipes the user's Firefox and Chrome/Chromium history and download records plus the whole `~/Downloads` directory. Nothing else is touched. The root filesystem is LUKS-encrypted and the system boots from the internal disk with GRUB 2.

> ## WARNING: attacker-triggerable
> Anyone who can reach a login prompt can destroy this data by typing three wrong passwords. The wipe is irreversible. **Regular backups are mandatory.** Read [docs/SAFETY.md](docs/SAFETY.md) and [docs/BACKUP.md](docs/BACKUP.md).

## Layout

| Path | Purpose |
|---|---|
| `auto/` | live-build wrappers (`config`, `build`, `clean`) |
| `config/` | live-build tree: package lists, hooks, files copied into the image, installer preseed |
| `docs/` | install, backup, safety guides |
| `tests/unit/` | bats tests for the counter and the wipe |
| `tests/pam/` | end-to-end PAM scenarios (run inside a VM) |
| `tests/vm/` | QEMU helpers to install and boot the ISO |
| `.kiro/` | steering files and the spec (requirements, design, tasks) |

## How it works

1. `pam-auth-update` profiles (`config/includes.chroot/usr/share/pam-configs/sentinel-*`) add `pam_exec` calls to `common-auth` and `common-session`.
2. `sentinel-counter fail` runs only when `pam_unix` fails. It counts under a lock in `/var/lib/sentinel/<user>.count`. On the third failure it starts `sentinel-wipe` detached and resets the counter.
3. `sentinel-wipe` (root) validates the user, stops the browsers, then runs `sentinel-wipe-worker` as that user. The worker uses `shred -u` on the targets and never follows symlinks.
4. Success resets the counter (`common-auth` after `pam_permit`, and `common-session`).

## Quick start

    # on a Linux host, in a path without spaces
    sudo lb config && sudo ./auto/build
    # run the tests
    bats tests/unit
    shellcheck config/includes.chroot/usr/local/sbin/* config/includes.chroot/usr/local/lib/sentinel/*

The one ISO supports two modes, chosen at the boot menu: **Install** to the internal drive ([docs/INSTALL.md](docs/INSTALL.md)) or **Live system** from the USB stick with encrypted persistence ([docs/LIVE-USB.md](docs/LIVE-USB.md)). No Linux machine? See [docs/GET-THE-ISO.md](docs/GET-THE-ISO.md).

## Configuration

`/etc/sentinel/sentinel.conf`: `ENABLED`, `THRESHOLD`, `MIN_UID`, `STATE_DIR`, `SHRED_PASSES`, `TRIM`.
