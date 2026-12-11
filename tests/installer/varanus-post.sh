#!/bin/bash
# SPDX-License-Identifier: MIT
# Agama post-install script (chroot: false) for tests/installer/agama-vm-test.sh: runs in
# the installer after the packages are in; the new system is mounted at /mnt.
# Checks what an installer-side Varanus step can do with the first user's details
# (decisions.md "kernel-cachyos MOK enrollment", roadmap Phase 5 installer items):
#   1. read the first user from Agama's config, as the web UI leaves it
#   2. add that user to the gamemode and lact groups
#   3. queue the kernel-cachyos MOK cert with the user's password
#   4. remove the selinux pattern packages the product selects for Agama's sake
# The password is never printed: the log only says whether it was readable.
exec >/var/log/varanus-post.log 2>&1
echo "== varanus-post $(date -Is)"
cfg=$(agama config show) || { echo "RESULT config-show FAIL"; exit 0; }
user=$(jq -r '.user.userName // empty' <<<"$cfg")
hashed=$(jq -r '.user.hashedPassword // false' <<<"$cfg")
pw=$(jq -r '.user.password // empty' <<<"$cfg")
echo "RESULT user=$user hashedPassword=$hashed password_readable=$([ -n "$pw" ] && echo yes || echo no)"

# The installer's own usermod, run on the target with -R: with onlyRequired the target may
# have no shadow package (no usermod), as seen 2026-12-10.
for t in usermod passwd; do
  echo "-- target has $t: $(chroot /mnt sh -c "command -v $t" || echo no)"
done
for grp in gamemode lact; do
  if chroot /mnt getent group "$grp" >/dev/null; then
    usermod -R /mnt -aG "$grp" "$user" && echo "RESULT group $grp added" || echo "RESULT group $grp usermod-failed"
  else
    echo "RESULT group $grp missing"
  fi
done

echo "-- MOK: SecureBoot state: $(mokutil --sb-state 2>&1)"
echo "-- MOK: pending before: $(mokutil --list-new 2>&1 | grep -c 'Subject:')"
cert=$(chroot /mnt rpm -ql kernel-cachyos | grep '^/etc/uefi/certs/.*\.crt$' | head -1)
echo "-- MOK: kernel-cachyos cert: ${cert:-none}"
if [ -n "$cert" ] && [ -n "$pw" ] && [ "$hashed" = false ]; then
  if printf '%s\n%s\n' "$pw" "$pw" | mokutil --ignore-keyring --import "/mnt$cert"; then
    echo "RESULT mok import via stdin ok"
  else
    # Fallback: mokutil's own SHA-512 crypt hash, which MokManager checks
    h=$(mktemp); mokutil --generate-hash="$pw" >"$h" \
      && mokutil --ignore-keyring --import "/mnt$cert" --hash-file "$h" \
      && echo "RESULT mok import via hash-file ok" || echo "RESULT mok import FAIL"
    rm -f "$h"
  fi
fi
echo "-- MOK: pending after: $(mokutil --list-new 2>&1 | grep -c 'Subject:')"
echo "-- boot: $(grep -h '^GRUB_DEFAULT' /mnt/etc/default/grub); grubenv: $(grep -h saved_entry /mnt/boot/grub2/grubenv 2>/dev/null || echo none)"

# 4. SELinux: Agama writes security=selinux only when the "selinux" pattern is selected
# (agama-manager set_selinux_config), so the product selects it. decisions.md "Patterns and
# recommends" wants no patterns installed: drop the pattern packages, which leaves their
# contents (all Required by varanus-base) in place.
echo "-- selinux: $(grep -h '^GRUB_CMDLINE_LINUX_DEFAULT' /mnt/etc/default/grub); $(grep -h '^SELINUX=' /mnt/etc/selinux/config 2>/dev/null || echo no-config)"
echo "-- selinux: relabel flag: $(for f in /mnt/.autorelabel /mnt/etc/selinux/.autorelabel; do [ -e "$f" ] && printf '%s ' "$f"; done)"
chroot /mnt rpm -e patterns-base-selinux patterns-base-minimal_base \
  && echo "RESULT selinux pattern packages removed" || echo "RESULT selinux pattern removal FAIL"

# Test plumbing only: root ssh access to the installed system with the installer's key.
install -d -m700 /mnt/root/.ssh && cp /root/.ssh/authorized_keys /mnt/root/.ssh/ \
  && chroot /mnt systemctl enable sshd.service && echo "RESULT ssh key copied"
exit 0
