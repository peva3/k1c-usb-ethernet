# USB Ethernet for Creality K1C and K1SE

Add a USB Ethernet adapter to a Creality K1C or K1SE and use wired Ethernet as
the primary connection, with Wi-Fi kept as an automatic fallback.

This project was written for the 2023-generation K1C and K1SE, which share the
`CR4CU220812S11` mainboard and the Linux `4.4.94` MIPS kernel. It is **not**
for the 2025 K1C/K1SE revision or any printer running a different kernel.

The K1C/K1SE kernel has no built-in USB Ethernet drivers and no automatic
`modprobe`/`udev` loading. This project ships prebuilt kernel modules for the
exact K1C/K1SE kernel, loads them at boot, detects any USB-backed network
interface by sysfs topology (no USB-ID allowlist), runs DHCP, and installs
explicit route metrics:

- USB Ethernet: metric `50` (preferred)
- Wi-Fi: metric `300` (fallback)

If the cable is unplugged or the adapter loses carrier, Wi-Fi is restored
automatically. When the adapter comes back, Ethernet becomes primary again.

## Requirements

- Creality K1C or K1SE (2023 generation, mainboard `CR4CU220812S11`, kernel
  `4.4.94`). Check with `uname -r`; it must print `4.4.94`.
- SSH access to the printer (root).
- A working Wi-Fi connection while installing. Keep Wi-Fi enabled after
  installing; it is the fallback path and the way back in if Ethernet is
  misconfigured.
- A compatible USB Ethernet adapter plugged into the printer's USB port
  (the front port on the K1C is fine). See
  [Supported adapters](docs/SUPPORTED-ADAPTERS.md).
- A Windows, macOS, or Linux computer to download and copy the release.

> **Tested on:** K1C, firmware 1.3.5.22 (kernel `4.4.94`), with a Realtek
> RTL8156 2.5G adapter. K1SE uses the same mainboard and kernel, so the same
> package and instructions apply; K1SE has not been separately tested here.
> Upstream testing also covered the ASIX AX88179.

## Install (step by step)

The primary method assumes you already have SSH access to the printer over
Wi-Fi. You log in to the printer and download the release directly there, so
you do not need to download anything or use `scp` on your computer.

The examples use `PRINTER_IP` for the printer's current Wi-Fi IP address
(for example `192.168.1.50`). Replace it with your printer's IP.

### 1. Log in to the printer over Wi-Fi

From your computer's terminal (PowerShell, macOS Terminal, or Linux shell):

```sh
ssh root@PRINTER_IP
```

Enter the printer's root password when prompted. All remaining commands in
this section run on the printer.

### 2. Download the runtime package on the printer

```sh
cd /tmp
rm -f k1c-usb-ethernet-v0.2.0-runtime.tar.gz
python3 -c "import urllib.request; urllib.request.urlretrieve('https://github.com/peva3/k1c-usb-ethernet/releases/download/v0.2.0/k1c-usb-ethernet-v0.2.0-runtime.tar.gz', '/tmp/k1c-usb-ethernet-v0.2.0-runtime.tar.gz')"
ls -l k1c-usb-ethernet-v0.2.0-runtime.tar.gz
```

The stock K1C/K1SE firmware includes `python3` with HTTPS support, which
downloads directly from GitHub. The built-in `wget` is an older BusyBox build
that cannot complete GitHub's TLS handshake, so use the `python3` command
above rather than `wget`.

Optionally verify the download:

```sh
sha256sum k1c-usb-ethernet-v0.2.0-runtime.tar.gz
```

Expected SHA-256:

```text
06dd3fb94abaf2b88a80ac44dcade193545467d7a1f7ebe6571b99940b5ca66b
```

### 3. Unpack and install

```sh
cd /tmp
rm -rf k1c-usb-ethernet-v0.2.0
tar -xzf k1c-usb-ethernet-v0.2.0-runtime.tar.gz
cd k1c-usb-ethernet-v0.2.0
sh install.sh --enable-boot
```

What this does:

- verifies the package and kernel-module checksums;
- copies the runtime to `/usr/data/k1c-usb-ethernet/vendor-native-known-good`;
- installs the boot hook `/etc/init.d/S46usb_ethernet_primary`;
- does **not** reboot or interrupt the printer by itself.

The install script refuses to overwrite an existing installation. If you are
upgrading from an older package, uninstall the old one first:

