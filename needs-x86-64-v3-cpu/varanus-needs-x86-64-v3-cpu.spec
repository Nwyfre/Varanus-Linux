#
# spec file for package varanus-needs-x86-64-v3-cpu
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#
# Marker for the CPU-check hard gate (docs/decisions.md "CPU check"). In the x86_64_v3
# repositories the prjconf builds it as RPM arch x86_64_v3, which zypper hides on CPUs
# below x86-64-v3. Noarch meta packages require it, and pull their v3 packages with
# "Requires: (<pkg> if varanus-needs-x86-64-v3-cpu)", so on an older CPU zypper's error
# names this package instead of a random dependency.

# Arch-specific but ships no binaries: skip the empty -debugsource/-debuginfo packages.
%global debug_package %{nil}
Name:           varanus-needs-x86-64-v3-cpu
Version:        1.0
Release:        0
Summary:        Marker: Varanus Linux packages need an x86-64-v3 CPU
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
Source0:        LICENSE
ExclusiveArch:  %{x86_64}

%description
Varanus Linux builds its packages for x86-64-v3: Intel Haswell (2013) or newer,
AMD Excavator or Zen or newer. This package is built for that level only, so
zypper offers it only on such CPUs.

If zypper reports "nothing provides 'varanus-needs-x86-64-v3-cpu'", this
computer's CPU is older than x86-64-v3 and can't run Varanus Linux packages.

%prep
%setup -q -c -T
cp %{SOURCE0} .
cat > README <<'TXT'
varanus-needs-x86-64-v3-cpu marks this system as able to run packages built
for x86-64-v3 (Intel Haswell or newer, AMD Excavator/Zen or newer).
Varanus Linux meta packages require it. On an older CPU zypper doesn't offer
it, and installing them fails with "nothing provides
'varanus-needs-x86-64-v3-cpu'".
TXT

%build

%install

%files
%license LICENSE
%doc README

%changelog
