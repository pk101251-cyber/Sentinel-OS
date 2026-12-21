# Sentinel OS: Build and Install

> **WARNING:** Sentinel wipes browser history, download records and `~/Downloads` after 3 failed logins, and anyone can trigger it. Read `SAFETY.md` and set up `BACKUP.md` before relying on this system.

The installed system boots from the internal disk with GRUB 2 and a LUKS-encrypted root filesystem. The ISO is only the installer medium.

## 1. Build the ISO

Requirements: a Debian 13 (trixie) or Ubuntu host, root access, about 30 GB free on a Linux filesystem, internet access. The path to the repository **must not contain spaces** (debootstrap cannot handle them), so copy or clone it to e.g. `~/sentinel-os`. Windows hosts need a Linux VM; the build does not work on NTFS mounts.

    sudo apt install live-build debootstrap squashfs-tools xorriso
    cd ~/sentinel-os
    sudo lb config          # runs auto/config
    sudo ./auto/build       # builds the ISO into the repo root

On Ubuntu hosts the packaged `live-build` is too old for some options. Install the Debian 13 `live-build` package instead (see the project notes in `tech.md`).

## 2. Install to the internal disk (primary path)

1. Write the ISO to a USB stick: `sudo dd if=sentinel-os-amd64.hybrid.iso of=/dev/sdX bs=4M status=progress conv=fsync` (check the device name with `lsblk`; `dd` overwrites whatever you name).
2. Boot the target machine from the stick (BIOS or UEFI) and choose **Install**.
3. Pick the target internal disk. **Everything on it is erased.**
4. The installer is preseeded for **encrypted LVM** with a separate unencrypted `/boot`. Enter a strong LUKS passphrase when asked.
5. Create your user account when asked.
6. Reboot and remove the USB stick. The machine must boot from the internal disk: GRUB, then the LUKS passphrase prompt, then the login screen.
7. Do the post-install steps in section 5.

## 3. What the installed system looks like

| Partition | Content | Mount |
|---|---|---|
| ESP (UEFI only, 512 MiB, FAT32) | GRUB EFI binary | `/boot/efi` |
| `/boot` (about 1 GiB, ext4, **not encrypted**) | kernel, initramfs, GRUB files | `/boot` |
| LUKS2 container | LVM volume group with `root` (ext4) and `swap` | `/`, swap |

Swap is inside LUKS so browser data cannot leak to a plain swap partition.

### /etc/fstab (by UUID)

    # <file system>              <mount>    <type>  <options>          <dump> <pass>
    /dev/mapper/sentinel-root    /          ext4    errors=remount-ro  0      1
    UUID=<boot-partition-uuid>   /boot      ext4    defaults           0      2
    UUID=<esp-uuid>              /boot/efi  vfat    umask=0077         0      1
    /dev/mapper/sentinel-swap    none       swap    sw                 0      0

The installer writes this file. `/` and swap may appear as `/dev/mapper/...` or by the UUID of the filesystem inside the LVM volume. Get UUIDs with `blkid`. The `/boot/efi` line exists only on UEFI systems.

### /etc/crypttab

    # <name>           <source device>             <key>  <options>
    sdX3_crypt         UUID=<luks-container-uuid>  none   luks,discard

`none` means the passphrase is asked at boot. `discard` lets TRIM pass through LUKS so `fstrim` works after a wipe. It reveals which blocks are unused, which is an accepted trade-off. Remove `discard` if you prefer not to leak that.

### GRUB 2

- Installed by the installer: `grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=SentinelOS` on UEFI, `grub-install --target=i386-pc /dev/sdX` on BIOS. Then `update-grub`.
- `/boot` is not encrypted, so **do not** set `GRUB_ENABLE_CRYPTODISK`. The initramfs reads `/etc/crypttab` and asks for the passphrase before mounting the root filesystem.
- `update-grub` writes the kernel command line (`root=/dev/mapper/sentinel-root ...`) automatically.
- systemd-boot is not used.

After any change to `/etc/crypttab` or the crypto packages run:

    sudo update-initramfs -u -k all
    sudo update-grub

## 4. Manual installation (fallback)

