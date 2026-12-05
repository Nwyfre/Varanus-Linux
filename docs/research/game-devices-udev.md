# Controller udev rules: steam-devices vs game-devices-udev (tested 2026-12-05)

Run it yourself: `tests/game-devices-udev/compare.sh [gdu-ref]` (host git + python3,
RPM through `tools/tw`; the default ref is tag 1.1)

Setup: Tumbleweed steam-devices 20260625+git.22ec85e-1.1, udev/systemd 262.2, and
game-devices-udev (gdu, codeberg.org/fabiscafe/game-devices-udev) at tag 1.1 (2026-10-10).
Tumbleweed doesn't package gdu.

## What stock Tumbleweed already grants
- systemd's `70-uaccess.rules:67` tags evdev nodes that have `ID_INPUT_JOYSTICK` with
  `uaccess`, so the logged-in user can already read any controller the kernel and hwdb
  classify as a joystick.
- No systemd rule grants access to a controller's **hidraw** node. Steam Input, SDL's
  HIDAPI drivers and browser config tools (WebHID/WebUSB) need hidraw or raw USB. Both
  packages exist to close that gap.

## steam-devices is not installed on Varanus
- It has `Supplements: steam` and nothing in Tumbleweed requires it except the MicroOS,
  Aeon, Kalpa and tik patterns. `solver.onlyRequires` also ignores Supplements.
- `tools/tw-pkg plan` on the varanus-gaming set from Tumbleweed (steam, lutris,
  gamescope, wine-staging and the rest): 674 packages on Varanus, and steam-devices
  appears only in the "stock Tumbleweed would also pull" list.
- Fixed in varanus-gaming 0.2.1 with `Requires: steam-devices`.

## Coverage (uaccess grants, vendor:product)
| | steam-devices | gdu 1.1 |
|---|---|---|
| Exact vendor:product pairs | 90 | 120 |
| Vendor-wide | 28de Valve, 2dc8 8BitDo, 04b4 Cypress ("Flydigi"), 37d7 Flydigi | 28de Valve, 1fc9 NXP, 0d28 ARM mbed, 15a2 Freescale (all three for Stadia flashing) |
| Only in this one | Switch 2 Joy-Con (R)/(L) and Pro 057e:2066/2067/2069; all 8BitDo and Flydigi hidraw | 21 pairs, listed below |

Pairs only gdu covers (names from gdu's comments):
- Microsoft: Xbox 360 pad 028e, Xbox One S 02ea, Xbox One 02fd, 360 Wireless Receiver 0719
- Logitech F310 c216 and F710 c21f; PlayStation VR 054c:09af
- Nintendo vendor ID: Mayflash DolphinBar 0306, Joy-Con charging grip 200e;
  0315/0323 sit under "HTC VIVE Cosmos" in gdu, with 0bb4:0313
- Twin USB Gamepad 0810:e301; ZeroPlus/Nyko Xbox pads 0c12:8801/8802/8810;
  Hori Pokkén pad 0f0d:0092; Betop 11c0:4001; Razer Raion 1532:1100;
  Stadia 18d1:9400; VKB Gladiator NXT R 231d:0200
- gdu main (after 1.1) adds Saitek X52 Pro 06a3:0762 (full USB, for its LEDs and MFD)

gdu also has 28 rules that match on something other than an ID:
- Most set `ID_INPUT_JOYSTICK=1` for devices the kernel misclassifies: 8BitDo models
  (matched by input name or ID), Twin USB Gamepad, and the Switch Pro Controller over USB (057e:2009).
- Name matches for Xbox 360 pad, Xbox 360 Wireless Receiver and Xbox Wireless Controller.
- Two rules duplicate steam-devices: the early `/dev/uinput` static node and the
  "Lic Pro Controller" hidraw rule.

steam-devices' `51-these-are-not-joysticks-rm.rules` (904 lines, from
udev-joystick-blacklist) has no gdu counterpart. It clears `ID_INPUT_JOYSTICK` on
mice and keyboards that report themselves as joysticks.

## Notes for packaging gdu
Packaged as `game-devices-udev/` (2026-12-05); the spec strips the `google` file's
"Controller Update" section and its %check asserts the result.
- MIT; meson; installs `71-<vendor>-gdu.rules` into `<prefix>/lib/udev/rules.d`, with
  one boolean option per vendor file (`-Dgoogle=false` and so on) plus `udev_priority`.
- 71 sorts after systemd's 70-uaccess, but gdu sets `TAG+="uaccess"` itself, and
  the ACLs are applied in 73-seat-late, so the order works. **Not tested:** both
  packages installed together on a booted system. The overlapping rules set the same
  `MODE="0660"` and `TAG+="uaccess"`, so they should be harmless.
- Broad grants: gdu's `google` file gives the seat user every NXP (1fc9) and ARM mbed
  (0d28) USB device and every Freescale (15a2) hidraw device; steam-devices does the same
  for every Cypress (04b4) hidraw device. uaccess only applies to the active local
  session.

## Sources
- game-devices-udev: https://codeberg.org/fabiscafe/game-devices-udev (tag 1.1, main at
  d28c973 on 2026-11-25), `meson.build`, `meson_options.txt`, `NEWS.md`
- steam-devices: Tumbleweed RPM above (upstream https://github.com/ValveSoftware/steam-devices/)
- systemd rules: `70-uaccess.rules`, `73-seat-late.rules` from Tumbleweed's systemd/udev 262.2 RPMs
