# KMPs for kernel-cachyos

decisions.md "KMPs for kernel-cachyos". Packages: `xpadneo/`, `xone/`, later
`nvidia-open-driver-G07-signed/`.

## Sources match Factory (checked 2026-12-09)
| Package | GitHub tag archive | Factory tarball | sha256 |
|---|---|---|---|
| xpadneo 0.10.5 | `atar-axis/xpadneo/archive/refs/tags/v0.10.5.tar.gz` | `xpadneo-0.10.5.tar.gz` | `084c1ef5…` (identical) |
| xone 0.5.8 | `dlundqvist/xone/archive/refs/tags/v0.5.8.tar.gz` | `v0.5.8.tar.gz` | `f1905d50…` (identical) |

## Local build (2026-12-09)
Local builds don't fetch `#!RemoteAsset`, and `kernel-cachyos-devel` comes from the
published `:Kernel` repo. obs-build has no project key, so `--nosignature` (digests are
still checked):
```
cp -a xpadneo build-out/src/ && curl -fsSLo build-out/src/xpadneo/v0.10.5.tar.gz <archive URL>
tools/local-build build-out/src/xpadneo -- --nosignature \
  --repository https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Kernel/x86_64_v3/ \
  --repository https://download.opensuse.org/repositories/home:/johnny_swingdice:/Varanus:/Core/x86_64_v3/
```
| Result | xpadneo | xone |
|---|---|---|
| RPMs | only `xpadneo-kmp-cachyos-0.10.5_k7.3.8_1` (no main package) | only `xone-kmp-cachyos-0.5.8_k7.3.8_1` |
| Module dir | `/usr/lib/modules/7.3.8-1-cachyos/updates/` | same |
| Requires | `kernel-cachyos`, `xpadneo = 0.10.5`, 67 `ksym(cachyos:…)` | built, not yet inspected |
| Provides | `xpadneo-kmp = 0.10.5` (satisfies Tumbleweed's `xpadneo`) | |
| rpmlint | `suse-zypp-packageand` from kernel-macros' template (filtered) | same |

- Local modules are unsigned (no project cert); OBS signs them (`needssslcertforbuild`,
  `BRP_PESIGN_FILES`). Not yet verified on OBS.
- No `-c` cert option: no `-ueficert` subpackage, kernel-cachyos ships the cert.
- `tools/check` can't parse KMP specs (needs a kernel tree in `/usr/src/linux-obj`), so it
  skips rpmlint/spec-cleaner for them; the built RPMs are rpmlinted by the build.
- Install test: `tests/kmp/install-test.sh` (run command in its header). Not yet completed.

## NVIDIA plan (G07, non-CUDA)
Factory sources: `tools/tw osc ls openSUSE:Factory nvidia-open-driver-G07-signed`.
Changes for our copy:
- Add `# needssslcertforbuild` (Factory's G07 spec has none).
- BuildRequires: `kernel-cachyos-devel` + `kernel-macros` instead of
  `%kernel_module_package_buildreqs`, `kernel-source`, `kernel-syms`, `kernel-syms-longterm`;
  add `cachyos` to `%kernel_module_package`; `%kbuildver` queries `kernel-cachyos-devel`.
- Don't build the `-check` subpackage (name overlaps Tumbleweed's). Drop `_multibuild` and
  the CUDA/aarch64 Source16-20 block.
- Source0 as `#!RemoteAsset` of the GitHub tag archive 620.85.02, after comparing its
  digest with Factory's `open-gpu-kernel-modules-620.85.02.tar.gz`.
- Copy the patches, `pci_ids-620.85.02`, `pci_ids-supported`, helper scripts, `_constraints`.
- `kernel-cachyos-devel` ships `/usr/lib/modules/<krel>/source`, so the spec's `SYSSRC` works.
