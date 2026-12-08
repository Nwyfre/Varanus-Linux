# Firmware and microcode with `solver.onlyRequires` (checked 2026-12-07)

Run: `docker run --rm -v "$PWD/tests/firmware:/t:ro" -v "$PWD/settings:/s:ro"
opensuse/tumbleweed bash /t/test.sh` (dry runs, plus one real install of kernel-default).
The test copies Varanus's real zypp drop-in (`settings/50-varanus.conf`) in and out.
The container sees the host's `/sys` and `/proc/cpuinfo`, so hardware matching runs against
the host: AMD Ryzen 9 5900X, AMD Radeon RX 9070 (Navi 48), no SOF audio.
Tumbleweed 2026-12-07: kernel-default 7.3.7-1.1, kernel-firmware-* 20260610 to 20261120,
kernel-firmware-all 20250206-1.3, ucode-amd 20260926-2.1.

## How Tumbleweed pulls firmware in
- kernel-default (and kernel-cachyos, same scheme) `Recommends: kernel-firmware`. The only
  provider is `kernel-firmware-all`, a 469-byte metapackage that Requires all 33
  `kernel-firmware-*` subpackages.
- Each subpackage has plain hardware Supplements, e.g. `kernel-firmware-amdgpu`:
  315 × `namespace:modalias(pci:v00001002d...)`; `kernel-firmware-platform`: 503 ×
  `modalias(acpi*:...)`; `sof-firmware`: 39 × `modalias(pci:v00008086d...)`.
- CPU microcode has *conditional* Supplements: `ucode-amd`:
  `(namespace:modalias(cpu:type%3Ax86*ven0002*) and kernel)`; `ucode-intel` the same with
  `ven0000`.

## Results

| Case | Firmware / microcode added |
|---|---|
| recommends on: `zypper in kernel-default` | all 33 `kernel-firmware-*` + `-all`, ucode-amd |
| onlyRequires: `zypper in kernel-default` | ucode-amd only |
| onlyRequires: `zypper inr` (kernel installed or not) | kernel-firmware-amdgpu, kernel-firmware-platform |
| onlyRequires, kernel installed: `zypper in htop`, `zypper dup` | none |
| recommends on, kernel installed: `zypper inr` | all 33 + `-all` |
| recommends on, kernel installed: `zypper in htop` | none |

## Conclusions
- On Varanus today, installing a kernel brings **no device firmware**: no GPU firmware (amdgpu,
  i915/xe via `-i915`/`-intel`, nvidia GSP), no Wi-Fi, no Bluetooth. amdgpu does not
  initialize without its firmware. `zypper dup` never adds it later.
- CPU microcode does arrive: the `and kernel` condition fires on the kernel install even with
  onlyRequires.
- `zypper inr` with onlyRequires installs exactly the firmware the hardware matches (here 2 of
  33 packages). Plain modalias Supplements are acted on only by `inr`, not by `in`/`dup`
  (observed; libzypp source not read).
- With recommends on, Tumbleweed installs everything (`kernel-firmware-all`, about 890 MiB),
  whatever the hardware.
- Sizes (installed): qcom 177 MiB, mellanox 102, nvidia 102, iwlwifi 95, prestera 71,
  sof-firmware 46, mediatek 36, amdgpu 36, ath11k 25, bluetooth 23, ucode-intel 17, intel 16,
  media 16, ath12k 15, i915 14, qlogic 11, ath10k 10, sound 10, brcm 10; the rest under 8 MiB
  each. Server/datacenter NIC firmware (mellanox, prestera, qlogic, dpaa2, nfp, chelsio, bnx2,
  liquidio) is about 200 MiB.
- Not covered: what the KIWI image build does (it runs on an OBS worker, so hardware matching
  there would be meaningless; image package lists are explicit anyway), and hardware swapped
  after install (a new GPU or Wi-Fi card gets no firmware without `inr` or a Requires).
