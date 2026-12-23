# shellcheck shell=bash  # sourced by .dotter/missing.sh
need_packages
need_cmd starship mise ghostty direnv
# vault and secrets read `rbw list --raw` (rbw 1.14+); Fedora 44 ships 1.13, where a
# put without it adds a second item instead of replacing the first.
if ! { have rbw && rbw list --help 2>/dev/null | grep -e --raw >/dev/null; }; then
  step "cargo install --locked rbw --root ~/.local"
  if rpm -q rbw >/dev/null 2>&1; then step "sudo dnf remove rbw"; fi
fi
[[ -f ${XDG_STATE_HOME:-$HOME/.local/state}/secrets/personal.env ]] ||
  step "rbw unlock && secrets pull"
herdr_setup=$HOME/Code/Personal/herdr-setup
[[ -d $herdr_setup ]] ||
  step "git clone https://github.com/raphael-soares/herdr-setup ~/Code/Personal/herdr-setup && ~/Code/Personal/herdr-setup/install.sh"
