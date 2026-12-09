# Recommends audit of the gaming set (checked 2026-12-09)

Varanus runs with `solver.onlyRequires`, so every Recommends of `varanus-base` and
`varanus-gaming` dependencies is dropped unless one of our meta packages requires it.

Run:
- Direct Recommends: `tools/tw-pkg info steam lutris ProtonPlus wine-staging wine-staging-32bit
  winetricks protontricks gamescope mangohud mangohud-32bit vkbasalt goverlay lact wine-gecko
  wine-mono gamemode pipewire pipewire-pulseaudio pipewire-alsa wireplumber scx`
- Whole set: `tools/tw-pkg plan` on the built RPMs of varanus-gaming 0.3.0, varanus-base 0.4.0,
  varanus-settings, varanus-secureboot, Bottles, ananicy-cpp, ananicy-rules-cachyos,
  game-devices-udev, varanus-cpu-check and varanus-needs-x86-64-v3-cpu. Result: 805 packages on
  Varanus; stock Tumbleweed would add 226 more through Recommends and Supplements.
- Attribution: `zypper info --recommends` on all 805, then `tools/tw-pkg rdeps` and
  `tools/tw-pkg info` (Supplements) for what was left.

Tumbleweed 2026-12-09: steam 1.0.0.87-1.2, lutris 0.5.23-1.1, wine-staging 12.0~rc1-1.1,
goverlay 2.0-1.1, wireplumber 0.5.19-1.1, Mesa 26.2.8-1.2.

## Direct Recommends of the packages we require
No Recommends: steam, steam-devices, ProtonPlus, winetricks, protontricks, gamescope, mangohud
(+32bit), vkbasalt, lact, wine-gecko, wine-mono, gamemode and its libraries, pipewire,
pipewire-pulseaudio, pipewire-alsa, scx.

| Package | Recommends | Outcome |
|---|---|---|
| lutris | winetricks | already required |
| | ca-certificates-steamtricks | **required** (gaming): its `update.d` hook links `/etc/ssl/certs/ca-certificates.crt` (the Debian path) to Tumbleweed's bundle, which proprietary binaries expect. No failing title was tested |
| | typelib AppIndicator3 or AyatanaAppIndicator3 | **required** (gaming): `status_icon.py` guards the import; without it Lutris has no tray icon on Wayland (X11 falls back to Gtk.StatusIcon) |
| wine-staging | winetricks, wine-gecko, wine-mono, SELinux gaming policy | already required (0.2.0) |
| | ntsync-autoload | skipped: its modules-load file duplicates varanus-settings', and its udev rule (`MODE="660", TAG+="uaccess"`) would narrow `/dev/ntsync` from the kernel's 0666 |
| wine-staging-32bit | Mesa-libEGL1/GL1, libpulse0, pipewire-alsa -32bit | already required (0.2.0) |
| | alsa-plugins-32bit | skipped: pipewire-alsa-32bit covers it (0.2.0) |
| goverlay | vkbasalt | already required |
| | vkSumi | **required** (gaming): without it GOverlay offers to download the layer into `~/.local` ("AUTO-INSTALL vkSumi Download URL" in the binary). Opt-in via `ENABLE_VKSUMI=1`, MIT, 64-bit only |
| | Mesa-demo, vulkan-tools | skipped: the goverlay 2.0 binary has no reference to vkcube, glxgears or vulkaninfo |
| wireplumber | pipewire-pulseaudio | already required (base 0.1.0) |
| | pipewire-jack | skipped: JACK clients (pro audio), not games |

## Transitive Recommends and Supplements
| Package | Pulled in stock TW by | Outcome |
|---|---|---|
| libvulkan_radeon, libvulkan_intel, Mesa-vulkan-anti-lag(-32bit), Mesa-libva, intel-media-driver | hardware Supplements | **required**, with libvulkan_nouveau(-32bit): docs/research/gpu-drivers.md |
| libinput-udev | libinput10 | **required** (base): device-group and fuzz udev rules; gamescope and every Wayland compositor use libinput |
| glibc-gconv-modules-extra-32bit | glibc-32bit | skipped: the 64-bit package isn't installed either; no consumer found |
| alsa-oss-32bit, pulseaudio-utils-32bit | libasound2-32bit, libpulse0-32bit | skipped: OSS emulation and CLI tools |
| samba-client-32bit, samba-winbind-libs-32bit, samba-gpupdate, logrotate | samba Supplements and Recommends | skipped |
| gvfs, udisks2, xdg-desktop-portal(-gtk), geoclue2, gstreamer-plugins-good/-bad, adwaita/cantarell fonts, gtk3 immodules, notification-daemon | GTK, WebKitGTK and gsettings Recommends | deferred to `varanus-desktop-kde` (desktop choices) |
| everything else (libblockdev, lvm2, cryptsetup, poppler, ghostscript, sane, debuginfod, …) | dependencies of the above | skipped with them |
