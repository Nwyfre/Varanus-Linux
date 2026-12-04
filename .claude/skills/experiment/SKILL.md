---
name: experiment
description: Verify how Tumbleweed (zypper, systemd, rpm, packages, config paths) actually behaves by running a scripted experiment in a throwaway container, then record the result in docs/research with a reproducible test. Use before relying on any unverified claim about Tumbleweed behaviour, or when asked to test, verify, or research something.
argument-hint: "<question to answer>"
---

# Experiment

Pattern to follow: `docs/research/pattern-reinstall.md` + `tests/pattern-reinstall/test.sh`.

1. **State the question and the expected outcome** in one line each. If the answer
   would change a decision, say which one (decisions.md heading).
2. **Quick facts first.** If package metadata answers it, use `tools/tw-pkg`
   (info / provides / files / rdeps / plan) and skip the full experiment.
3. **Write `tests/<topic>/test.sh`.** Self-contained bash that prints one clear result
   line per case (`[case] -> result`). Compare a baseline against each variant. Keep
   noise out of the output (`-q`, `>/dev/null`) except what proves the result.
4. **Run it in a throwaway container,** never on the host:
   `docker run --rm -v "$PWD/tests/<topic>:/t:ro" opensuse/tumbleweed bash /t/test.sh`
   - The image disables recommends via `/usr/etc/zypp/zypp.conf.d/no-recommends.conf`.
     Remove it in the script when testing desktop-install behaviour.
   - Needs systemd (services, presets, sysctl at boot)? A plain container won't tell
     you. Say so, and either use a VM or note the limitation in the result.
   - Use `--privileged` only when the test needs it, and say why.
5. **Record `docs/research/<topic>.md`:** title with the test date, the run command, setup,
   a results table, conclusions as bullets, and sources. Only what the run showed;
   label anything inferred.
6. **Propagate:** if the result settles or changes a design choice, update
   `docs/decisions.md` (use the /decide skill). If it adds work, add it to the roadmap.
