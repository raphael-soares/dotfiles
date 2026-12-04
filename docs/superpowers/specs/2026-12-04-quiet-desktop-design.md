# Quiet desktop

## Why

The Fedora desktop stays on all the time as homelab and gaming PC, in the owner's
bedroom, mostly headless (reached through Sunshine/Moonlight). At idle it was loud
and lit: case fans at the BIOS floor of ~1030 RPM, the CPU fan at ~2000 RPM, the
RX 6600 fan held at 25% by a LACT curve, and the motherboard RGB back on after
every boot. None of that state lives in the repo, so a reinstall brings it back.

## Goals

- At idle the PC is as quiet as its fans allow, and they still speed up under load.
- The motherboard RGB is always off, from boot.
- The owner can watch temperatures and fan speeds in Mission Center.
- All of it survives a reboot and a kernel update, and lives in the repo.

## Non-goals

- RGB the software cannot reach (RAM over i2c, LEDs on the PSU or a case hub).
- Changing the monitor: DP-1 stays at 144 Hz (`highrr`), headless or not.
- BIOS settings.

## Findings this rests on (measured 2026-12-04)

- Super I/O is an ITE IT8689E. The in-kernel `it87` reads it but ignores PWM
  writes. frankcrawford/it87 (out of tree, loaded with `ignore_resource_conflict=1`,
  needs `hwmon-vid`) controls it in manual mode: case fans 1030 to ~650 RPM, CPU
  fan 2000 to ~620 RPM; below PWM 40/255 the RPM floor holds. The chip's own auto
  curve (`pwmN_auto_*`) accepts values but the fans do not follow, so a userspace
  curve is required.
- With LACT detached the RX 6600 firmware stops its fan at idle (0 RPM at 45 to
  51 C) and spins it up on its own.
- `~/.config/OpenRGB/OFF.orp` already exists; nothing loads it at start.

## Approaches

1. **CoolerControl over the out-of-tree driver** (chosen). Standard Linux fan
   daemon with curves on any sensor, reads the GPU too, has a GUI for later
   tweaks. Cost: a COPR and a DKMS module rebuilt per kernel.
2. `fancontrol` from lm_sensors. In Fedora, no COPR, but a terse config tied to
   hwmon numbers that shift between boots, and no GUI.
3. BIOS Smart Fan 6 only. Most reliable, no software, but needs a monitor
   attached and leaves the setup outside the repo. Remains the fallback.

## Design

All system changes follow the repo rule: the deploy never installs, `home/manual.sh`
prints the missing steps.

- **Driver.** `missing.sh` prints the steps to install frankcrawford/it87 through
  DKMS (package `dkms`) when the module is not registered. `need_file` installs
  `home/modules-load/it87.conf` to `/etc/modules-load.d/` and
  `home/modprobe/it87.conf` (`options it87 ignore_resource_conflict=1`) to
  `/etc/modprobe.d/`.
- **CoolerControl.** COPR `codifryed/CoolerControl`, daemon package
  `coolercontrold` only (its web UI is enough), unit enabled. Its config is versioned
  and installed with `need_file`; the daemon writes the config back when it stops,
  so the install is repeated after the stop. liquidctl integration is off so the
  daemon leaves the RGB Fusion controller to OpenRGB. Curve, owner's call as
  proposed: case fans and CPU fan follow CPU package temperature, 16% (PWM 40/255)
  up to 55 C, rising to 100% at 80 C, through a function with a 5 s response delay
  and 3 C deviance so short spikes do not rev the fans. The GPU fan is not managed.
- **GPU.** Versioned `/etc/lact/config.yaml` with `fan_control_enabled: false`,
  keeping `voltage_offset: -75` and `power_cap: 100.0`; `need_file` installs it
  and restarts `lactd`.
- **RGB.** `home/openrgb/OFF.orp` linked to `~/.config/OpenRGB/OFF.orp`;
  `home/hypr/machine.lua` starts `openrgb --startminimized --profile OFF`.
- **Mission Center.** Hide network virtual, VPN, other and wired, and batteries;
  smooth graphs on. Applied through `gsettings` in the flatpak, checked by
  `missing.sh`, not by linking the keyfile (it also stores window size and the
  last page).

## Accepted trade-offs

- Editing LACT or CoolerControl from their GUIs makes `missing.sh` report the
  `/etc` file as drifted, as with every other `need_file` path.
- The DKMS build depends on an external repository.

## Left to the builder

- The exact DKMS install commands and where the source checkout lives.
- CoolerControl config format and device identifiers.
- Which ITE channel maps to which fan (measured: fan1 CPU, fan2 and fan3 case,
  fan4 empty header).
