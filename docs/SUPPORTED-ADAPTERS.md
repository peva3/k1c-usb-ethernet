# Supported USB Ethernet adapters

## Current release (v0.2.0)

The runtime accepts **any** USB-backed network interface that the kernel binds
to one of the loaded drivers. There is no vendor/product ID allowlist and no
hardcoded interface name. What limits coverage is the set of kernel modules
shipped in `package/modules/`.

v0.2.0 ships these modules (loaded in this order):

| Module | Purpose |
|---|---|
| `mii.ko` | MII helpers used by USB Ethernet drivers |
| `usbnet.ko` | USB network framework |
| `cdc_ncm.ko` | USB CDC-NCM class driver |

That means the following adapters work in v0.2.0:

- **Any adapter that presents CDC-NCM** in its active USB configuration.
- Tested in this project: **Realtek RTL8156 / RTL8156B** (`0bda:8156`,
  bcdDevice 3000) in CDC-NCM mode. This includes common 2.5G USB adapters that
  expose an NCM configuration. (The adapter's config 1 is vendor-specific,
  config 2 is CDC-NCM, config 3 is CDC-ECM; this kernel picks config 2.)
- Tested by the upstream project: **ASIX AX88179** (`0b95:1790`).
- Likely: **ASIX AX88179A** and other modern dongles that expose CDC-NCM.
  Check with `./detect-usb-ethernet.sh --info` after plugging in.

To see what your adapter exposes on a Linux PC or on the printer:

```sh
lsusb -v -d VENDOR:PRODUCT 2>/dev/null | grep -E 'bConfigurationValue|bInterfaceClass|bInterfaceSubClass|bInterfaceProtocol|iConfiguration'
```

Or on the printer after installation:

```sh
cd /usr/data/k1c-usb-ethernet/vendor-native-known-good
./detect-usb-ethernet.sh --info
./status-usb-ethernet.sh
```

`status-usb-ethernet.sh` lists every USB interface on the bus with its
vendor:product ID, interface class, and bound driver. If a chipset is not
bound by `cdc_ncm` (or another loaded module), it will not get a network
interface yet.

## Not yet covered in v0.2.0

Many adapters use one of these instead of CDC-NCM:

| Chipset / mode | Typical adapters | Needed module | Status |
|---|---|---|---|
| CDC-ECM | many modern dongles, some AX88179 configs | `cdc_ether` | planned |
| RNDIS | many cheap adapters, Windows-oriented dongles | `rndis_host` + `cdc_ether` | planned |
| Realtek RTL8152/RTL8153 | common USB 3.0 gigabit dongles | `r8152` (Linux 4.4 version) | planned |
| ASIX AX88179/178A vendor mode | many AX88179 dongles in vendor config | `ax88179_178a` | planned |
| ASIX AX88772/AX88178 | older common USB 2.0 dongles | `asix` | planned |
| SMSC LAN95xx / LAN75xx | built-in hub+Ethernet dongles, some docks | `smsc95xx`, `smsc75xx` | long-tail |
| DM9601 / SR9700 / SR9800 | very cheap 10/100 dongles | corresponding module | long-tail |
| MCS7830 | some older dongles | `mcs7830` | long-tail |
| CDC-EEM | some modems/adapters | `cdc_eem` | long-tail |
| LAN78xx / CH9200 | niche adapters | optional | low priority |
| RTL8156/8157/8159 vendor-only modes | 2.5G adapters that do not expose CDC-NCM | vendor `r8152` driver | special case |
| 2025 K1C/K1SE revision | different board/kernel | unknown | unsupported |

The [multi-chipset scope](SCOPE-multi-chipset.md) has the full driver matrix,
kernel config notes, and build constraints. The runtime side is already
generic, so adding a driver is mainly a matter of building its `.ko` against
the exact K1C `4.4.94` kernel and adding it to `package/modules/` and
`package/modules.manifest`.

## Multi-configuration adapters and RNDIS

Some adapters expose several USB configurations. Linux's configuration picker
normally prefers CDC-NCM or vendor configs when their drivers are not loaded,
and may skip an RNDIS config if the kernel was built without RNDIS support
(this K1C kernel has `CONFIG_USB_NET_RNDIS_HOST` disabled). A device whose only
configuration is RNDIS can still be handled once an `rndis_host` module built
for this kernel is loaded, because `usbnet` can bind to the existing config.
Adapters with multiple modes are best tested in each mode; if a device is not
detected, try a different USB configuration only if the vendor documents a
switch, or report the `lsusb -v` configuration descriptors.

## Reporting compatibility

When opening an issue for an adapter, include:

- output of `uname -r`
- output of `status-usb-ethernet.sh`
- output of `lsusb`
- `lsusb -v -d VENDOR:PRODUCT` configuration/interface descriptors (if
  available; redact serial numbers if you like)
- whether the adapter works on a normal Linux PC and which driver it binds to
  there (`lsusb -t` shows the driver)
- the adapter model and the USB port used (front port vs rear port/hub)
