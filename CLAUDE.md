# Varanus Linux

Gaming/performance distro based on openSUSE Tumbleweed, built on public OBS
(build.opensuse.org). Targets x86-64-v3 and KDE Plasma first; v4/znver4 and
COSMIC/other desktops come later, so keep things target- and desktop-agnostic.

Start of session: read `docs/roadmap.md` (current status / next task). Load only
what the task needs: `docs/decisions.md` (architecture), `docs/system-config.md`
(settings/software lists), `docs/research/` (verified findings). See `README.md` for layout and `docs/decisions.md` for
settled and open design decisions. Read decisions.md before proposing changes
to architecture.

## Working conventions
- The host is CachyOS. Run `osc` and `obs-build` inside a Tumbleweed Docker container
  rather than on the host, so local builds match OBS.
- `osc/` holds osc working copies and is gitignored. This repo is the source of truth.
- Tumbleweed's zypp config is vendor `/usr/etc/zypp/zypp.conf` plus drop-ins in
  `zypp.conf.d/`. Ship our config as a vendor drop-in and never edit `/etc/zypp/zypp.conf`.
- The name must not use "openSUSE" (trademark).
- Nothing patent-encumbered or non-redistributable may be built on public OBS.
