# Writeback: dirty ratios and per-device caps for slow disks (tested 2026-12-09)

Run it yourself (host, QEMU/KVM; after `tools/local-build settings`):
`[MEM=1G] tests/varanus-settings/vm-writeback-test.sh`

Setup: Tumbleweed cloud image (kernel 7.3.7-1-default, kernel-default-base), 4 GB or 1 GB
RAM. Disks: USB stick (QEMU usb-storage on xHCI), SATA HDD (`rotation_rate=7200`),
SATA SSD (`rotation_rate=1`), NVMe, and an SD card (sdhci-pci). varanus-settings 0.6.0 installed,
then applied without a reboot (`sysctl --system`, `udevadm trigger`), then rebooted. Then
a second USB stick was hot-plugged.

| Case | 4 GB RAM | 1 GB RAM |
|---|---|---|
| Stock Tumbleweed: `dirty_ratio`/`dirty_background_ratio` | 20/10 | 20/10 |
| Stock: per-device cap | none (`strict_limit` 0, `max_bytes` = global limit, about 700 MiB) | none (about 128 MiB) |
| After install, global dirty limit | about 347 MiB | about 63 MiB |
| USB stick (`ID_BUS=usb`) | `strict_limit` 1, 15–16 MiB | 14–16 MiB |
| HDD (rotational) | 1, 247–256 MiB | 1, limit stays at about 63 MiB: write rejected with EINVAL |
| SD card (`mmcblk0`) | 1, 247 MiB | 1, about 64 MiB: write rejected with EINVAL |
| SATA SSD, NVMe | not capped | not capped |
| After reboot | same | same |
| USB stick hot-plugged after boot | 15 MiB | 16 MiB |
| `sr0` (CD-ROM, removable) | not capped (excluded) | not capped |

## Conclusions
- `bdi/strict_limit` and `bdi/max_bytes` exist on Tumbleweed's 7.3 kernel. A udev rule
  sets them at boot and on hotplug. `ID_BUS` comes from 60-persistent-storage.rules, so the rule
  number must sort after 60.
- The value read back from `max_bytes` drifts: 247 MiB instead of 256, 14 MiB instead of 16.
  That fits the kernel storing it as a share of the global dirty limit, which moves with
  free memory (inferred from the readback; source not read).
- After a reboot the caps match the post-install ones. So udev applied them after
  `systemd-sysctl` set `dirty_ratio` 10 (inferred: otherwise they would read back about
  twice as large).
- A cap above the global dirty limit is rejected (`Invalid argument`, logged once per disk by
  udev, "ignoring"). That happened with 1 GB RAM, and in general with less than about
  2.5 GB available (256 MiB / 10 %). The global limit applies then, and it is already the smaller one.
- The first version of the rule matched the cloud-init CD (`sr0`, removable). Optical drives
  are now excluded.
- QEMU's usb-storage reports `removable=0` and `rotational=1`, so the USB match must use
  `ID_BUS`, not `removable`.
- Side finding: on a `kernel-default-base` system, installing varanus-settings pulls in
  `kernel-vanilla` to satisfy `kmod(ntsync.ko)` (from the ntsync modules-load file). Full
  installs have `kernel-default` and Varanus has kernel-cachyos, which both provide it.

Sources: CachyOS-Settings commit 218f5c7d (2026-11-09, "sysctl: Use dirty ratios and cap
writeback on slow disks", #289), https://github.com/CachyOS/CachyOS-Settings ;
https://docs.kernel.org/admin-guide/sysctl/vm.html ; kernel
`Documentation/ABI/testing/sysfs-class-bdi`.
