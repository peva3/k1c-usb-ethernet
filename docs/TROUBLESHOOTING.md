# Troubleshooting

All commands below assume the package is installed at the default path:

```sh
cd /usr/data/k1c-usb-ethernet/vendor-native-known-good
```

Keep the Wi-Fi connection working while debugging. It is the fallback route
and the address you can always SSH to.

## First diagnostic commands

```sh
./status-usb-ethernet.sh
./ethernet-failover-status.sh
./detect-usb-ethernet.sh --all
./detect-usb-ethernet.sh --info
lsusb
dmesg | tail -n 60
```

Logs (in the package directory):

- `primary-ethernet.log` - watcher, DHCP, routing, and monitor messages
- `primary-ethernet-boot.log` - S46 boot hook / watcher launch
- `usb-ethernet.log` - module loading and interface detection
- `state/` - current USB interface, gateway, routes, DHCP state

## "No USB Ethernet interface detected"

1. Check the adapter is visible on USB: `lsusb` should list it, and `dmesg |
   tail` should show it enumerating. If it is not in `lsusb`, try another port
   (front port on K1C is fine), remove other USB devices/hubs, or reconnect it.
2. Check whether a driver bound. `status-usb-ethernet.sh` prints every USB
   interface with its class and bound driver. If the adapter's row shows no
   driver, its chipset is probably not covered by the modules in v0.2.0 (see
   `docs/SUPPORTED-ADAPTERS.md`).
3. Force a fresh module load:
   ```sh
   ./stop-primary-ethernet.sh
   ./start-usb-ethernet.sh --load-only
   ./detect-usb-ethernet.sh --info
   ```
   If `insmod` fails, module loading failed. Check `usb-ethernet.log` for a
   "kernel mismatch" or "hash mismatch" error.

## "Interface exists but no IP address"

- Check link carrier:
  ```sh
  iface="$(./detect-usb-ethernet.sh)"
  echo "$iface"
  cat "/sys/class/net/$iface/carrier"   # should print 1
  cat "/sys/class/net/$iface/operstate"
  ```
  If carrier is 0, check the Ethernet cable and the router/switch port.
- Bring the link up and request DHCP manually:
  ```sh
  ip link set dev "$iface" up
  sleep 3
  ip -4 addr show dev "$iface"
  ```
- The router's DHCP pool must have a free lease. A MAC reservation for the
  adapter is recommended so its IP stays stable.
- DHCP failures are retried by `usb-route-monitor.sh` every few seconds. Look
  for `DHCP` or `leasefail` lines in `primary-ethernet.log`.

## "I see an IP but the web UI / Moonraker does not answer there"

- Verify the displayed IP is on the USB interface, not Wi-Fi:
  ```sh
  ip -4 addr show dev "$(./detect-usb-ethernet.sh)"
  ./ethernet-failover-status.sh
  ```
- Remember the printer may have a **different** IP on Ethernet than on Wi-Fi.
  Both should be reachable; use the Ethernet IP for the new wired connection.
- Test from your computer:
  ```sh
  ping PRINTER_ETHERNET_IP
  curl http://PRINTER_ETHERNET_IP/
  ```
- Moonraker/Fluidd/Mainsail listen on the same ports/interface locally; the
  printer's nginx proxies them. If Wi-Fi works but Ethernet does not, verify
  routes on the printer:
  ```sh
  ip route
  ip route get 1.1.1.1
  ```
  The USB interface should have a `default` route with metric 50 and Wi-Fi
  with metric 300.

## Failover behavior

- Unplugging the cable/adapter should make `usb-route-monitor.sh` remove USB
  defaults/connected routes and restore a Wi-Fi default route. When the cable
  is reconnected, the watcher re-runs DHCP and re-adds Ethernet metric 50.
- If failover does not happen, check whether the monitor is running:
  ```sh
  cat state/usb-monitor.pid
  ps | grep -E 'primary-watch|usb-route-monitor|udhcpc'
  tail -n 80 primary-ethernet.log
  ```
- Quick test without touching the cable (keep a Wi-Fi SSH session open):
  ```sh
  iface="$(./detect-usb-ethernet.sh)"
  ip link set dev "$iface" down
  sleep 8
  ./ethernet-failover-status.sh
  ip link set dev "$iface" up
  sleep 12
  ./ethernet-failover-status.sh
  ```

## Start / stop / reset

```sh
# stop everything and restore Wi-Fi primary
./stop-primary-ethernet.sh

# start now (watcher + auto hotplug)
/etc/init.d/S46usb_ethernet_primary start
# or foreground primary start once:
./start-primary-ethernet.sh

# temporarily disable boot start (keeps the files)
./disable-primary-ethernet-boot.sh

# restore boot start after disable
./enable-primary-ethernet-boot.sh
```

`enable-primary-ethernet-boot.sh` installs `/etc/init.d/S46usb_ethernet_primary`
from the package and starts the watcher. It does not overwrite an existing boot
hook.

## Firmware updates, Helper Script, and resets

- This project lives in two places on the printer:
  `/usr/data/k1c-usb-ethernet/vendor-native-known-good` (runtime and logs) and
  `/etc/init.d/S46usb_ethernet_primary` (boot hook, which is on the overlay).
- Normal reboots preserve both.
- Some Creality firmware updates, or re-running Helper Script/Moonraker
  reinstallations, can remove or reset init scripts and configs on the overlay.
  After a firmware update:
  1. verify the kernel is still `4.4.94` (`uname -r`) - if it changed, do not
     load these modules;
  2. check whether `/etc/init.d/S46usb_ethernet_primary` exists; if not,
     reinstall the package (uninstall old runtime first if it still exists);
  3. if using the helper-script camera/custom setup, check its startup hooks
     too.
- A full factory reset erases the overlay and `/usr/data`; reinstall after a
  reset.

## Adapter not working / requesting support

See [SUPPORTED-ADAPTERS.md](SUPPORTED-ADAPTERS.md) for the list of chipsets
currently covered and what to include in an issue. The short version: run
`status-usb-ethernet.sh`, `lsusb`, and `dmesg | tail -n 60`, and include the
adapter model and USB ID.
