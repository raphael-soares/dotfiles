# shellcheck shell=bash  # sourced by .dotter/missing.sh
need_copr codifryed/CoolerControl
need_packages
need_flatpaks
# Fedora's own file: rpm leaves a stray copy in place, and the Arch one denies every login.
need_file home/greetd/pam /etc/pam.d/greetd
# The monitor shows the laptop most of the time and then stops answering on DP-1,
# leaving the session without a screen and Sunshine with nothing to stream. The kernel
# replays the LG's own EDID there (amdgpu loads from the initramfs, hence dracut).
# shellcheck disable=SC2154  # lines is missing.sh's list of printed steps
before=${#lines[@]}
need_file home/edid/lg-ultragear.bin /usr/lib/firmware/edid/lg-ultragear.bin
need_file home/dracut/edid.conf /etc/dracut.conf.d/edid.conf
((${#lines[@]} == before)) || step "sudo dracut -f --regenerate-all"
if ! grep -q 'drm.edid_firmware=DP-1' "$CMDLINE"; then
  step 'sudo grubby --update-kernel=ALL --args="drm.edid_firmware=DP-1:edid/lg-ultragear.bin video=DP-1:e"'
  note "reboot for the DP-1 EDID override"
fi
if have tuned-adm && [[ $(tuned-adm active 2>/dev/null) != *throughput-performance ]]; then
  step "sudo tuned-adm profile throughput-performance"
fi
need_file home/networkmanager/wake-on-lan.conf /etc/NetworkManager/conf.d/wake-on-lan.conf "sudo systemctl restart NetworkManager"
# The swap grows at the next boot; restarting it now would pull gigabytes back into RAM.
need_file home/zram/zram-generator.conf /etc/systemd/zram-generator.conf "sudo systemctl daemon-reload"
need_file home/logind/power-key.conf /etc/systemd/logind.conf.d/power-key.conf "sudo systemctl kill -s HUP systemd-logind"
# Off LACT the RX 6600 firmware stops its fan at idle; LACT only undervolts.
need_file home/lact/config.yaml /etc/lact/config.yaml "sudo systemctl restart lactd"
# The in-kernel it87 reads the IT8689E but ignores PWM writes, so the fans need this fork.
need_file home/modprobe/it87.conf /etc/modprobe.d/it87.conf
need_file home/modules-load/it87.conf /etc/modules-load.d/it87.conf
if [[ -z $(dkms status it87 2>/dev/null) ]]; then
  step "{ [[ -d ~/.local/src/it87 ]] || git clone https://github.com/frankcrawford/it87 ~/.local/src/it87; } && cd ~/.local/src/it87 && sudo ./dkms-install.sh"
fi
# liquidctl stays off: it would grab the RGB Fusion controller OpenRGB keeps dark.
# The daemon writes its config back on stop, so the copy is repeated after it stops.
need_file home/coolercontrol/config.toml /etc/coolercontrol/config.toml \
  "sudo systemctl stop coolercontrold && sudo install -Dm644 $REPO_SHOWN/home/coolercontrol/config.toml /etc/coolercontrol/config.toml && sudo systemctl start coolercontrold"
need_enabled coolercontrold
if flatpak info io.missioncenter.MissionCenter >/dev/null 2>&1; then
  mc="flatpak run --command=gsettings io.missioncenter.MissionCenter"
  mc_now=$($mc list-recursively io.missioncenter.MissionCenter 2>/dev/null)
  for kv in performance-show-network-virtual=false performance-show-network-vpn=false \
    performance-show-network-other=false performance-show-network-wireless=false \
    performance-show-batteries=false performance-smooth-graphs=true; do
    grep -qx "io.missioncenter.MissionCenter ${kv%=*} ${kv#*=}" <<<"$mc_now" ||
      step "$mc set io.missioncenter.MissionCenter ${kv%=*} ${kv#*=}"
  done
fi
