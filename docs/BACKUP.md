# Sentinel OS: Backups (mandatory)

Sentinel can destroy data on three wrong passwords, triggered by anyone. Plan for it.

## What to back up

| Data | Why | How |
|---|---|---|
| `~/Downloads` | Wiped completely | Copy anything you want to keep to `~/Documents` (not wiped) or to a backup target |
| Firefox bookmarks | Stored in the file that is wiped | Turn on Firefox Sync, or export regularly: Bookmarks, Manage bookmarks, Import and Backup, Export to HTML |
| Chrome/Chromium bookmarks | Stored in `Bookmarks`, which is not wiped; keep a copy anyway | Browser sync or periodic export |
| `~/Documents` and everything else | Not wiped by Sentinel, but disk loss and theft still happen | Regular full backup |
| LUKS header | A damaged header means total data loss | See below |

## Where to back up

Use a location the wipe cannot reach. An external drive that is **not mounted** during normal use, or a remote host. A mounted backup under `~/Downloads` is destroyed along with it.

Example with `rsync` to an external drive (mount it only while backing up):

    rsync -a --delete ~/Documents/ /media/$USER/backup/Documents/

## LUKS header and recovery passphrase

Do this once after installation:

    sudo cryptsetup luksHeaderBackup /dev/<luks-device> --header-backup-file sentinel-luks-header.img
    sudo cryptsetup luksAddKey /dev/<luks-device>      # add a second, recovery passphrase

Find the device with `lsblk -f` (type `crypto_LUKS`). Store the header file and the recovery passphrase **off this machine**. The header backup lets anyone who knows the old passphrase open the disk, so keep it as private as the passphrase.

A lost passphrase or destroyed header means the data cannot be recovered. This is separate from Sentinel.
