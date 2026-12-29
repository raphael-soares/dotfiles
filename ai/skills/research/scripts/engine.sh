#!/usr/bin/env bash
# Runs the pinned last30days engine with nothing persisted outside <scratch>.
# Usage: engine.sh <scratch> <topic> [quick|standard|deep] < plan.json
#        engine.sh --diagnose <scratch>
set -uo pipefail

tag=v5.1.2
dir=${XDG_DATA_HOME:-$HOME/.local/share}/last30days
script=$dir/skills/last30days/scripts/last30days.py

install() {
  if [[ -f $script && $(git -C "$dir" describe --tags 2>/dev/null) == "$tag" ]]; then
    return 0
  fi
  rm -rf "$dir"
  if ! git -c advice.detachedHead=false clone -q --depth 1 --branch "$tag" \
    https://github.com/mvanhorn/last30days-skill.git "$dir" 2>/dev/null; then
    echo "engine.sh: could not install last30days $tag into $dir" >&2
    exit 3
  fi
}

if [[ ${1:-} == --diagnose ]]; then
  scratch=${2:?scratch dir required}
  install
  mkdir -p "$scratch/l30"
  LAST30DAYS_CONFIG_DIR=$scratch/l30 python3 "$script" --diagnose --no-browser-cookies \
    | python3 -c 'import json,sys; print("\n".join(json.load(sys.stdin)["available_sources"]))'
  exit
fi

scratch=${1:?scratch dir required}
topic=${2:?topic required}
depth=()
case ${3:-standard} in
  quick) depth=(--quick) ;;
  deep) depth=(--deep) ;;
esac

install
mkdir -p "$scratch/l30"
LAST30DAYS_CONFIG_DIR=$scratch/l30 exec python3 "$script" "$topic" "${depth[@]}" \
  --research-only --no-browser-cookies --no-research-persistence --emit=compact --plan -
