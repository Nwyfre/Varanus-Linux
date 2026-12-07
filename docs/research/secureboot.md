# varanus-secureboot: MOK enrollment helper (tested 2026-12-07)

Run it yourself (host, QEMU only; inputs in the script header):
`tests/secureboot/vm-test.sh` (root locked) and `ROOT_PW=1 PORT=2225 tests/secureboot/vm-test.sh`.

Decision: decisions.md "kernel-cachyos MOK enrollment: the installer, plus a helper for later".
Package: `secureboot/` (`varanus-secureboot` 0.1.0, `:Core`, required by `varanus-base`).

## Setup
Tumbleweed Minimal-VM Cloud image (Snapshot20261204, shim 16.1, GRUB2) under QEMU/KVM with
OVMF and Microsoft Secure Boot keys, SELinux enforcing. `varanus-secureboot-0.1.0-0` from
`tools/local-build secureboot`, then `kernel-cachyos-7.3.7.2-4.1` from `:Kernel`, both
installed with `--no-recommends`. A lingering user `gamer` runs a stub notification server
(`tests/secureboot/notify-stub.py`) on its session bus. The test starts
`varanus-secureboot-notify.path` by hand: `graphical-session.target` refuses manual starts.

## Results

| Check | Root locked (`!*`) | Root has a password |
|---|---|---|
| Install pulls mokutil, libnotify-tools, openssl | yes | yes |
| `varanus-secureboot-check.service` enabled by preset | yes | yes |
| `varanus-secureboot-notify.path` enabled for all users (`--global`), linked from `graphical-session.target.wants` | yes | yes |
| Flag on stock Tumbleweed (certs from shim and kernel-default-base) | none | none |
| Kernel `%post` enrollment | fails (`Failed to get root password hash`, exit 255, zypper exit 107; kernel stays installed) | queues the cert |
| File trigger re-runs the check after the kernel install | yes, flag lists `75B9F6A1.crt` | yes, no flag (cert pending) |
| Notification in the running session | yes, `urgency=2` (critical) | none |
| `varanus-secureboot` as a user | refuses ("needs root"), exit 1 | same |
| `sudo varanus-secureboot` (password on stdin) | queues the cert, clears the flag; second run: "already queued" | "already queued" |
| MokManager (password from the helper or root's) | enrolled | enrolled |
| Boot after enrollment | kernel-cachyos, check service `success`, no flag, status `enrolled` | same |

Both runs: 0 fails.

## Findings
- **Stock Tumbleweed already has certs in `/etc/uefi/certs`:** `4659838C-shim-opensuse.crt`
  (openSUSE Secure Boot CA, from `shim`) and `F8CEAA94.crt` (openSUSE Secure Boot Signkey,
  from `kernel-default-base`). The Signkey isn't in MOK itself: `mokutil --test-key` reports
  it "not enrolled" unless `--ca-check` is given, which accepts it because its CA (shim's
  vendor cert) is in `MokListRT`. SUSE's `cert-script` passes `--ca-check` too. The first
  test run, without it, flagged the Signkey on a stock system.
- **`--ignore-keyring` is needed.** mokutil skips (`--test-key`: exit 255, "is already in
  the built-in trusted keyring"; `--import`: "Skip") any cert the running kernel has built
  in. kernel-cachyos builds in its OBS cert, so without the option the helper can't tell
  whether MOK has it while kernel-cachyos is running.
- **mokutil's exit codes** (0.7.3 source, `test_key`): 1 = not enrolled, 0 = skipped
  (enrolled, in `db`, pending in `MokNew`, or blocked), 255 = error, including the
  keyring and `--ca-check` skips. The helper classifies by exit code plus message.
- **Users can read the MOK state too:** `/sys/firmware/efi/mok-variables/*` is root-only
  (`0400`), but mokutil falls back to `efivars/MokListRT-*` (`0644`), and a user's
  `--test-key` gave the right answer. The check still runs as root: before login, and
  from the RPM trigger.
- **`%transfiletriggerin` runs after the kernel's `%post`:** with root's password set, the
  check found the cert already pending. It also ran when `varanus-secureboot` itself was
  installed (matching certs already on disk): two check runs in the journal.
- **mokutil reads the password from stdin when it isn't a TTY** (`read_hidden_line`),
  1 to 256 characters. The test pipes it in.

## Still to verify
- Notification in a real Plasma session (reached through `graphical-session.target`), on
  hardware. The VM test uses a stub server and starts the path unit by hand.
- MokManager on real firmware, and whether a missed "Press any key" keeps `MokNew` queued.
- The installer half of the decision (installer still Open).
