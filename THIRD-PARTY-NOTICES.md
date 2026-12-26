# Third-party notices and provenance

## Zaknin/Creality-K1C-ethernet-driver

- Project: <https://github.com/Zaknin/Creality-K1C-ethernet-driver>
- Base used: release **v1.0.5** (runtime and source archives)
- Copyright: upstream project authors/contributors
- License: kernel modules and kernel-derived sources are GPLv2 (with
  `cdc_ncm.c` dual BSD/GPL); project-authored runtime scripts and docs are
  MIT as described in the upstream `LICENSE.md`.

The prebuilt kernel modules in `package/modules/` are the upstream v1.0.5
modules, unchanged:

| File | SHA-256 |
|---|---|
| `modules/mii.ko` | `a66d280aa643319a848260e8ade6373415a61e1e07c73e16dacd33f75ac497d8` |
| `modules/usbnet.ko` | `8a582cb3f480f86126dacc2b7255b45efcb4fb58d591007e6ba653bee08da85d` |
| `modules/cdc_ncm.ko` | `f12a6cc8faf904a72cb44e21e6ec520efe24b37ae9999a40a1ca0183517d7271` |

The source subset in `source/` (Linux kernel USB-Ethernet source files,
Ingenic build records, build scripts, and upstream docs) is taken from the
upstream v1.0.5 source archive. It retains the upstream license files
(`source/COPYING`, `source/LICENSE.md`) and file headers. `source/mii.c`,
`source/usbnet.c`, and `source/cdc_ncm.c` are the Linux kernel versions used
for the K1C kernel, with upstream modifications in `cdc_ncm.c` documented in
its header and `source/docs/FILTER-MODES-v1.0.5.md`.

Changes in this repository relative to upstream v1.0.5:

- generic USB Ethernet interface detection (no vendor/product allowlist and no
  hardcoded `usb0` name);
- module manifest loader with SHA-256 verification;
- boot-time hotplug watcher (`primary-watch.sh`);
- dynamic interface handling in DHCP, routing, monitor, stop, status, and
  uninstall scripts;
- installer and integrity-checking updates;
- new documentation and tests.

These changes are released under the MIT License for project-authored material
(see `LICENSE.md`), while the kernel modules and kernel-derived source remain
under their original GPLv2 / dual BSD-GPL terms.

## Linux kernel

The MII, USB network framework, and CDC-NCM code is derived from the Linux
kernel (GPLv2; `cdc_ncm.c` dual BSD/GPL). See `COPYING` for the GPLv2 text.

## Creality / Ingenic

Creality, K1C, K1SE, and related names are trademarks of their respective
owners. This is an independent community project and is not affiliated with or
endorsed by Creality or Ingenic. No vendor firmware, SDK, or toolchain is
included in this repository or its release assets.
