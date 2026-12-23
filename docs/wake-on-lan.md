# Wake on LAN

The desktop (`fedora`) never powers off: it suspends, and any device on the home
network wakes it with a magic packet over the cable. The Realtek RTL8125 only
listens while suspended; from a real power-off, or after a power cut, the PC
comes back only through the power button.

What the `home` module sets:

- `home/networkmanager/wake-on-lan.conf`: NetworkManager turns on
  wake-on-magic-packet for every wired connection.
- `home/logind/power-key.conf`: the case's power button suspends.
- `home/noctalia/machine.toml`: the session menu offers suspend instead of
  shutdown, and so does the lock screen's power button.

Both `/etc` files are copied by hand; `.dotter/missing.sh` prints the commands.
Powering off on purpose is still `systemctl poweroff`.

## Waking it

Send the packet to the network's broadcast address, not to `192.168.1.250`:
while the PC sleeps, the router may forget which MAC holds that IP.

```bash
wakeonlan -i 192.168.1.255 d8:5e:d3:96:0d:c2
```

The MAC is the card's own (`ip link show enp6s0`). The router reserves
`192.168.1.250` for it (Rede local, LAN, DHCP Binding). Wifi stays off.

`sudo ethtool enp6s0` must show `Wake-on: g`.
