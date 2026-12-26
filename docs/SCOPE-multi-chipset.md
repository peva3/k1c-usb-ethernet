# K1C USB Ethernet — multi-chipset support scope

> **Status update (v0.2.0):** the runtime side of this scope is implemented:
> interface detection is sysfs/topology based, modules load from
> `modules.manifest`, and a boot-time watcher handles hot-plug and dynamic
> interface names. Adapter coverage is still limited to the shipped drivers
> (`mii`, `usbnet`, `cdc_ncm`). The driver layers below remain the roadmap for
> broader chipset support.

Date: 2026-12-26
Target examined: Creality K1C (2023 generation), Linux `4.4.94` MIPS32_R2, vendor kernel config from the `Zaknin/Creality-K1C-ethernet-driver` v1.0.5 build records.

## 1. Bottom line

Broad adapter support is feasible, but it is **80% a kernel-module packaging problem and 20% a runtime-script problem**.

The current runtime is tightly scoped to two USB IDs and to an interface named `usb0`:

- USB ID allowlist: `0bda:8156` (Realtek RTL8156) and `0b95:1790` (ASIX AX88179).
- Hardcoded interface name `usb0` in module start, DHCP, route monitor, stop and status scripts.
- Only three modules are shipped: `mii.ko`, `usbnet.ko`, `cdc_ncm.ko`.

The running vendor kernel has almost no USB Ethernet support built in; it has no `/lib/modules` and no automatic `modprobe`/udev loading. Every adapter family therefore needs its kernel module built for the exact K1C kernel/ABI and shipped in the runtime.

Realistic coverage in layers:

| Layer | Modules added | Typical adapters covered |
|---|---|---|
| Current | `cdc_ncm` | Any adapter exposing CDC-NCM (RTL8156/RTL8156B, AX88179/AX88179A in CDC mode, many modern dongles) |
| Core bundle | `cdc_ether`, `rndis_host`, `r8152`, `ax88179_178a`, `asix` | Most mainstream adapters: CDC-ECM, RNDIS, Realtek RTL8152/RTL8153, ASIX AX88179/AX88772/AX88178 families |
| Long-tail bundle | `smsc95xx`, `smsc75xx`, `dm9601`, `sr9700`, `sr9800`, `mcs7830`, `cdc_eem` (optional: `lan78xx`, `ch9200`) | Cheap 10/100 dongles, SMSC hub/NIC chips, some older/odd devices |
| Special cases | vendor Realtek `r8152`, RNDIS config quirks, newer K1C hardware/kernel | RTL8156/8157/8159 with vendor-only config, multi-config RNDIS devices, 2025 K1C revision |

Core bundle + current code path should cover the large majority of consumer USB Ethernet adapters. 100% coverage of every device on the market is not realistic because some devices use vendor-only configurations, newer chips not supported by Linux 4.4 drivers, or unusual multi-configuration layouts.

---

## 2. Kernel facts that constrain the design

From the v1.0.5 kernel build records (`final.config`) and Linux 4.4.94 sources:

- Kernel: `4.4.94`, vermagic `4.4.94 SMP preempt mod_unload MIPS32_R2 32BIT`.
- `CONFIG_MODVERSIONS` off, module signing off, `CONFIG_MODULE_FORCE_LOAD=y`.
- No `CONFIG_FW_LOADER`: drivers requiring external firmware files cannot load firmware unless the firmware is embedded or the kernel is rebuilt.
- No `modprobe` dependency database on the printer: the runtime must load modules in the right order with `insmod`.
- `CONFIG_MII=m`, `CONFIG_USB_USBNET=m`, `CONFIG_PHYLIB=y`, `CONFIG_CRC32=y`, `CONFIG_CRC16=y`, `CONFIG_BITREVERSE=y`, `CONFIG_CRYPTO_HASH=y`, `CONFIG_CRYPTO_SHA256=y`.
- Already configured as modules in the vendor config but not shipped in the current release:
  - `CONFIG_USB_NET_AX8817X=m`
  - `CONFIG_USB_NET_AX88179_178A=m`
  - `CONFIG_USB_NET_CDCETHER=m`
  - `CONFIG_USB_NET_CDC_NCM=m` (shipped)
  - `CONFIG_USB_NET_NET1080=m`, `CONFIG_USB_NET_CDC_SUBSET=m`, `CONFIG_USB_NET_ZAURUS=m` (not relevant for normal Ethernet dongles)
