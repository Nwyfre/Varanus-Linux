# Other bases for Varanus: Void, OpenMandriva, PCLinuxOS, AerynOS (surveyed 2026-12-11)

Run it yourself:
`docker run --rm -v "$PWD/tests/void-linux:/t:ro" ghcr.io/void-linux/void-glibc-full sh -c 'xbps-install -Syu xbps >/dev/null 2>&1; xbps-install -Sy bash >/dev/null; bash /t/survey.sh'`

Why: Tumbleweed brings back removed packages through Recommends
(docs/research/recommends-update.md), and our workaround needs drift tracking
(docs/research/recommends-drift.md). Void's package manager, xbps, has no weak dependencies.
This note checks whether another base could carry Varanus instead. Void: glibc flavor only, musl not looked at.

## Void Linux

### Repo size (live repos, 2026-12-11)
| Repo | Binary packages |
|---|---|
| current | 14,819 |
| current/multilib (32-bit) | 5,747 |
| current/nonfree | 67 |
| current/multilib/nonfree | 21 |
| **Void total** | **20,654** |
| Tumbleweed repo-oss (for scale, incl. -32bit) | 52,789 |

Both split -devel packages. Tumbleweed also splits -lang and more, so the gap in
*software* is smaller than 2.5x (inferred, not measured).

### Versions against Tumbleweed (same day)
| Package | Void | Tumbleweed |
|---|---|---|
| Kernel | `linux` = 6.18; `linux7.3` 7.3.8 and `linux-mainline` available | 7.3.8 |
| Mesa | 26.2.8 | 26.2.8 |
| Plasma (plasma-workspace, kwin) | 6.8.4 | 6.8.4 |
| PipeWire | 1.6.12 | 1.6.12 |
| gamescope | 3.17.1 | 3.16.31 |
| gamemode / MangoHud | 1.8.2 / 0.8.4 | 1.8.2 / 0.8.4 |
| Steam / Lutris | 1.0.0.87 / 0.5.23 | same |
| Wine | 11.23 (dev) | 12.0~rc1 |
| NVIDIA | 620.85.02 (`nvidia`, `nvidia-dkms`, nonfree) | via NVIDIA's repo |
| GCC / glibc | 14.2.1 / 2.41 | 16 / 2.44 |

The desktop and gaming stack is as current as Tumbleweed. The toolchain is a year or more behind.

### Gaming and system pieces
- Present: xpadneo, xone, CoreCtrl, LACT, OpenRGB, snapper, grub-btrfs, firewalld, sbctl,
  mokutil, dkms, zramen, systemd-boot and ukify (as standalone tools).
- Missing: `nvidia-open` (any form), ananicy-cpp, scx schedulers, zram-generator,
  Calamares, a gamescope session, systemd itself.
- Codecs: `libavcodec` links x264, x265, SVT-AV1, aom, dav1d, vpx, all in the main repo.
- Kernels: versioned series install side by side (`linux5.10` … `linux7.3`). The plain
  `linux` package tracks 6.18, so a current kernel is a deliberate choice of `linux7.3`.

### x86-64-v3/v4
None. The mirror has x86_64, musl, aarch64, armv6l/armv7l and no v3 or hwcaps builds.
A web search found no official plan. One personal repo (CasperGamingOne/cgo-void-repo,
0 stars) builds a separate `-march=x86-64-v3 -O3` channel with GitHub Actions and
GitHub releases, which shows the self-hosted route works at small scale.
For comparison, Tumbleweed's v3 is also partial: 122 `-x86-64-v3` packages out of 52,789 in
repo-oss and no v4 (`tools/tw bash build-out/hwcaps.sh`, 2026-12-11). They are compression,
crypto, image and audio codecs, sqlite, Boost and Python. Mesa, Vulkan, FFmpeg, Qt and KDE
are not among them. 46 of them land in a stock KDE install (recommends-drift.md). Varanus's
own packages are built for v3 on OBS whatever the base, as long as the base builds there.

### Secure Boot
No signed shim and no signed kernels. void-packages issue #12495 (open about 7 years) has a
maintainer saying it is "very unlikely" they will get a shim signed. The options are the
user's own keys (sbctl, signed UKI) or a shim borrowed from another distro plus a
MOK-signed kernel. Varanus would have to pass rhboot/shim-review itself.

### Package model: no weak dependencies
- xbps has `depends` only: no Recommends, Suggests or Supplements. Nothing can bring a
  removed package back on update unless something hard-depends on it.
