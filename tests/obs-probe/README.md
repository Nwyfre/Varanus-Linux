# OBS probe for kernel-cachyos

Throwaway package that checks two things on build.opensuse.org before the
kernel-cachyos spec relies on them (results: `docs/research/kernel-cachyos.md`):

1. scmsync fetches a `#!RemoteAsset` source (the 270 MB CachyOS release tarball + `.asc`)
   server-side, and `gpgv` verifies it against `pkg/cachyos.keyring` (Peter Jung
   E8B9AA39F054E30E8290D492C3C4820857F654FE, Eric Naim E18447AC260021D31F3FF6C4C8A2A4774B8B63C4,
   from keyserver.ubuntu.com).
2. `# needssslcertforbuild` + `BRP_PESIGN_FILES` gets a `.ko` signed with the project cert.

Steps (after `tests/obs-probe/` is on main):

    tools/tw osc meta prj -F tests/obs-probe/probe.meta.xml home:johnny_swingdice:Varanus:Probe
    tools/tw osc meta pkg -F tests/obs-probe/probe-pkg.meta.xml home:johnny_swingdice:Varanus:Probe varanus-obs-probe
    tools/tw osc results home:johnny_swingdice:Varanus:Probe varanus-obs-probe
    tools/tw osc buildlog home:johnny_swingdice:Varanus:Probe tumbleweed x86_64 varanus-obs-probe   # in a checkout
    tools/tw osc getbinaries home:johnny_swingdice:Varanus:Probe varanus-obs-probe tumbleweed x86_64
    # check: modinfo -F signer / sig_hashalgo on the extracted hello.ko
    tools/tw osc rdelete -r home:johnny_swingdice:Varanus:Probe -m "probe done"
