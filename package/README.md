# Runtime package (v0.2.0)

This directory is the installed runtime payload for K1C/K1SE USB Ethernet
v0.2.0. It contains the prebuilt kernel modules and generic runtime scripts
to install, start, stop, inspect, disable, and uninstall them.

## Supported target

- 2023-generation Creality K1C and K1SE (same `CR4CU220812S11` mainboard and
  Linux `4.4.94` kernel; K1C tested in this project)
- Kernel: `4.4.94`
- Module ABI/vermagic: `4.4.94 SMP preempt mod_unload MIPS32_R2 32BIT`
- Adapter detection: any USB-backed network interface bound by a loaded
  driver (no vendor/product allowlist, no hardcoded interface name)
- Tested adapters: Realtek RTL8156 `0bda:8156` (CDC-NCM) and upstream ASIX
  AX88179 `0b95:1790` (CDC-NCM)

The 2025 K1C/K1SE revision has not been tested and is not supported. See
the repository `docs/SUPPORTED-ADAPTERS.md` for adapter coverage and the
roadmap for additional chipset drivers.

## Included modules

```text
modules/mii.ko
modules/usbnet.ko
modules/cdc_ncm.ko
```

`modules.manifest` is the load order used by `start-usb-ethernet.sh`; each
module's SHA-256 is verified before `insmod`. Verify manually with:

```sh
sha256sum -c module-hashes.sha256
sha256sum -c SHA256SUMS
```

## Main commands

Start Ethernet-primary mode after installation:

```sh
/usr/data/k1c-usb-ethernet/vendor-native-known-good/start-primary-ethernet.sh
```

Check status:

```sh
/usr/data/k1c-usb-ethernet/vendor-native-known-good/status-usb-ethernet.sh
/usr/data/k1c-usb-ethernet/vendor-native-known-good/ethernet-failover-status.sh
```

Stop Ethernet-primary mode (restores Wi-Fi route, unloads modules):

```sh
/usr/data/k1c-usb-ethernet/vendor-native-known-good/stop-primary-ethernet.sh
```

Disable boot integration (keeps files):

```sh
/usr/data/k1c-usb-ethernet/vendor-native-known-good/disable-primary-ethernet-boot.sh
```

Re-enable boot integration:

```sh
/usr/data/k1c-usb-ethernet/vendor-native-known-good/enable-primary-ethernet-boot.sh
```

Uninstall:

```sh
/usr/data/k1c-usb-ethernet/vendor-native-known-good/uninstall-usb-ethernet.sh --yes
```

Keep Wi-Fi enabled until Ethernet and the fallback path are verified.