- Removing a package that another one needs is **refused**, not cascaded: removing
  `libgamemode` with gamemode installed aborts ("breaks installed pkg", exit 19).
- `kde-plasma` is a hard-dependency meta (23 direct deps, 538 packages from a base image).
  Removing one member means removing the meta first. Inferred, not tested: its members then
  count as orphans (auto-installed) and `xbps-remove -o` would offer them, like the
  unpattern problem on Tumbleweed (docs/research/unpattern.md).

### Init and session
runit, with elogind for logind (the `kde-plasma` meta requires elogind). Varanus's current
work assumes systemd: presets, `scx_loader` and ananicy-cpp units, zram-generator,
systemd-oomd, sysusers/tmpfiles. Each would need a runit equivalent or a replacement
(inferred from the package list, not tested).

### Project health
void-packages: 13,370 commits in the last 52 weeks, 1,349 open issues and PRs, 3,530 stars,
last push 2026-12-11. The void-linux GitHub org shows 18 public members. Builds run on
Void's own build servers; a derivative needs its own builders, signing (`xbps-rindex`) and mirrors.

## OpenMandriva Lx ROME
Run it yourself (dnf5 Recommends test): docs/research/dnf-weak.md. Repo queries ran in
`openmandriva/minimal:rolling` after `dnf distro-sync` (2026-12-11).

- RPM 6 with dnf5 5.4.2. The whole distro is built with Clang 23, LTO and PGO; GCC 16.2 is
  available. glibc 2.44, systemd 262, Calamares 3.4.3.
- **Zen builds of the whole repo**: `rolling/repository/` has `x86_64` and `znver1` trees
  (main, extra, non-free, restricted). No x86-64-v3/v4 trees.
- Versions: kernel-desktop 7.3.3, Mesa 26.3.0-rc3, Plasma 6.8.2, gamescope 3.17.0,
  pipewire 1.6.11, wine 11.21, Steam and NVIDIA 620.70 in non-free, x264 in restricted.
  About 32,000 available packages in the enabled repos. Plasma lags Tumbleweed by two
  bugfix releases; Mesa is ahead.
- **Recommends work as Varanus wants**: dnf5's `exclude_from_weak_autodetect` (default on)
  keeps a removed recommended package away on upgrade, and new Recommends still arrive
  (docs/research/dnf-weak.md).
- **No Secure Boot**: no shim package. The pinned forum guide for Cooker, ROME and Rock
  says "Secure boot is not currently supported in OM Lx" (forum.openmandriva.org, about
  2025-01; no newer source found).
- Builds run on ABF, their own build farm. Public OBS has no OpenMandriva target.
  Whether outsiders can host a derivative on ABF was not checked.
- Health: the 26.09 snapshot (2026-10-01) followed a gap in images that a review attributes
  to lack of time, "attempted sabotage" and technical problems. Rolling updates continued.

## PCLinuxOS
Not tested; from reviews and forum posts.
- RPM packages through APT-RPM and Synaptic, moving to dnf5. SysVinit, no systemd or elogind.
- 2026.06: Plasma 6.7.0 and kernel 6.18.35, already behind Tumbleweed at release.
- Packaging is mostly one person (lead developer Texstar). Too small a base to build on.

## AerynOS (formerly Serpent OS)
Not tested; from its site, blog, FAQ and DistroWatch.
- Independent, built from scratch with its own tools: `moss` (packages, atomic `/usr`
  transactions, the previous 5 states bootable) and `boulder` (YAML recipes). systemd,
  rolling, mostly built with LLVM/Clang and libc++.
- Status: alpha. Its site says it is "not yet recommended for daily driving". Snapshots in
  2026 tracked current desktops (Plasma 6.8 and Linux 7.2 in 2026.11, per a third-party site),
  with breaking moss CLI changes and a soft freeze on new packages while the repo format changed.
- CPU: built for x86-64-v2 only. v3x packages were planned and, per the installation FAQ,
  not built yet. Secure Boot via shim: planned, not shipped (no source confirms it).
- Steam, 32-bit Mesa and NVIDIA are packaged. Own build infrastructure; not on OBS.