- Not enabled in the vendor config: `CONFIG_USB_NET_RNDIS_HOST`, `CONFIG_USB_RTL8152`, `CONFIG_USB_NET_SMSC95XX`, `CONFIG_USB_NET_SMSC75XX`, `CONFIG_USB_NET_DM9601`, `CONFIG_USB_NET_SR9700`, `CONFIG_USB_NET_SR9800`, `CONFIG_USB_NET_MCS7830`, `CONFIG_USB_NET_CDC_EEM`, `CONFIG_USB_LAN78XX`, `CONFIG_USB_NET_CH9200`, `CONFIG_USB_NET_CDC_MBIM`.
- 4.4.94's in-tree `r8152` supports only RTL8152/RTL8153 (plus a few rebranded Samsung/Lenovo/Linksys/NVIDIA IDs). It does **not** support RTL8156/RTL8157/RTL8159. RTL8156 works today only because it exposes a CDC-NCM configuration.

### USB configuration-selection quirk

Linux 4.4's `usb_choose_configuration()` picks the first non-vendor-specific configuration, regardless of which drivers are loaded. Special case: if config 1 is RNDIS/ActiveSync and the device has multiple configurations, the kernel skips it when the kernel was built without `CONFIG_USB_NET_RNDIS_HOST` (or its module symbol). The running K1C kernel was built without it, so:

- Single-configuration RNDIS adapters can work after loading `rndis_host.ko`.
- Multi-configuration adapters with config 1 = RNDIS and a later vendor-specific config will have the RNDIS config skipped at enumeration and will need a vendor module or a configuration-switch workaround. Building `rndis_host.ko` later does not change that compiled-in usb-core behavior.
- Multi-configuration devices with a CDC-ECM/NCM configuration work because usb-core selects the first CDC-class config.

---

## 3. Driver coverage matrix

Kernel 4.4.94 source / mainline driver matches, and what is in the current K1C config:

| Family / examples | Linux 4.4.94 module | Current config | What needs to happen |
|---|---|---|---|
| CDC-NCM (generic class 02/0d) | `cdc_ncm.ko` | `=m`, shipped | Already works; remove USB ID allowlist and interface-name assumptions |
| CDC-ECM (generic class 02/06 + vendor IDs incl. RTL8152/8153 ECM, AX88179 ECM) | `cdc_ether.ko` | `=m`, not shipped | Build and ship; load before vendor drivers |
| RNDIS (single-config USB dongles; MS class 02/02/ff) | `rndis_host.ko` (needs `cdc_ether.ko`) | not set | Enable/build; ship with `cdc_ether`; document multi-config caveat |
| Realtek RTL8152/RTL8153 (and Samsung/Lenovo/Linksys/NVIDIA rebadges) | `r8152.ko` | not set | Enable/build; no external firmware required in 4.4.94; load after generic class drivers |
| ASIX AX88179/AX88178A (0b95:1790, 0b95:178a, Samsung/Sitecom/Lenovo) | `ax88179_178a.ko` | `=m`, not shipped | Build and ship; generic CDC drivers already cover CDC-config variants |
| ASIX AX8817x: AX88772/AX88772A/B, AX88172, AX88178 | `asix.ko` (`asix_devices.o`, `asix_common.o`, `ax88172a.o`) | `=m`, not shipped | Build and ship; common USB2 10/100 and gigabit dongles |
| SMSC LAN95xx (LAN9512/9514/9530 etc.) | `smsc95xx.ko` | not set | Enable/build; CRC16/BITREVERSE/CRC32 are built in |
| SMSC LAN75xx (LAN7500 etc.) | `smsc75xx.ko` | not set | Enable/build; same helper dependencies |
| Davicom DM9601/DM962x cheap 10/100 | `dm9601.ko` | not set | Enable/build; CRC32 built in |
| CoreChip SR9700 / SR9800 | `sr9700.ko`, `sr9800.ko` | not set | Enable/build; CRC32 built in |
| MosChip MCS7830/7832/7730 | `mcs7830.ko` | not set | Enable/build; older/smaller install base |
| CDC-EEM | `cdc_eem.ko` | not set | Optional; rare |
| Microchip LAN78xx (LAN7515/LAN7800) | `lan78xx.ko` | not set | Optional/late; selects MICROCHIP_PHY which is not built; test carefully |
| QingHeng CH9200 | `ch9200.ko` | not set | Optional/rare |
| Realtek RTL8156/57/59 vendor driver | vendor `r8152.ko` | not applicable | Optional only; 4.4.94 in-tree driver lacks support, new vendor driver needs old-kernel backport shims and may need firmware (FW_LOADER off). USB2 port caps throughput anyway; prefer CDC-NCM-compatible adapters |
| RTL8150, Pegasus, CATC, Kaweth, CDC-MBIM | old/rare/cellular | not set | Not worth supporting for Ethernet dongles |