```sh
/usr/data/k1c-usb-ethernet/vendor-native-known-good/uninstall-usb-ethernet.sh --yes
```

Then run `sh install.sh --enable-boot` again.

### 4. Start it

Either reboot the printer:

```sh
reboot
```

or start it immediately without rebooting:

```sh
/etc/init.d/S46usb_ethernet_primary start
```

At boot, the boot hook starts `primary-watch.sh` in the background. The watcher
loads the modules, waits for a USB Ethernet interface with link carrier, runs
DHCP, and starts Ethernet-primary routing. It keeps running so hot-plugging an
adapter also works.

Wait about 15-30 seconds after starting, then reconnect over SSH using the
printer's existing Wi-Fi IP (it still works).

### 5. Verify

```sh
cd /usr/data/k1c-usb-ethernet/vendor-native-known-good
./status-usb-ethernet.sh
./ethernet-failover-status.sh
```

A working setup shows:

- the modules `mii`, `usbnet`, and `cdc_ncm` loaded;
- a detected USB Ethernet interface (usually `usb0`), its USB ID and driver;
- an IPv4 address on that interface from your router's DHCP;
- `default via <router> dev <usb-iface> metric 50`;
- `default via <router> dev wlan0 metric 300`.

The printer may receive a **different IP address** on Ethernet than it had on
Wi-Fi. Check the `ip=` line in `ethernet-failover-status.sh`, your router's
client list, or the printer screen. The old Wi-Fi IP normally continues to
work too, and both addresses reach the same printer.

Open the new address in your browser for the Creality web UI, or use it for
Fluidd/Mainsail/Moonraker just like the Wi-Fi address.

That is it. You can now unplug/plug the USB Ethernet cable or adapter and the
watcher will switch between Ethernet-primary and Wi-Fi fallback automatically.

### Alternative: copy the package from your computer

