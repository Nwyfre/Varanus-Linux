#
# spec file for package varanus-cpu-check
#
# Copyright (c) 2026 Apeirux Studio LLC and Varanus Linux contributors
# SPDX-License-Identifier: MIT
#
# The MIT license above covers this spec file. The License: tag below
# describes the packaged software.
#

Name:           varanus-cpu-check
Version:        0.1.0
Release:        0
Summary:        Refuses to install Varanus Linux packages on CPUs below x86-64-v3
License:        MIT
URL:            https://github.com/Nwyfre/Varanus-Linux
Source0:        LICENSE
# %%check reads the hwcaps list of the dynamic loader (glibc), which the build root has.
BuildRequires:  glibc
BuildArch:      noarch

%description
Varanus Linux builds its packages for x86-64-v3 (Intel Haswell, AMD Excavator or
Zen, and newer). Packages with code compiled for x86-64-v3 require this one, whose
installation fails on an older CPU, so zypper stops before installing them.

Set VARANUS_SKIP_CPU_CHECK=1 to install anyway, for example into an image for
another machine.

%prep
cp %{SOURCE0} .

%build

%install

%check
# The gate reads "x86-64-v3 (supported" from the dynamic loader's --help, which lists
# the glibc-hwcaps subdirectories. Fail the build if glibc changes that output, so the
# gate doesn't silently stop working (it lets the install through when the list is
# missing). The build host's own CPU level doesn't matter here.
/lib64/ld-linux-x86-64.so.2 --help | grep -q '^  x86-64-v3'

# docs/decisions.md "CPU check". Lua, as nothing is installed yet when %%pretrans runs
# in a new root. Errors are allowed through: only a CPU that the loader reports as
# below x86-64-v3 is refused.
%pretrans -p <lua>
local function exists(path)
  local f = io.open(path, "r")
  if f then f:close() return true end
  return false
end
-- Build roots (OBS, KIWI image builds) and explicit overrides.
if exists("/.buildenv") or exists("/image/config.xml") or
   os.getenv("VARANUS_SKIP_CPU_CHECK") == "1" then
  return
end
local ld = "/lib64/ld-linux-x86-64.so.2"
if not exists(ld) then return end
-- zypper runs rpm with GLIBC_TUNABLES=glibc.cpu.hwcaps=-SSE4_1,..., which hides the
-- CPU's real levels from the loader (it then reports even x86-64-v2 as unsupported):
-- clear it for this one command.
local p = io.popen("GLIBC_TUNABLES= " .. ld .. " --help 2>/dev/null")
if not p then return end
local out = p:read("*a") or ""
p:close()
if not out:find("glibc-hwcaps", 1, true) or out:find("x86-64-v3 (supported", 1, true) then
  return
end
error("this CPU doesn't support x86-64-v3 (Intel Haswell, AMD Excavator or Zen, or " ..
      "newer). Varanus Linux packages are built for x86-64-v3 and won't run on it, and " ..
      "kernel-cachyos wouldn't boot. Remove the Varanus repositories, or set " ..
      "VARANUS_SKIP_CPU_CHECK=1 to install anyway (for example into an image for " ..
      "another machine).", 0)

%files
%license LICENSE

%changelog
