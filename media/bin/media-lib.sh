# shellcheck shell=bash disable=SC2034
# Sourced by the media scripts, which read the variables set here. MEDIA_ENV and MEDIA_STATE
# point elsewhere in tests.

ENV_FILE=${MEDIA_ENV:-$HOME/.config/media/media.env}
STATE=${MEDIA_STATE:-$HOME/.local/share/media}
QBT=http://127.0.0.1:8080/api/v2
QBT_COOKIE=${XDG_RUNTIME_DIR:-/tmp}/media-seedfast.cookie
SEEDFAST_APP=io.github.raphael_soares.seedfast
JF_PLUGINS=("Intro Skipper" "Jellyfin Enhanced" "File Transformation" "Plugin Pages")
JF_ENHANCED=f69e946a4b3c4e9a8f0a8d7c1b2c4d9b
JF=http://127.0.0.1:8096

env_get() { sed -n "s/^$1=//p" "$ENV_FILE"; }

# compose <args>: docker compose on the media stack, with the ids and the media.env values compose.yaml
# hands to each service (a subshell, so the secrets do not leak into the script's environment).
compose() (
  local line
  if [[ -r $ENV_FILE ]]; then
    while IFS= read -r line || [[ -n $line ]]; do
      if [[ $line =~ ^[A-Z][A-Z0-9_]*= ]]; then export "${line%%=*}=${line#*=}"; fi
    done <"$ENV_FILE"
  fi
  MEDIA_UID=$(id -u) MEDIA_GID=$(id -g) MEDIA_RENDER_GID=$(getent group render | cut -d: -f3) \
    MEDIA_VIDEO_GID=$(getent group video | cut -d: -f3) \
    docker compose -f "$HOME/.config/media/compose.yaml" "$@"
)

running() { [[ $(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null) == true ]]; }

LOG=${MEDIA_LOG:-${XDG_STATE_HOME:-$HOME/.local/state}/media/media.log}

# log <message>: one line in the journal and, with time and script name, in LOG, which keeps
# about its last 5000 lines.
log() {
  local who=${0##*/}
  echo "$who: $*" >&2
  mkdir -p "${LOG%/*}"
  printf '%s %s: %s\n' "$(date '+%F %T')" "$who" "$*" >>"$LOG"
  (($(stat -c %s "$LOG") < 1048576)) || { tail -n 5000 "$LOG" >"$LOG.tmp" && mv "$LOG.tmp" "$LOG"; }
}

# notify <message>: log, plus a desktop notification when a session bus is reachable.
notify() {
  log "$*"
  [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] && command -v notify-send >/dev/null || return 0
  notify-send -a Media "$*" || true
}

# api <app> <method> <path> [curl args...]: path is relative to the app's API root.
api() {
  local app=$1 method=$2 path=$3 url auth
  shift 3
  case $app in
    radarr) url=http://127.0.0.1:7878/api/v3 auth="X-Api-Key: $(env_get RADARR__AUTH__APIKEY)" ;;
    sonarr) url=http://127.0.0.1:8990/api/v3 auth="X-Api-Key: $(env_get SONARR__AUTH__APIKEY)" ;;
    prowlarr) url=http://127.0.0.1:9696/api/v1 auth="X-Api-Key: $(env_get PROWLARR__AUTH__APIKEY)" ;;
    bazarr) url=http://127.0.0.1:6767/api auth="X-API-KEY: $(env_get BAZARR_API_KEY)" ;;
    jellyfin) url=$JF auth="Authorization: MediaBrowser Token=\"$(env_get JELLYFIN_TOKEN)\"" ;;
    *) echo "api: unknown app $app" >&2; return 2 ;;
  esac
  curl -fsS -X "$method" -H "$auth" -H "Content-Type: ${API_TYPE:-application/json}" "$@" "$url$path"
}

seedfast() { flatpak run --command=seedfast "$SEEDFAST_APP" "$@"; }

# seedfast serves qBittorrent's API paths and wants a session even from localhost.
qbt_login() {
  [[ $(umask 077 && curl -fsS -c "$QBT_COOKIE" --data-urlencode username=media \
    --data-urlencode "password=$(env_get SEEDFAST_API_PASSWORD)" "$QBT/auth/login" 2>/dev/null) == Ok. ]]
}

# qbt <path> [curl args...]: signs in on first use. A failed call is repeated once, after a new
# login when the app no longer knows the session (403).
qbt() {
  local path=$1
  shift
  [[ -s $QBT_COOKIE ]] || qbt_login || return
  curl -fsS -b "$QBT_COOKIE" "$@" "$QBT$path" 2>/dev/null && return
  [[ $(curl -s -o /dev/null -w '%{http_code}' -b "$QBT_COOKIE" "$QBT/app/version") != 403 ]] || qbt_login || return
  curl -fsS -b "$QBT_COOKIE" "$@" "$QBT$path"
}

# Repo JSON keeps paths as ~/...; this expands them for the running user.
expand_home() { jq --arg h "$HOME" 'walk(if type == "string" and startswith("~/") then $h + .[1:] else . end)' "$@"; }

# linked <dir> <file>...: succeeds when a library hardlink still points at one of the torrent's files.
linked() {
  local dir=$1 f
  shift
  for f in "$@"; do
    [[ -e $dir/$f && $(stat -c %h "$dir/$f") -gt 1 ]] && return 0
  done
  return 1
}

torrent_linked() {
  local files
  mapfile -t files < <(qbt "/torrents/files?hash=$1" | jq -r '.[].name')
  linked "$(qbt "/torrents/properties?hash=$1" | jq -r .save_path)" "${files[@]}"
}

# Prints one line per problem the services report about themselves; nothing when all is well.
health() {
  local app
  for app in radarr sonarr prowlarr; do
    api "$app" GET /health 2>/dev/null | jq -r --arg a "$app" '.[] | select(.type != "ok") | "\($a): \(.message)"' ||
      echo "$app: not answering"
  done
  curl -fsS -H "X-API-KEY: $(env_get BAZARR_API_KEY)" http://127.0.0.1:6767/api/providers 2>/dev/null |
    jq -r '.data[] | select(.status != "Good") | "bazarr: \(.name) is paused (\(.status), retry \(.retry))"' ||
    echo "bazarr: not answering"
  qbt /transfer/info 2>/dev/null | jq -r 'select(.connection_status != "connected") | "seedfast: \(.connection_status)"' ||
    echo "seedfast: not answering"
  systemctl --user list-units --failed --plain --no-legend 'media-*' configarr.service |
    awk '{print "systemd: " $1 " failed"}'
  compose ps -a --format '{{.Service}} {{.State}}' 2>/dev/null | awk '$2 != "running" {print "docker: " $1 " is " $2}' ||
    echo "docker: not answering"
}