Use this if the installer cannot be used. Boot the ISO (live session), open a root shell, and adapt `/dev/sda` to your disk. **This erases the disk.** The example is UEFI; for BIOS use a 1 MiB BIOS-boot partition (`-t1:ef02`) instead of the ESP and skip the ESP steps.

    # Partition
    sgdisk --zap-all /dev/sda
    sgdisk -n1:0:+512M -t1:ef00 -c1:ESP   /dev/sda
    sgdisk -n2:0:+1G   -t2:8300 -c2:boot  /dev/sda
    sgdisk -n3:0:0     -t3:8309 -c3:cryptroot /dev/sda

    # Filesystems and LUKS2 + LVM
    mkfs.vfat -F32 /dev/sda1
    mkfs.ext4 /dev/sda2
    cryptsetup luksFormat --type luks2 /dev/sda3
    cryptsetup open /dev/sda3 sentinel_crypt
    pvcreate /dev/mapper/sentinel_crypt
    vgcreate sentinel /dev/mapper/sentinel_crypt
    lvcreate -L 4G -n swap sentinel
    lvcreate -l 100%FREE -n root sentinel
    mkfs.ext4 /dev/sentinel/root
    mkswap /dev/sentinel/swap

    # Mount and copy the system
    mount /dev/sentinel/root /mnt
    mkdir -p /mnt/boot && mount /dev/sda2 /mnt/boot
    mkdir -p /mnt/boot/efi && mount /dev/sda1 /mnt/boot/efi
    unsquashfs -f -d /mnt /run/live/medium/live/filesystem.squashfs

    # Chroot
    for d in dev proc sys run; do mount --rbind /$d /mnt/$d; done
    chroot /mnt /bin/bash

Inside the chroot:

    # Write fstab and crypttab (replace the UUIDs using blkid)
    blkid
    cat > /etc/fstab <<'EOF'
    UUID=<root-lv-uuid>   /          ext4  errors=remount-ro  0 1
    UUID=<boot-uuid>      /boot      ext4  defaults           0 2
    UUID=<esp-uuid>       /boot/efi  vfat  umask=0077         0 1
    /dev/mapper/sentinel-swap none   swap  sw                 0 0
    EOF
    echo 'sentinel_crypt UUID=<sda3-uuid> none luks,discard' > /etc/crypttab

    # Remove live-session packages, create your user, build the initramfs, install GRUB
    apt-get purge --yes 'live-boot*' 'live-config*'
    adduser <youruser> && usermod -aG sudo <youruser>
    update-initramfs -u -k all
    grub-install --target=x86_64-efi --efi-directory=/boot/efi --bootloader-id=SentinelOS
    update-grub
    exit

Then `umount -R /mnt`, `cryptsetup close sentinel_crypt` (after `vgchange -an sentinel`), reboot, and remove the USB stick. The `-bin` GRUB packages in the image are enough for `grub-install`. When the system is online, run `apt install grub-efi-amd64` (or `grub-pc` on BIOS) so GRUB is updated with future kernels.

## 5. After installing

1. Back up the LUKS header and add a recovery passphrase (see `BACKUP.md`).
2. Log in and read `/etc/motd`.
3. Set up Firefox Sync or bookmark exports.
4. Test with a throw-away account, not your real one: `sudo adduser testwipe`, fail three logins as that user, and confirm only its `~/Downloads` and browser history are gone.
5. Confirm the Sentinel PAM profiles are active: `grep sentinel /etc/pam.d/common-auth /etc/pam.d/common-session`.

## 6. Troubleshooting

- **No passphrase prompt, drops to initramfs:** `cryptsetup-initramfs` is missing or `/etc/crypttab` is wrong. Boot the live ISO, open the container, chroot, fix, and rerun `update-initramfs -u -k all`.
- **Boots the USB stick again:** change the firmware boot order, or on UEFI run `efibootmgr -v` and check the `SentinelOS` entry.
- **Locked out because of PAM:** boot the ISO, mount the root filesystem, set `ENABLED=false` in `/etc/sentinel/sentinel.conf`, or run `pam-auth-update --remove sentinel-fail sentinel-reset` inside a chroot.
