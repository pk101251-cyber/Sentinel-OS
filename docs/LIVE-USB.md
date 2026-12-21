# Sentinel OS: Two ways to use the same ISO

> **WARNING:** Sentinel wipes browser history, download records and `~/Downloads` after 3 failed logins. Anyone can trigger it. Back up regularly.

One USB stick or ISO gives you both modes. At the boot menu choose:

| Boot menu entry | What it does | Use it when |
|---|---|---|
| **Install** | Installs Sentinel OS to the computer's internal drive with LUKS encryption. Afterwards the computer boots from its own drive and the USB is not needed. | You want a permanent system. See `INSTALL.md`. |
| **Live system** | Runs Sentinel OS from the USB stick. Nothing is installed on the computer. | You want a portable system you carry with you. |

## Live USB: setup (once)

1. Write the ISO to the stick in **DD / raw mode**. Rufus: pick the ISO, click Start, and choose **"Write in DD Image mode"** when asked. balenaEtcher also works. Do **not** use Rufus's "ISO mode": it fills the stick and leaves no room for persistence.
2. Boot the computer from the USB and choose **Live system**. The login screen appears. Log in as `user` with the password `live`.
3. Open a terminal and run:

       sudo sentinel-make-persistence

   It adds an **encrypted** partition in the free space on the stick (`--size 8` limits it to 8 GiB). You type the device name to confirm and choose a passphrase.
4. Reboot, choose **Live system**, enter the passphrase, and log in as `user` / `live`.
5. **Immediately run `passwd`** and set your own password. `live` is public.

From now on the failure counter, your files and your password are saved on the encrypted partition.

## What differs from an installed system

- **Without persistence the counter resets on every reboot.** Anyone can guess passwords forever by rebooting between attempts. Always set up persistence for a live USB.
- The login screen only appears because autologin is turned off. Leave it off, or the failed-login feature never runs.
- The live medium itself is not encrypted. Only the persistence partition is. Do not keep secrets outside it.
- `shred` is unreliable on USB flash drives (wear leveling). Treat the wipe as best effort.
- The LUKS passphrase prompt at boot does not count as a login failure.
- The wipe only covers the account that fails to log in (`user` by default) and only its browser data and `~/Downloads`. `~/Documents` is never touched.

## Both modes: the same warning applies

A stolen stick or computer plus three wrong passwords at the login screen destroys the wipe targets. Keep backups (`BACKUP.md`).
