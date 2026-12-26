# Building and extending the driver bundle

v0.2.0 ships prebuilt modules built by the upstream project
[Zaknin/Creality-K1C-ethernet-driver](https://github.com/Zaknin/Creality-K1C-ethernet-driver)
v1.0.5 for the K1C/K1SE Linux `4.4.94` MIPS kernel. Adding chipset support
means building Linux 4.4.94 kernel modules for that exact kernel and adding
them to `package/modules/` plus `package/modules.manifest`; the runtime
scripts do not need to change.

## Target

- Kernel: Linux `4.4.94`, MIPS32_R2, SMP, preempt
- Vermagic: `4.4.94 SMP preempt mod_unload MIPS32_R2 32BIT`
- Module signing: off; `CONFIG_MODVERSIONS` off
- No `modprobe`/`udev`/`depmod` on the printer: modules are loaded with
  `insmod` in the order listed in `package/modules.manifest`
- No `CONFIG_FW_LOADER`: drivers that require external firmware files at load
  time (some newer Realtek chips) are not suitable without a loader/shim

The upstream source archive is included under `source/` with its build
records (`source/build-records/final.config`), docs
(`source/docs/BUILD-FROM-SOURCE.md`), and source (`source/source/`). The
upstream source is a minimal kernel-tree subset that still needs an external
compatible Ingenic K1C SDK/kernel/toolchain to build. Those vendor tools are
not included here; obtain them under their own terms.

## Adding a driver module

1. Build the `.ko` against the exact K1C kernel sources/config and the Ingenic
   toolchain used for the existing modules. Keep the vermagic identical.
2. Check its dependencies. Load order must be `mii` -> `usbnet` -> generic
   class drivers (`cdc_ncm`, `cdc_ether`, `rndis_host`, ...) -> vendor drivers
   (`r8152`, `asix`, `ax88179_178a`, ...). If module B uses symbols exported by
   module A, A must appear earlier in `modules.manifest`.
3. Copy the `.ko` to `package/modules/` and add a line to
   `package/modules.manifest`:
   ```text
   <module_name> <sha256> modules/<file>.ko
   ```
4. Add the module to `package/module-hashes.sha256` and regenerate
   `package/SHA256SUMS` (see below).
5. Test on a K1C with the adapter, or at least confirm `insmod` succeeds and
   `detect-usb-ethernet.sh --info` shows the interface bound to the driver.
   `start-usb-ethernet.sh --load-only` loads without touching routing.

Do not hardcode USB IDs or interface names in the runtime scripts. Add a new
module only and let the kernel bind it; `detect-usb-ethernet.sh` will find the
resulting interface automatically.

## Candidate modules for the next layer

Based on the upstream `final.config`, the kernel was configured (`=m`) for:

- `cdc_ether` (`CONFIG_USB_NET_CDCETHER`) - CDC-ECM plus dependency of RNDIS
- `rndis_host` (needs `CONFIG_USB_NET_RNDIS_HOST` changed to `m` in the kernel
  config/source rebuild, not just a module build from the current config)
- `asix` (`CONFIG_USB_NET_AX8817X`) - AX88772/AX88178 families
- `ax88179_178a` (`CONFIG_USB_NET_AX88179_178A`)
- `r8152` (`CONFIG_USB_NET_R8152`) - Linux 4.4 version covers RTL8152/8153,
  not RTL8156; newer Realtek vendor driver would need backporting
- `smsc95xx`, `smsc75xx`, `dm9601`, `sr9700`, `sr9800`, `mcs7830`,
  `cdc_eem` - long-tail modules, not enabled in the upstream config, so they
  require reconfiguring and rebuilding against the kernel tree

See [SCOPE-multi-chipset.md](SCOPE-multi-chipset.md) for details, and keep
GPL source/offers for any added GPL kernel modules available in `source/`.

## Regenerating package hashes

From the repository root in Git Bash/Linux:

```sh
cd package
# update module lines in module-hashes.sha256 and modules.manifest as needed
( cd . && find . -type f ! -name SHA256SUMS -print | sed 's#^\./##' | LC_ALL=C sort | xargs sha256sum ) > SHA256SUMS
sha256sum -c SHA256SUMS
sha256sum -c module-hashes.sha256
```

`install.sh` verifies `SHA256SUMS` and `module-hashes.sha256` before copying
anything to `/usr/data`.

## Runtime script testing

Tests are plain POSIX shell and run on Linux/macOS/WSL/Git Bash:

```sh
sh tests/run-tests.sh
```

The live behavior (interface detection, DHCP, route failover) requires the
printer kernel and a real adapter. Do not load these `4.4.94` modules on a
different kernel.