Use this only if the printer cannot download from GitHub (for example, no
internet access or a restricted network). Download
`k1c-usb-ethernet-v0.2.0-runtime.tar.gz` from the
[latest release](https://github.com/peva3/k1c-usb-ethernet/releases/latest) on
your computer, then copy it to the printer:

```sh
scp k1c-usb-ethernet-v0.2.0-runtime.tar.gz root@PRINTER_IP:/tmp/
```

Then log in to the printer (`ssh root@PRINTER_IP`) and continue from step 3
("Unpack and install") above.

## Supported adapters

The runtime is chipset-agnostic: it detects any network interface that is
backed by a USB device and is bound by a loaded driver. **In v0.2.0 the shipped
driver set covers USB adapters that expose CDC-NCM**, including adapters that
also offer other modes as long as their active configuration is CDC-NCM.

- Tested: Realtek RTL8156 / RTL8156B (`0bda:8156`, CDC-NCM)
- Tested by upstream: ASIX AX88179 (`0b95:1790`, CDC-NCM)
- Expected: other CDC-NCM adapters, e.g. AX88179A in CDC-NCM mode and modern
  dongles that expose CDC-NCM

Many common adapters use CDC-ECM, RNDIS, or vendor drivers (Realtek RTL8152/53,
ASIX AX88772, SMSC, DM9601, etc.) and are **not yet covered** by the shipped
modules. The runtime script side is ready for them; the driver modules still
need to be built and added. See
[Supported adapters](docs/SUPPORTED-ADAPTERS.md) and the
[multi-chipset roadmap](docs/SCOPE-multi-chipset.md).

Check what your adapter offers on the printer:

```sh
lsusb
cat /sys/class/net/*/device/uevent 2>/dev/null
```

or simply run `./status-usb-ethernet.sh` after plugging it in; it lists every
USB network interface and driver the kernel was able to bind.

## Troubleshooting

Quick checks:

```sh
cd /usr/data/k1c-usb-ethernet/vendor-native-known-good
./status-usb-ethernet.sh
./ethernet-failover-status.sh
./detect-usb-ethernet.sh --info
tail -n 80 primary-ethernet.log
tail -n 80 usb-ethernet.log
```

- **No USB interface detected:** the adapter's chipset may need a driver that
  is not shipped yet, or the port/hub may not have enumerated it. Check
  `lsusb` and `dmesg | tail -n 50`.
- **Interface exists but no IP:** check the cable/link (`cat
  /sys/class/net/<iface>/carrier` should be `1`) and the router DHCP lease.
- **Web UI/Moonraker not reachable on the new IP:** verify the IP in
  `ethernet-failover-status.sh`; keep using the Wi-Fi IP while debugging.
- **Need to get back to Wi-Fi only:**
  ```sh
  ./stop-primary-ethernet.sh
  ```
  This stops the watcher, monitor, DHCP client, and modules and restores the
  Wi-Fi default route.

More detail and log locations are in [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).

## Uninstall

```sh
cd /usr/data/k1c-usb-ethernet/vendor-native-known-good
./uninstall-usb-ethernet.sh --yes
```

This stops Ethernet-primary mode, restores Wi-Fi routing, removes
`/etc/init.d/S46usb_ethernet_primary`, and deletes the runtime directory. It
does not change Wi-Fi or printer settings.

If you only want to disable startup but keep the files for later:

```sh
./disable-primary-ethernet-boot.sh
```

## How it works

- `S46usb_ethernet_primary` launches `primary-watch.sh`.
- `primary-watch.sh` loads all modules listed in `modules.manifest` after
  verifying their SHA-256 hashes, then watches for a USB Ethernet interface
  with carrier.
- `start-primary-ethernet.sh` detects the interface, obtains a DHCP lease, and
  starts `usb-route-monitor.sh`.
- `usb-route-monitor.sh` reconciles routes and DHCP every few seconds:
  Ethernet gets metric 50, Wi-Fi gets metric 300; if USB carrier disappears,
  Wi-Fi is restored as the default route; when USB returns, Ethernet becomes
  primary again.
- `detect-usb-ethernet.sh` identifies USB network interfaces from sysfs
  topology rather than hardcoded USB vendor/product IDs or interface names.

Interface naming is intentionally not hardcoded: the first USB-backed network
interface (preferring one with carrier) is used.

## Limitations and notes

- Only the 2023 K1C/K1SE `4.4.94` kernel ABI is supported. Do not install on
  other models or firmware kernels.
- The K1C front USB port shares a USB 2.0 hub with the camera; throughput is
  limited by USB 2.0 (hundreds of Mbit/s), not the adapter's marketing speed.
- Policy routing (`ip rule`) is not available on this kernel; the project uses
  DHCP plus route metrics. With both interfaces on the same subnet, both
  connected routes remain, which is normally fine for a single flat home LAN.
- The `cdc_ncm` module logs link-speed messages periodically by default. This is
  harmless but can make `dmesg` noisy.
- Keep a working Wi-Fi connection. It is the fallback path and the safest way
  to retain SSH access while testing a new adapter.
- Some firmware updates, factory resets, or reinstallations of the Creality
  Helper Script can remove `/etc/init.d` files or reset `moonraker.conf`. If
  you use Helper Script, re-run or check this project's installation after
  major updates; see [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md).
- A full factory reset wipes `/etc/init.d` custom hooks and `/usr/data`; it
  cannot be made persistent by this project. Reinstall afterwards.

## Repository layout

```text
README.md                  this guide
install.sh                 installer
package/                   runtime scripts and prebuilt kernel modules
source/                    kernel module sources and upstream build records
docs/                      adapter support, troubleshooting, roadmap, build notes
tests/                     shell/integrity/regression checks
```

## Development and tests

From a POSIX shell (Linux, macOS, WSL, or Git Bash):

```sh
sh tests/run-tests.sh
```

The tests check shell syntax, package checksums, module manifest integrity, and
that the runtime contains no hardcoded adapter IDs or `usb0` assumptions.

The runtime scripts target BusyBox `sh`/`ash` as found on the printer. Keep
changes to this kernel's Linux `4.4.94` userspace in mind; see
[docs/BUILDING.md](docs/BUILDING.md) for driver-module work.

## Credits and license

- Runtime scripts and docs in this repository: MIT License, adapted from
  [Zaknin/Creality-K1C-ethernet-driver](https://github.com/Zaknin/Creality-K1C-ethernet-driver)
  v1.0.5. The generic detection, hotplug watcher, manifest loader, and script
  rewrites in v0.2.0 are by this project's authors.
- Kernel modules and kernel-derived sources (`mii`, `usbnet`, `cdc_ncm`):
  GPLv2 (with `cdc_ncm.c` dual BSD/GPL as stated in its header). See
  [COPYING](COPYING), [LICENSE.md](LICENSE.md), and
  [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).

This is an independent community project, not affiliated with or endorsed by
Creality.
