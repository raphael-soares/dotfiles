# `arch` and `fedora` find each other through Tailscale

## Why

SSH, herdr, `remote.lua` and Moonlight reached the other machine as
`<peer>.local` (mDNS). Avahi renames itself to `<name>-N` whenever it hears
an answer for its own name, even its own echo, and never takes the name back
until restarted. `fedora` became `fedora-2` when its cable and Wi-Fi briefly
shared the network at boot; `arch` renamed itself 131 times in one boot on
Wi-Fi alone. Every rename broke SSH and the stream until someone restarted
Avahi by hand.

## Goals

- A fixed name for each machine (`fedora`, `arch`) that does not depend on
  mDNS, which interface is up, or which network `arch` is on.
- Same names in SSH, herdr, `remote.lua` and Moonlight.

## Non-goals

- Waking `fedora` over Tailscale: Wake on LAN stays on the home network.
- `docs/wake-on-lan.md` for the cable: redone when `fedora` moves to it.
- Tailscale SSH: OpenSSH with the `personal` key stays.

## Approaches

| Approach | Trade-off | Choice |
|---|---|---|
| A. Tailscale on both, MagicDNS names | Stable name at home and away, direct LAN path at home; one account and one more daemon | **picked by the owner** |
| B. Harden mDNS (Avahi on home interfaces only, a watcher restoring the name) | No new service, but home only and patches the symptom | no |
| C. DHCP reservations and IPs | No daemon, but home only and manual router setup | no |

## Design

- `sshd` module, which already owns "reach the other machine": `tailscale`
  joins both package lists (Arch `extra`, Fedora `updates`). `manual.sh`
  asks to enable `tailscaled`, to run `sudo tailscale up --operator=$USER`
  until `tailscale status` works, and, with firewalld, to put `tailscale0` in
  the `trusted` zone. It notes once that key expiry must be disabled for both
  machines in the admin console, or the link drops every 180 days.
- `hyprland/hypr/remote.lua`: `HOST = peer`, resolved by MagicDNS.
- `secrets/ssh` is not in this repo yet: `~/.ssh/config.d/personal.conf`
  drops `HostName *.local` for `fedora` and `arch` on each machine by hand.
- Moonlight: the saved host's manual address becomes the peer name. Pairing
  is by certificate, so no new pairing is expected.
- `docs/remote-desktop.md` replaces the `.local` and `nsswitch` steps.

My calls: Avahi stays installed and enabled (printers and other discovery),
nothing between the machines depends on it any more. The cable on `fedora`
needs no change here: Tailscale does not care which interface carries it.
