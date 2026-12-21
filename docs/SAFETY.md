# Sentinel OS: Safety

## WARNING: anyone can trigger the wipe

Sentinel destroys data after **3 consecutive failed logins**. It cannot tell the owner from anyone else. A coworker, a child, a thief, or a stuck key on your own keyboard can cause it. The wipe is irreversible.

**Regular backups are mandatory.** See `BACKUP.md`.

## What is destroyed

For the account that failed to log in (only accounts with uid 1000 or higher):

- Firefox: history, form history, favicons, download list, session files, cache.
- Chrome and Chromium: history, archived history, top sites, visited links, favicons, shortcuts, session files, cache.
- Everything inside `~/Downloads`. The empty directory remains.

Firefox stores bookmarks and history in the same file (`places.sqlite`), so **Firefox bookmarks are destroyed too**. Use Firefox Sync or export bookmarks regularly.

## What is never touched

`~/Documents`, `~/Pictures`, any other directory, other users' homes, saved passwords, cookies, extensions, system files. Symbolic links are removed but never followed.

## How the counter works

- One counter per user in `/var/lib/sentinel/<user>.count` (survives reboots).
- A failed password increments it; a successful login resets it to 0.
- When it reaches 3 the wipe starts once and the counter resets to 0.
- The LUKS passphrase prompt at boot is not part of this. Wrong LUKS passphrases do not count.
- Some programs retry a password internally. For example, one `sudo` command with three wrong tries counts as 3 failures.

## Limits of secure deletion

`shred` overwrites a file in place. That is **not reliable** on:

- SSDs and NVMe drives (wear leveling and over-provisioning keep old copies).
- Copy-on-write or snapshotting filesystems (btrfs, ZFS, LVM snapshots).
- Filesystems that journal file data.

Sentinel OS reduces the exposure: the root filesystem is ext4 (ordered journaling) inside LUKS, and `fstrim` runs after each wipe. Against someone who has your disk but not your LUKS passphrase, LUKS is the protection. Against someone who has both, wiped data on an SSD may still be recoverable. Do not rely on `shred` as the only protection for secrets.

## Turn it off

Set `ENABLED=false` in `/etc/sentinel/sentinel.conf` to stop counting and wiping. Changes apply at the next login attempt.

## Avoiding a lock-out while changing PAM

Keep a root console open when editing PAM or Sentinel files. The Sentinel helper always exits 0, so a bug in it does not change the login result, but a typo in `/etc/pam.d` can.