Notes:

- `rndis_host` selects `cdc_ether`; `cdc_ether` must be loaded first (or at least present) because `rndis_host` uses symbols exported by `cdc_ether`.
- `asix`, `ax88179_178a` use `PHYLIB=y` built into the kernel; `r8152` selects MII/CRC32/CRYPTO helpers that are already present.
- Final load order should be generated from `modules.dep`/build metadata, not guessed. Expected order: `mii` -> `usbnet` -> generic class drivers (`cdc_ncm`, `cdc_ether`, `rndis_host`, optionally `cdc_eem`) -> vendor drivers (`r8152`, `ax88179_178a`, `asix`, `smsc95xx`, `smsc75xx`, `dm9601`, `sr9700`, `sr9800`, `mcs7830`).

---

## 4. Runtime changes needed to be chipset-agnostic

Current hardcoded points found in the deployed v1.0.5 runtime:

- `start-usb-ethernet.sh`: `wait_for_adapter` allowlists `0bda:8156` and `0b95:1790`; `wait_for_usb0` looks only for `usb0`; hash constants hardcoded for three modules.
- `S46usb_ethernet_primary`: `lsusb | grep -qiE '0bda:8156|0b95:1790'`.
- `start-primary-ethernet.sh`: `USB_IF` default `usb0`, pid file names `udhcpc-usb0.pid`, log text and `udhcpc -i "$USB_IF"` rely on library default.
- `primary-routing-lib.sh`: `USB_IF="${USB_IF:-usb0}"`; state files named `usb0.*`; many functions read/write those names.
- `usb0-route-monitor.sh` and `usb0-udhcpc-script.sh`: usb0 filenames/state names; actual interface comes from `USB_IF` variable, so mostly these need dynamic `USB_IF` plus generic process matching.
- `stop-primary-ethernet.sh`: process matcher requires `"udhcpc -i usb0 "` — **will fail to stop DHCP for any interface not named `usb0`**.
- `status-usb-ethernet.sh` and `ethernet-failover-status.sh`: hardcode `usb0` and the two USB IDs.
- `ensure.sh` / helper hook: only restores/starts when one of the two IDs is present.
- `package-manifest.txt` / `SHA256SUMS`: hardcoded module list.

### Proposed generic runtime design

1. **Interface-driven detection**
   - Enumerate `/sys/class/net/*/device`; resolve the device path and select interfaces whose device path is under USB (not `lo`, not `wlan0`).
   - Read USB VID/PID and driver name only for diagnostics/logging, never as an allowlist.
   - Record detected interface in `state/usb_if` (and store VID/PID/driver for status output).
   - Resolve symlinks without depending on udev; BusyBox `readlink -f`/`cd+pwd` must be verified on printer.

2. **Module manifest, not hardcoded modules**
   - Package `modules/<name>.ko` plus `modules.manifest` (name, SHA-256, group/load order).
   - Verify `uname -r` and module hashes before `insmod`.
   - Load base (`mii`, `usbnet`), generic class drivers, then vendor drivers.
   - Log and continue on an individual optional driver failure, but fail clearly on missing/incompatible base modules; do not hide kernel `insmod` errors.

3. **Dynamic DHCP / routing / monitor**
   - Keep `USB_IF` as the single source of truth, resolved from `state/usb_if` or live detection.
   - Use interface-neutral internal state keys (e.g. `usb.ip`, `usb.router`, `udhcpc-usb.pid`) or consistently keep logical `usb0.*` names while passing the real interface everywhere; either way, remove literal `usb0` from `ip`, `udhcpc`, log/process matching, and state resolution.
   - Fix `stop-primary-ethernet.sh` process matching to use `$USB_IF`/pid file, not literal `udhcpc -i usb0`.
   - Monitor should handle re-enumeration under a different name (unplug -> plug), and optionally a second adapter replacing the first.

