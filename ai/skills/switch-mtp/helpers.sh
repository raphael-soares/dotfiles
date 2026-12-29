#!/usr/bin/env bash
# Helpers to talk to the Nintendo Switch over the DBI MTP responder, via KIO (KDE).
# Usage: source .omp/skills/switch-mtp/helpers.sh
#
# Every function uses `kioclient`. There is no mount point: the remote path is
# always an mtp:/ URL, and a tool that needs a real file (7z, unzip, md5sum)
# requires downloading first with sdget.

# MTP device name, detected once and cached.
_sd_dev() {
  if [ -z "${SD_DEV:-}" ]; then
    SD_DEV=$(kioclient ls mtp:/ 2>/dev/null | awk 'NF && $0 != "."' | head -n 1)
    export SD_DEV
  fi
  [ -n "$SD_DEV" ] || { echo "MTP: no device. Is DBI running the MTP responder?" >&2; return 1; }
  printf '%s' "$SD_DEV"
}

# Build the URL of a storage. sd_url "1: SD Card" "switch/soh_debug"
sd_url() {
  local dev store="$1" path="${2:-}"
  dev=$(_sd_dev) || return 1
  if [ -n "$path" ]; then printf 'mtp:/%s/%s/%s' "$dev" "$store" "${path#/}"
  else printf 'mtp:/%s/%s' "$dev" "$store"; fi
}

# Shortcut for the SD card storage. sdurl switch/soh_debug
sdurl() { sd_url "1: SD Card" "${1:-}"; }

# Connection and available storages.
sdconn() {
  local dev
  lsusb | awk '/057e:201d/ {print "USB: " $0}'
  dev=$(_sd_dev) || return 1
  echo "MTP: $dev"
  kioclient ls "mtp:/$dev" 2>/dev/null | awk 'NF && $0 != "."'
}

# List a folder on the card. sdls switch/soh_debug
sdls() { kioclient ls "$(sdurl "${1:-}")" 2>&1 | awk 'NF && $0 != "."' | sort; }

# List a folder on any storage. sdls_at "7: Saves" "Installed games"
sdls_at() { kioclient ls "$(sd_url "$1" "${2:-}")" 2>&1 | awk 'NF && $0 != "."' | sort; }

# Recursive tree with limited depth. sdtree switch/soh_debug 2
# Resolves the device once: otherwise each nested call reopens the MTP session.
sdtree() {
  export SD_DEV="${SD_DEV:-$(_sd_dev)}"
  [ -n "$SD_DEV" ] || return 1
  _sdtree "${1:-}" "${2:-2}" 1
}

_sdtree() {
  local base="$1" max="$2" depth="$3" item child
  while IFS= read -r item; do
    [ -n "$item" ] || continue
    child="${base:+$base/}$item"
    printf '%*s%s\n' $(( (depth - 1) * 2 )) '' "$item"
    if [ "$depth" -lt "$max" ] && kioclient ls "$(sdurl "$child")" >/dev/null 2>&1; then
      _sdtree "$child" "$max" $(( depth + 1 ))
    fi
  done < <(sdls "$base")
}

# Size in bytes of a file on the card. sdsize switch/soh_debug/soh.nro
sdsize() { kioclient stat "$(sdurl "$1")" 2>/dev/null | awk '/^SIZE/{print $2}'; }

# Contents of a text file. sdcat config/sys-patch/log.ini
sdcat() { kioclient cat "$(sdurl "$1")" 2>&1; }

# Download from the card. sdget switch/soh_debug/logs/*.log /tmp/
sdget() { kioclient --overwrite copy "$(sdurl "$1")" "${2:-.}" 2>&1; }

# Upload to the card, overwriting. sdput ./switch "" -> card root
sdput() {
  local src="$1" dst="${2:-}"
  [ -e "$src" ] || { echo "does not exist: $src" >&2; return 1; }
  kioclient --overwrite copy "$src" "$(sdurl "$dst")/" 2>&1
}

# Create a folder. sdmkdir switch/myfolder
sdmkdir() { kioclient mkdir "$(sdurl "$1")" 2>&1; }

# DELETES. A folder with contents too, without confirmation. sdrm switch/soh_debug
sdrm() { kioclient remove "$(sdurl "$1")" 2>&1; }

# Install a title. sdinstall game.nsp        (on the card)
#                  sdinstall game.nsp nand   (on internal memory)
sdinstall() {
  local file="$1" target="${2:-sd}" store
  [ -f "$file" ] || { echo "does not exist: $file" >&2; return 1; }
  case "$target" in
    nand) store="6: NAND install" ;;
    *)    store="5: SD Card install" ;;
  esac
  echo "installing $(basename "$file") to $store"
  kioclient copy "$file" "$(sd_url "$store")/" 2>&1
  echo "--- installed titles now:"
  sdtitles
}

# Installed titles, with title id and version.
sdtitles() { kioclient cat "$(sd_url "4: Installed games" InstalledApplications.csv)" 2>&1; }

# Pull homebrew logs and crash reports into a local folder. sdlogs /tmp/switch-logs
sdlogs() {
  local out="${1:-/tmp/switch-logs}" p
  mkdir -p "$out"
  for p in switch/soh_debug/logs switch/2ship/logs atmosphere/logs \
           atmosphere/crash_reports atmosphere/fatal_reports; do
    kioclient ls "$(sdurl "$p")" >/dev/null 2>&1 || continue
    mkdir -p "$out/$(echo "$p" | tr / _)"
    kioclient --overwrite copy "$(sdurl "$p")" "$out/$(echo "$p" | tr / _)/" 2>&1
    echo "pulled: $p"
  done
  find "$out" -type f -printf '%10s  %p\n' | sort -k2
}

# Check that the file on the card is identical to the local one, by md5.
# sdverify ./switch/soh_debug/soh.nro switch/soh_debug/soh.nro
sdverify() {
  local local_f="$1" remote="$2" tmp lsize rsize
  [ -f "$local_f" ] || { echo "does not exist: $local_f" >&2; return 1; }
  lsize=$(stat -c %s "$local_f"); rsize=$(sdsize "$remote")
  if [ "$lsize" != "$rsize" ]; then
    echo "SIZE DIFFERENT: local=$lsize card=${rsize:-missing}"; return 1
  fi
  tmp=$(mktemp -d)
  kioclient --overwrite copy "$(sdurl "$remote")" "$tmp/" >/dev/null 2>&1
  if [ "$(md5sum < "$local_f" | cut -d' ' -f1)" = "$(md5sum < "$tmp/$(basename "$remote")" | cut -d' ' -f1)" ]; then
    echo "SAME ($lsize bytes)"; rm -rf "$tmp"
  else
    echo "MD5 DIFFERENT"; rm -rf "$tmp"; return 1
  fi
}
