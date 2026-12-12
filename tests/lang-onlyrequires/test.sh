#!/bin/bash
# SPDX-License-Identifier: MIT
# Does solver.onlyRequires drop the -lang packages Tumbleweed installs for a requested
# locale? -lang packages declare "Provides: locale(<pkg>:<lang>)", libsolv's locale
# namespace, rather than a plain Supplements. Dry runs only, in a throwaway container:
#   docker run --rm -v "$PWD/tests/lang-onlyrequires:/t:ro" opensuse/tumbleweed bash /t/test.sh
set -uo pipefail
Z=zypper
PKGS="snapper dolphin konsole kate libQt6Core6 plasma6-workspace"

# The image turns Recommends off; remove that so the flags below decide.
rm -f /usr/etc/zypp/zypp.conf.d/no-recommends.conf
$Z -n -q --gpg-auto-import-keys ref >/dev/null

plan() { # plan FLAG -> package names zypper would install
  # shellcheck disable=SC2086
  $Z -n -x in -D "$1" $PKGS 2>/dev/null \
    | sed -n '/<to-install>/,/<\/to-install>/ s/.*<solvable type="package" name="\([^"]*\)".*/\1/p' | sort -u
}
langs() { grep -E -- '-lang$|-translations$|^bundle-lang-' || true; }

echo "[declaration] snapper-lang Provides for de: $($Z -n -q info --provides snapper-lang 2>/dev/null | grep -o 'locale(snapper:de)' | head -1)"
echo "[declaration] qt6-translations Provides locale(): $($Z -n -q info --provides qt6-translations 2>/dev/null | grep -c 'locale(')"

for case in none de; do
  if [ "$case" = de ]; then $Z -n -q addlocale de >/dev/null; fi
  echo "[locales $case] requested: $($Z -n -q locales 2>/dev/null | grep '^i' | cut -d'|' -f2 | tr -d ' ' | tr '\n' ' ')"
  rec=$(plan --recommends); req=$(plan --no-recommends)
  echo "[locales $case] total: recommends $(wc -l <<<"$rec"), onlyRequires $(wc -l <<<"$req")"
  echo "[locales $case] lang packages: recommends $(langs <<<"$rec" | grep -c .), onlyRequires $(langs <<<"$req" | grep -c .)"
  # A -lang package that only the Recommends install has, although onlyRequires installs
  # the package it translates: that translation is lost to onlyRequires itself.
  lost=""
  for l in $(langs <<<"$rec" | grep -- '-lang$'); do
    base=${l%-lang}
    if grep -qx -- "$base" <<<"$req" && ! grep -qx -- "$l" <<<"$req"; then lost+="$l "; fi
  done
  echo "[locales $case] -lang lost although its package is installed: ${lost:-none}"
  echo "[locales $case] other translation packages only with Recommends: $(comm -23 <(langs <<<"$rec" | grep -v -- '-lang$') <(langs <<<"$req") | tr '\n' ' ')"
done
