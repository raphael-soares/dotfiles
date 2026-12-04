# shellcheck shell=bash  # sourced by .dotter/missing.sh
need_packages
# Without an authorized key sshd would take passwords on any network the laptop joins.
if [[ -s $HOME/.ssh/authorized_keys ]]; then
  need_file sshd/50-key-only.conf /etc/ssh/sshd_config.d/50-key-only.conf "sudo systemctl reload sshd"
  need_enabled sshd avahi-daemon
else
  note "add ~/.ssh/keys/personal.pub to ~/.ssh/authorized_keys, then run this again"
  need_enabled avahi-daemon
fi
need_firewall --add-service=ssh --add-service=mdns
# The machines reach each other as `fedora` and `arch` through MagicDNS, not mDNS:
# Avahi renames itself on any echo of its own name and never takes it back.
need_enabled tailscaled
if have tailscale && ! tailscale status >/dev/null 2>&1; then
  step "sudo tailscale up --operator=$USER"
  note "in the Tailscale admin console, disable key expiry for this machine"
fi
if have firewall-cmd && [[ $(firewall-cmd --get-zone-of-interface=tailscale0 2>/dev/null) != trusted ]]; then
  step "sudo firewall-cmd --permanent --zone=trusted --add-interface=tailscale0 && sudo firewall-cmd --reload"
fi
