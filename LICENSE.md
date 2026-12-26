# License and provenance

This repository is not a single-license codebase.

## Project-authored runtime scripts and documentation

The runtime scripts, installer, tests, and documentation in this repository
are licensed under the MIT License. They are adapted from the runtime scripts
of [Zaknin/Creality-K1C-ethernet-driver](https://github.com/Zaknin/Creality-K1C-ethernet-driver)
v1.0.5, whose project-authored scripts and documentation were released under
the MIT License by their maintainer, with generic detection, hotplug watcher,
manifest loading, and other changes made for this repository.

Copyright (c) 2026 k1c-usb-ethernet contributors

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Kernel source and compiled kernel modules

`COPYING` contains the Linux kernel GPLv2 license text and must remain with the
runtime and source packages.

The copied module sources under `source/` keep their original upstream license
headers:

- `source/mii.c` is GPL-covered kernel code.
- `source/usbnet.c` is GPL-covered kernel code.
- `source/cdc_ncm.c` is dual BSD/GPL as stated in its file header.

The compiled runtime modules under `package/modules/` are built from those
kernel-derived sources. They are not MIT-licensed by this project and remain
under their respective GPLv2 / dual BSD-GPL terms. Corresponding source and
build records are provided under `source/`.

The MIT grant above applies to project-authored helper scripts and docs only;
it does not relicense kernel source, compiled kernel modules, vendor source,
firmware, SDKs, or toolchains.

## Third-party material

See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) for upstream credits and
provenance. External vendor kernel source, SDKs, toolchains, sysroots, and
firmware are not included in this repository or release assets. Users must
obtain those materials separately under their own applicable terms.
