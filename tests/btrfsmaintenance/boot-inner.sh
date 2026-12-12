#!/bin/bash
# SPDX-License-Identifier: MIT
# Runs inside the container started by boot-test.sh: install, then become systemd.
zypper -n -q refresh >/dev/null 2>&1
zypper -n -q in systemd util-linux-systemd >/dev/null 2>&1
zypper -n -q in btrfsmaintenance >/dev/null 2>&1
exec /usr/lib/systemd/systemd