4. **Hotplug support**
   - Current design only starts Ethernet-primary at boot if an adapter was present when S46 ran. Generic package should load all modules at boot regardless of whether an adapter is plugged in, and have a lightweight watcher (S46 loop or monitor) that starts primary DHCP/routing when a supported USB interface appears later.
   - This is essential for "plug in any supported dongle and it works" behavior without rebooting/re-running helper.

5. **User-facing diagnostics**
   - `status-usb-ethernet.sh` should print: kernel release, loaded modules, USB devices with VID:PID and interface class/subclass/protocol, bound driver per interface, detected Ethernet interface, carrier, DHCP lease, routes, recent relevant dmesg.
   - This doubles as the GitHub bug-report template for unsupported adapters.

---

## 5. Build and release pipeline

To ship modules beyond the current three, the project needs a reproducible build environment:

1. **Get the matching vendor kernel source tree**
   - Known Ingenic package: `ingenic-linux-kernel4.4.94-x2000_v12-v8.0-20220125.tar.bz2` (Baidu share; not redistributed by upstream repo; no public GitHub mirror found in this research).
   - It is an Ingenic X2000 package, not proven identical to Creality's exact firmware kernel; verify `Makefile`, `include/generated/utsrelease.h`, `autoconf.h`, and exported symbols.
   - For a public GitHub project, ask Creality for the exact GPL kernel source/config for K1C firmware (their public K1 repos currently expose Klipper/Annex, not the Linux tree), or document the Ingenic SDK source hash and keep vendor source acquisition user-supplied. Do not publish unverified binaries from an unverified tree.
   - Generate/copy `include/generated/utsrelease.h` = `4.4.94` and matching `autoconf.h`; `CONFIG_MODVERSIONS` is off, so a top-level `Module.symvers` is not required, but module-to-module exports must be built in one pass.

2. **Toolchain**
   - Ingenic MIPS GCC 7.2.0 (`mips-linux-gnu-gcc`, Ingenic Linux-Release5.0.2 build, little-endian MIPS32_R2) matches the modules the vendor/upstream used. Document exact archive/version; do not rely on an arbitrary distro MIPS compiler for published binaries.
   - Use Linux/WSL/Docker build host (Windows host alone has no toolchain).

3. **Kernel config fragment**
   - Start from the recorded `final.config`; enable:
     - `CONFIG_USB_NET_AX8817X=m`, `CONFIG_USB_NET_AX88179_178A=m`, `CONFIG_USB_NET_CDCETHER=m`, `CONFIG_USB_NET_RNDIS_HOST=m`, `CONFIG_USB_RTL8152=m`, `CONFIG_USB_NET_CDC_NCM=m` (core)
     - `CONFIG_USB_NET_SMSC95XX=m`, `CONFIG_USB_NET_SMSC75XX=m`, `CONFIG_USB_NET_DM9601=m`, `CONFIG_USB_NET_SR9700=m`, `CONFIG_USB_NET_SR9800=m`, `CONFIG_USB_NET_MCS7830=m`, `CONFIG_USB_NET_CDC_EEM=m` (long-tail)
     - optional: `CONFIG_USB_LAN78XX=m`, `CONFIG_USB_NET_CH9200=m` (test before claiming)
   - Run `make olddefconfig`/`modules_prepare` only in a dedicated build tree; do not rebuild/replace the running kernel. Recheck `CONFIG_MODVERSIONS` stays off and `CONFIG_MODULE_SIG` stays off.
   - Build all modules selected in one invocation so Kbuild produces local `Module.symvers` and dependency order; for `asix`, build all three constituent objects via `asix.o`.

4. **Verification**
   - `modinfo`/`strings` check: vermagic exactly `4.4.94 SMP preempt mod_unload MIPS32_R2 32BIT`, MIPS little-endian, architecture.
   - Per-module SHA-256, dependency manifest, load-order test on real printer.
   - Check `dmesg` for unresolved symbols/taint; keep Wi-Fi access during every test.
   - Publish source for every shipped `.ko` (GPLv2 obligations), build scripts, exact config fragment, and how to reproduce (or clearly state source/toolchain not bundled and modules are prebuilt from documented vendor source).