## What other gaming distros do (from their pages and reviews, not tested here)
| Distro | Base | Notable |
|---|---|---|
| CachyOS | Arch | v3/v4/znver4 repos chosen by CPU; BORE and sched-ext kernels with a kernel manager GUI; CachyOS-Settings; ananicy-cpp rules; proton-cachyos |
| PikaOS 4.0 | Debian sid + experimental | Every package rebuilt with x86-64-v3, O3, LTO; CachyOS-patched kernel with switchable sched-ext; kernel manager; Pikman (APT, Flatpak, containers); separate NVIDIA ISO |
| Nobara | Fedora | Patched kernel, codecs and NVIDIA ready, welcome app, update GUI |
| Bazzite | Fedora Atomic | Image-based with rollback, SteamOS-like game mode, handheld support |
| Regata OS | openSUSE | "Game Access" hub for Steam, Epic, GOG, Battle.net and others; own app store; hybrid-graphics setup; no Secure Boot |
| MocaccinoOS 26.12 | Gentoo, binary via its own `luet` | Opt-in v3 layer (Mesa, Vulkan loader, FFmpeg, ...) in `glibc-hwcaps/x86-64-v3`, the same mechanism Tumbleweed uses; optional x86-64-v3 and sched_ext tuning in the installer; NVK/Zink on by default. Sabayon's successor. A third-party review counts 349 index entries (178 firmware), four volunteer maintainers, about $1/month in donations, and docs saying "not production ready" |

Several of these already rebuild a full archive for v3 (PikaOS) or carry a whole-distro
overlay (CachyOS), so a small team can do it with enough build capacity.

## Conclusions
- Void's repos are not tiny for a desktop: about 40% of Tumbleweed's binary count, with the
  gaming and desktop stack just as current. Its no-weak-deps model removes the reinstall
  problem outright, but removing a member of a meta is blocked, so curation moves into our
  own metas, as with onlyRequires on Tumbleweed.
- OpenMandriva ROME is the closest fit on paper: RPM, systemd, a Clang/LTO/PGO build of
  everything, Zen-optimized repos, and dnf5 handles Recommends the way we want.
- Every candidate lacks signed Secure Boot. Void and OpenMandriva lack x86-64-v3 builds
  (OpenMandriva has znver1 only).
- Public OBS is not openSUSE-only. Its `/distributions` list (checked 2026-12-11) offers
  Fedora Rawhide and releases, Debian Unstable/Testing/13, Ubuntu, Arch, Mageia Cauldron,
  Raspbian, Amazon Linux and openEuler. It has no Void or OpenMandriva target, and it
  can't build xbps packages. OpenMandriva is RPM, so OBS could build for it once a base
  project exists. Creating one needs "download on demand" repos, and OBS allows those to
  admins only (`validate_remote_permissions` in src/api/app/models/project.rb, master,
  2026-12-11: "Admin rights are required to change projects using remote resources").
  Routes: ask the openSUSE OBS admins for an OpenMandriva base, or run our own OBS.
- Moving Varanus to Void or OpenMandriva would lose: OBS, Secure Boot, and the work built
  on them. Tumbleweed's v3 libraries are a small loss: 122 packages, none of them graphics.
  On Void also systemd, nvidia-open and a current toolchain.
- Codecs in the base would be hosted by Varanus, not by the base distro. Whether Apeirux
  Studio should host patent-encumbered encoders is a legal question this note does not settle.

Sources: https://repo-default.voidlinux.org/current/ ,
https://github.com/void-linux/void-packages/issues/12495 ,
https://github.com/CasperGamingOne/cgo-void-repo ,
https://blog.pika-os.com/why-pikaos-is-not-just-another-gaming-distribution ,
https://www.linuxcompatible.org/story/pikaos-260820-nest-40-released-debianbased-gaming-and-creation-distro-updated/ ,
https://distrowatch.com/regata , https://voidforums.com/viewtopic.php?t=784 ,
https://www.mocaccino.org/blog/2026/08/05/new-optional-x86-64-v3-builds-zero-risk-for-everyone-else/ ,
https://fosswire.org/news/mocaccinoos-2612-ships-linux-61865-lts-mesa-2631-and-nvkzink ,
https://lxnaydesign.net/mocaccinoos/ ,
https://9to5linux.com/openmandriva-lx-26-09-rome-released-with-kde-plasma-6-7-and-linux-kernel-7-2 ,
https://linuxnation.social/blog/openmandriva_rome_26_09/ ,
https://forum.openmandriva.org/t/what-to-do-if-there-is-a-problem-installing-om-lx/3376 ,
https://forum.openmandriva.org/t/secure-boot/7064 ,
https://en.wikipedia.org/wiki/PCLinuxOS , https://aerynos.com/ , https://aerynos.dev/faq/installation/ ,
https://aerynos.com/blog/2024/12/23/serpent-os-enters-alpha/ , https://www.linux.org/threads/pclinuxos-2025-9-kde.63551/
