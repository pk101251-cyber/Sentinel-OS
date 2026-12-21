#!/bin/bash
# QEMU helpers for install and boot tests (tasks T18 to T21). Linux host with qemu-system-x86_64.
# UEFI mode needs the `ovmf` package. KVM is used when /dev/kvm exists.
#
#   tests/vm/qemu.sh disk                 create a blank 30 GB virtual disk
#   tests/vm/qemu.sh installer bios|uefi  boot the ISO with the blank disk attached (run the installer)
#   tests/vm/qemu.sh installed bios|uefi  boot from the disk ONLY, no ISO attached (proves bare-metal boot)
#
# During the install choose the guided encrypted LVM option, set a LUKS passphrase, finish, then
# shut the VM down and run `installed`. Expected: GRUB menu, LUKS passphrase prompt, login screen.
set -eu

ROOT=$(cd "$(dirname "$0")/../.." && pwd)
DISK_DIR="$ROOT/vm-disks"
DISK="$DISK_DIR/sentinel.qcow2"
ISO=${SENTINEL_ISO:-$(ls "$ROOT"/*.iso 2>/dev/null | head -n1 || true)}
OVMF_CODE=${OVMF_CODE:-/usr/share/OVMF/OVMF_CODE_4M.fd}
OVMF_VARS_TEMPLATE=${OVMF_VARS_TEMPLATE:-/usr/share/OVMF/OVMF_VARS_4M.fd}
OVMF_VARS="$DISK_DIR/OVMF_VARS.fd"

accel=()
[ -e /dev/kvm ] && accel=(-enable-kvm -cpu host)

firmware=()
setup_firmware() {
	case "$1" in
		bios) ;;
		uefi)
			[ -f "$OVMF_CODE" ] || { echo "OVMF not found at $OVMF_CODE (apt install ovmf)" >&2; exit 1; }
			[ -f "$OVMF_VARS" ] || cp "$OVMF_VARS_TEMPLATE" "$OVMF_VARS"
			firmware=(
				-drive "if=pflash,format=raw,readonly=on,file=$OVMF_CODE"
				-drive "if=pflash,format=raw,file=$OVMF_VARS"
			)
			;;
		*) echo "mode must be bios or uefi" >&2; exit 1 ;;
	esac
}

common=(-m 4096 -smp 2 -device virtio-vga -display gtk -nic user,model=virtio-net-pci)

case "${1:-}" in
	disk)
		mkdir -p "$DISK_DIR"
		[ ! -e "$DISK" ] || { echo "$DISK already exists; delete it to start over" >&2; exit 1; }
		qemu-img create -f qcow2 "$DISK" 30G
		;;
	installer)
		[ -f "$ISO" ] || { echo "ISO not found; set SENTINEL_ISO=/path/to.iso" >&2; exit 1; }
		[ -f "$DISK" ] || { echo "run '$0 disk' first" >&2; exit 1; }
		setup_firmware "${2:-}"
		exec qemu-system-x86_64 "${accel[@]}" "${common[@]}" "${firmware[@]}" \
			-drive "file=$DISK,if=virtio,format=qcow2" \
			-drive "file=$ISO,media=cdrom,readonly=on" -boot d
		;;
	installed)
		[ -f "$DISK" ] || { echo "run '$0 disk' first" >&2; exit 1; }
		setup_firmware "${2:-}"
		exec qemu-system-x86_64 "${accel[@]}" "${common[@]}" "${firmware[@]}" \
			-drive "file=$DISK,if=virtio,format=qcow2" -boot c
		;;
	*)
		sed -n '2,12p' "$0"
		exit 1
		;;
esac
