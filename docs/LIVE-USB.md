# Sentinel OS: Two ways to use the same ISO

> **WARNING:** Sentinel wipes browser history, download records and `~/Downloads` after 3 failed logins. Anyone can trigger it. Back up regularly.

One USB stick or ISO gives you both modes. At the boot menu choose:

| Boot menu entry | What it does | Use it when |
|---|---|---|
| **Start installer** | Installs Sentinel OS to the computer's internal drive with LUKS encryption. Afterwards the computer boots from its own drive and the USB is not needed. | You want a permanent system. See `INSTALL.md`. |
| **Live system** | Runs Sentinel OS from the USB stick. Nothing is installed on the computer. | You want a portable system you carry with you. |

## Live USB: setup (once)

### 1. Write the ISO in raw (DD) mode

Use **balenaEtcher** (it always writes raw), or **Rufus** and choose **"Write in DD Image mode"** when asked. Do **not** use Rufus's "ISO Image mode": it fills the whole stick and leaves no room for the encrypted storage. If you did, the setup tool says so and you must write the stick again.

Afterwards Windows may offer to format the drive or show only about 5 GB. Ignore it and do not format.

### 2. Boot and create the encrypted storage

1. Boot the computer from the USB and choose **Live system**. Log in as `user` with the password `live`.
2. Open the Start menu and search for **Set up encrypted USB storage**, or run `sudo sentinel-make-persistence` in a terminal.
3. Type the device name it shows (for example `/dev/sdb`) and choose a passphrase twice. Do not lose it.
4. Restart, choose **Live system**, and enter the passphrase when asked.
5. Log in as `user` / `live` and **immediately run `passwd`** in a terminal to set your own password. `live` is public.

From now on your password, settings, files and Sentinel's failure counter are saved on the encrypted partition. To check that it is active, run `ls /run/live/persistence`: it lists a folder when persistence is mounted.

### If the setup tool cannot see the new partition

The tool runs from the same stick it modifies, so Linux sometimes cannot re-read the partition table. The tool retries and reuses a blank partition. If it still stops, restart into **Live system** and run it again. Manual steps (replace `sdb3` with the new blank partition shown by `lsblk -f`; never use `sdb1` or `sdb2`):

    sudo partx -a /dev/sdb
    sudo cryptsetup luksFormat --type luks2 /dev/sdb3
    sudo cryptsetup open /dev/sdb3 sentinel_persist
    sudo mkfs.ext4 -L persistence /dev/mapper/sentinel_persist
    sudo mkdir -p /mnt/p
    sudo mount /dev/mapper/sentinel_persist /mnt/p
    echo "/ union" | sudo tee /mnt/p/persistence.conf
    sudo umount /mnt/p
    sudo cryptsetup close sentinel_persist

## What differs from an installed system

- **Without persistence everything resets at every restart,** including your password and the failure counter. Anyone could then guess passwords forever by rebooting. Always set up persistence for a live USB.
- The login screen only appears because autologin is turned off. Leave it off, or the failed-login feature never runs.
- The live medium itself is not encrypted. Only the persistence partition is. Do not keep secrets outside it.
- `shred` is unreliable on USB flash drives (wear leveling). Treat the wipe as best effort.
- The LUKS passphrase prompt at boot does not count as a login failure.
- The wipe only covers the account that fails to log in (`user` by default) and only its browser data and `~/Downloads`. `~/Documents` is never touched.

## Running in VirtualBox

If the screen goes black with `vmwgfx` errors, set **Settings, Display, Graphics Controller** to **VBoxSVGA** and untick **Enable 3D Acceleration**. This is a VirtualBox setting, not a Sentinel OS problem.

## Both modes: the same warning applies

A stolen stick or computer plus three wrong passwords at the login screen destroys the wipe targets. Keep backups (`BACKUP.md`).
