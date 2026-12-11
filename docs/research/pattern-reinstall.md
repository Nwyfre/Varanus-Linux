# Why removed packages come back on Tumbleweed (tested 2026-12-03)

Run it yourself: `docker run --rm -v "$PWD/tests/pattern-reinstall:/t:ro" opensuse/tumbleweed bash /t/test.sh`

Setup: installed pattern `fonts_opt` with recommends enabled (the container image
disables them by default via `no-recommends.conf`), then removed its recommended `stix-fonts`.

| Trigger | Default | `solver.onlyRequires=true` | `zypper al` lock |
|---|---|---|---|
| Pattern package updated (simulated via `in -f`) | **reinstalls** | no | no |
| `zypper inr` | **reinstalls** | no | no |
| `zypper dup` with the pattern unchanged | no | no | no |
| Unrelated install | no | no | no |

- It isn't pattern-specific. When `htop` (which recommends `strace`) was updated, it
  pulled a removed `strace` back in.
- `zypper rm -t pattern X` removes only the `patterns-*` package. Its contents stay installed.
- Tumbleweed's zypp config is the vendor file `/usr/etc/zypp/zypp.conf` plus
  `zypp.conf.d/*.conf`, merged per UAPI.6. Admin overrides go in `/etc/zypp/zypp.conf.d/`.

Follow-up 2026-12-11: a real update (not the `in -f` stand-in above) does the same on both
`zypper dup` and `zypper up`, for plain packages as well as patterns
(docs/research/recommends-update.md). How GeckoLinux handled it: docs/research/geckolinux.md.

GeckoLinux (dormant since its Aug 2022 release) avoids this by installing no
patterns and not auto-installing recommends after installation.
Sources: https://geckolinux.github.io/ ,
https://forums.opensuse.org/showthread.php/531698-Tumbleweed-update-question-zypper-dup-reinstalling-deleted-packages
