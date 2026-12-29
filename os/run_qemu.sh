#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p os/EFI/BOOT
./punk --target=uefi os/punkos.pnk os/EFI/BOOT/BOOTX64.EFI
ls -la os/EFI/BOOT/BOOTX64.EFI
file os/EFI/BOOT/BOOTX64.EFI
echo "=== Booting punkOS 0.1 in QEMU + OVMF UEFI (USB Mouse + USB Kbd + E1000 Network) ==="
qemu-system-x86_64 \
  -bios /usr/share/qemu/OVMF.fd \
  -m 256M \
  -drive format=raw,file=fat:rw:os \
  -device qemu-xhci \
  -device usb-tablet \
  -device usb-mouse \
  -device usb-kbd \
  -netdev user,id=n0 \
  -device e1000,netdev=n0
