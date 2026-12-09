# Vulkan and VA-API drivers with `solver.onlyRequires` (checked 2026-12-09)

Run: `docker run --rm -v "$PWD/tests/gpu-drivers:/t:ro" -v "$PWD/settings:/s:ro"
opensuse/tumbleweed bash /t/test.sh` (dry runs, plus one real install of kernel-default).
The test copies Varanus's real zypp drop-in (`settings/50-varanus.conf`) in and out. The
container sees the host's `/sys`, so hardware matching runs against the host's GPU: AMD
Radeon RX 9070 (Navi 48, `1002:7550`).
Tumbleweed 2026-12-09: Mesa 26.2.8-1.2, kernel-default 7.3.7-1.1, steam 1.0.0.87-1.2
(Non-OSS), intel-media-driver 26.2.2-1.3.

## How Tumbleweed pulls the drivers in
- `Mesa-dri` (OpenGL for every GPU) is a hard dependency of the graphics stack, and it
  Requires `libvulkan_lvp` (lavapipe, CPU-only Vulkan).
- The hardware Vulkan drivers have conditional hardware Supplements only:
  `libvulkan_radeon`: `(kernel-default and namespace:modalias(pci:v00001002d*sv*sd*bc03sc*i*))`,
  and the same with `kernel-longterm`; `libvulkan_intel` the same with `v00008086`.
  `libvulkan_nouveau` (NVK) has no Supplements at all, so stock Tumbleweed never installs it.
- `libvulkan_radeon` Recommends `Mesa-vulkan-anti-lag` (an implicit layer that implements
  `VK_AMD_anti_lag`; off unless an app enables the extension or `ENABLE_LAYER_MESA_ANTI_LAG=1`).
- VA-API: `Mesa-libva` (radeonsi, r600, nouveau and virtio `*_drv_video.so`) has
  `Supplements: Mesa`; `intel-media-driver` has 329 plain `modalias(pci:...)` Supplements.
- steam, wine-staging-32bit and wine-32bit carry `(libvulkan_radeon-32bit if libvulkan_radeon)`
  and the same for intel and the NVIDIA G04-G07 GL packages, so the 32-bit Vulkan driver
  follows the installed 64-bit one. There is no such rule for nouveau.

## Results (new driver packages in each transaction)

| Case | Drivers added |
|---|---|
| recommends on, no kernel: `zypper in steam` | Mesa-dri(-32bit), libvulkan_lvp, Mesa-libva |
| onlyRequires, no kernel: `zypper in steam` | Mesa-dri(-32bit), libvulkan_lvp |
| recommends on: `zypper in kernel-default steam` | the above + libvulkan_radeon(-32bit), Mesa-vulkan-anti-lag(-32bit), Mesa-libva |
| onlyRequires: `zypper in kernel-default steam` | Mesa-dri(-32bit), libvulkan_lvp, libvulkan_radeon(-32bit) |
| onlyRequires: `zypper in kernel-default` (real install) | libvulkan_radeon |
| onlyRequires, kernel installed: `zypper in steam` | Mesa-dri(-32bit), libvulkan_lvp, libvulkan_radeon-32bit |
| onlyRequires, kernel installed: `zypper inr` | none |
| recommends on, kernel installed: `zypper inr` | Mesa-vulkan-anti-lag |

## Conclusions
- With onlyRequires, the hardware Vulkan driver arrives only in the transaction that
  installs kernel-default on matching hardware (the `and kernel-default` condition fires,
  as for CPU microcode in docs/research/firmware.md). Nothing adds it later: not `zypper in`,
  not `zypper inr`.
- A KIWI image is built on an OBS worker, so hardware matching there means nothing (inferred,
  as in firmware.md). An image without an explicit driver list would boot with lavapipe only,
  and DXVK/VKD3D-Proton would run on the CPU. A GPU swapped in after install gets no driver.
- `Mesa-libva` and `intel-media-driver` never install with onlyRequires: no hardware video
  decode or encode (Steam Remote Play, browsers, OBS Studio).
- Fixed in varanus-base 0.5.0 and varanus-gaming 0.4.0 (decisions.md "GPU drivers").
- Not covered: NVIDIA's proprietary driver (first-boot opt-in, decisions.md "Codecs and
  NVIDIA"). With it loaded, NVK finds no device of its own (upstream behaviour, not tested here).
