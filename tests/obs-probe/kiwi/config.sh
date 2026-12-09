#!/bin/bash
# SPDX-License-Identifier: MIT
# Runs in the image root at the end of the KIWI build. Prints the worker CPU's
# x86-64 levels and the arch of the probed RPMs into the build log ("probe:" lines).
set -euo pipefail
echo "probe: loader: $(/lib64/ld-linux-x86-64.so.2 --help | grep -o 'x86-64-v[234] (supported, searched)' | tr '\n' ' ')"
echo "probe: rpms: $(rpm -q --qf '%{NAME}.%{ARCH} ' varanus-needs-x86-64-v3-cpu ananicy-cpp)"