5. **Release packaging**
   - Versioned runtime archive + source archive + checksums.
   - Include module manifest, supported-hardware table, known-issues list, uninstall/rollback instructions.
   - Keep the installer's kernel/ABI refusal; add per-kernel module bundles (2023 K1C vs 2025 K1C or other firmware).
   - Tests: static shell tests, manifest/hash checks, no-ID-allowlist grep test, module metadata verification, simulated sysfs interface detection tests.

---

## 6. Test matrix for "broad support"

Minimum qualification set:

| Test dimension | Cases |
|---|---|
| Chipset/class | CDC-NCM (RTL8156, AX88179A), CDC-ECM generic, single-config RNDIS, RTL8152/8153, ASIX AX88179 (vendor config), ASIX AX88772, SMSC95xx, DM9601, SR9700/9800, MCS7830 |
| Adapter presence | plugged at boot; hot-plugged after boot; unplugged/replugged while active; second adapter swapped in |
| Cable/network | link up/down; DHCP lease renewal/expiry; IP change; no Wi-Fi (Ethernet only boot); both connected; Wi-Fi fallback/failback |
| Interface naming | `usb0`, `eth0`, `eth1`, re-enumerated name change |
| Hub/power | direct? (K1C only front port behind shared USB2 hub with camera); powered hub; 2.5G dongles current draw |
| Firmware/kernel | 2023 K1C 4.4.94 (qualified); 2025 K1C revision requires separate check/module ABI; always keep Wi-Fi recovery |
| Diagnostics | status script shows VID:PID, interface class, bound driver, interface, lease, routes |

A useful GitHub approach: publish a "known-good adapters" list with exact VID/PID and firmware/kernel, plus a "request support" template that asks for `status-usb-ethernet.sh` output and `dmesg`. Do not claim untested chipsets as supported.

---

## 7. Recommended phasing

### Phase 1 — Generic runtime (no new modules)
- Replace USB ID allowlists with USB-net-interface discovery.
- Remove all literal `usb0` dependencies from DHCP/routing/monitor/stop/status; support dynamic interface names and replug.
- Manifest-based module loading, hotplug watcher.
- Ship current `cdc_ncm` module; this immediately makes **any CDC-NCM adapter** work, not just the two tested IDs.
- Re-test on the current RTL8156 printer and an ASIX adapter if available.

### Phase 2 — Core module bundle (biggest coverage gain)
- Build and ship `cdc_ether.ko`, `rndis_host.ko`, `r8152.ko`, `ax88179_178a.ko`, `asix.ko`.
- Load generic class drivers before vendor drivers; verify per-chipset binding and config selection.
- This is the milestone that justifies "most USB Ethernet adapters on the market".

### Phase 3 — Long-tail bundle
- Build and ship `smsc95xx`, `smsc75xx`, `dm9601`, `sr9700`, `sr9800`, `mcs7830`, `cdc_eem` (and optional `lan78xx`/`ch9200` after testing).
- Build adapter compatibility list and bug-report diagnostics.

### Phase 4 — Edge cases / optional
- Multi-config RNDIS-first workaround (user-space USB config switching or documented limitation).
- Vendor Realtek RTL8156/57/59 driver for vendor-only configurations (low priority on USB2; firmware-loader limitation).
- Separate bundles for 2025 K1C / other kernels.
- CI container + reproducible build docs for GitHub.

## 8. Key risks / blockers

1. **Vendor kernel source + exact toolchain** is the main blocker; it is not currently in the repo or on the printer, and no public GitHub mirror was found. Without a verified source tree, only the existing three prebuilt modules can be shipped.
2. **Kernel 4.4 driver age**: newer chips (RTL8156 vendor mode, RTL8157/8159, some LAN78xx) are not fully supported by in-tree 4.4 drivers; CDC-NCM fallback is the practical path for many modern adapters.
3. **No firmware loader** (`CONFIG_FW_LOADER` off): any driver that calls `request_firmware()` needs embedding/rebuild work.
4. **No modprobe/udev**: runtime must manage module hashes, order, hotplug, and diagnostics itself.
5. **Shared USB2 front hub with camera**: 2.5G/5G adapters will be limited to USB2 bandwidth; better to optimize compatibility/stability than chase high-speed Realtek drivers.
6. **Licensing**: kernel-derived modules are GPLv2; distribute complete corresponding source, config, and build scripts; preserve third-party notices.
