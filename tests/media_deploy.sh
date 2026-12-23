#!/usr/bin/env bash
set -euo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd -P)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME=$T/home
mkdir -p "$HOME"
export MEDIA_LOG=$T/media.log
unset XDG_STATE_HOME
mkdir -p "$T/stub"
printf '#!/bin/sh\nexit 1\n' >"$T/stub/rbw"
chmod +x "$T/stub/rbw"
export PATH=$T/stub:$PATH

MEDIA_DEPLOY_LIB=1 source "$REPO/media/bin/media-deploy" "$REPO"

failures=0
fail() { echo "FAILED: $*"; failures=$((failures + 1)); }
env_file=$HOME/.config/media/media.env

ensure_env
[[ $(stat -c %a "$env_file") == 600 ]] || fail "env file is not mode 600"
for k in RADARR__AUTH__APIKEY SONARR__AUTH__APIKEY PROWLARR__AUTH__APIKEY BAZARR_API_KEY SEEDFAST_API_PASSWORD; do
  grep -Eq "^$k=[0-9a-f]{32}$" "$env_file" || fail "$k is not a 32 hex key"
done
grep -qx 'OPENSUBTITLESCOM_USERNAME=' "$env_file" || fail "empty non-key value was filled"
! grep -Evq '^([A-Z_]+=|#|$)' "$env_file" || fail "env file has a line that is not KEY=VALUE, a comment or blank"

cp "$env_file" "$T/first"
ensure_env
cmp -s "$env_file" "$T/first" || fail "second run changed the env file"

sed -i 's/^RADARR__AUTH__APIKEY=.*/RADARR__AUTH__APIKEY=abc/' "$env_file"
ensure_env
grep -qx 'RADARR__AUTH__APIKEY=abc' "$env_file" || fail "pre-filled key was overwritten"

sed -i '/^SEEDFAST_API_PASSWORD=/d' "$env_file"
ensure_env
grep -Eq '^SEEDFAST_API_PASSWORD=[0-9a-f]{32}$' "$env_file" || fail "key added to the example did not reach an existing env file"
sed -i 's/^SEEDFAST_API_PASSWORD=.*/QBITTORRENT_WEBUI_PASSWORD=fromqbittorrent/' "$env_file"
ensure_env
grep -qx 'SEEDFAST_API_PASSWORD=fromqbittorrent' "$env_file" || fail "the qBittorrent password was not carried over to seedfast"
! grep -q '^QBITTORRENT_WEBUI_PASSWORD=' "$env_file" || fail "the qBittorrent password key stayed in the env file"

vault_copy=$HOME/.local/state/secrets/media.env
mkdir -p "${vault_copy%/*}"
sed 's/^RADARR__AUTH__APIKEY=.*/RADARR__AUTH__APIKEY=fromvault/' "$env_file" >"$vault_copy"
ensure_env
grep -qx 'RADARR__AUTH__APIKEY=fromvault' "$env_file" || fail "the local copy of the vault item did not win"
sed -i '/^SONARR__AUTH__APIKEY=/d' "$vault_copy"
ensure_env
grep -Eq '^SONARR__AUTH__APIKEY=[0-9a-f]{32}$' "$env_file" || fail "a key missing from the vault copy was not generated"
grep -q 'run secrets put "env media"' "$MEDIA_LOG" || fail "a generated key with a locked vault does not say how to store it"
rm "$vault_copy"

ensure_dirs
while IFS= read -r src; do
  [[ -d $HOME$src ]] || fail "bind mount source ~$src missing after ensure_dirs"
done < <(sed -n 's|^ *- \${HOME}\([^:]*\):.*|\1|p' "$REPO/media/compose.yaml" | grep -vx -e '/.config/media/configarr' -e '/.config/media/prowlarr-definitions' -e '/.config/media/whisper')
[[ -n $(sed -n 's|^ *- \${HOME}\([^:]*\):.*|\1|p' "$REPO/media/compose.yaml") ]] || fail "no bind mount read from compose.yaml"
if command -v docker >/dev/null && docker compose version >/dev/null 2>&1; then
  MEDIA_UID=1000 MEDIA_GID=1000 MEDIA_RENDER_GID=105 MEDIA_VIDEO_GID=39 \
    docker compose -f "$REPO/media/compose.yaml" --profile manual config -q || fail "compose.yaml is not valid"
  MEDIA_UID=1000 MEDIA_GID=1000 MEDIA_RENDER_GID=105 MEDIA_VIDEO_GID=39 \
    RADARR__AUTH__APIKEY=x SONARR__AUTH__APIKEY=x PROWLARR__AUTH__APIKEY=x SEEDFAST_API_PASSWORD=x JELLYFIN_TOKEN=x \
    docker compose -f "$REPO/media/compose.yaml" --profile manual config --format json |
    jq -e '.services | map_values([(.environment // {}) | keys[] | select(test("APIKEY$|PASSWORD|TOKEN"))])
      | .jellyfin == [] and .bazarr == [] and .flaresolverr == [] and .radarr == ["RADARR__AUTH__APIKEY"]
      and .sonarr == ["SONARR__AUTH__APIKEY"] and .prowlarr == ["PROWLARR__AUTH__APIKEY"] and (.configarr | length) == 5' >/dev/null ||
    fail "a service gets media.env values it does not read"
fi

mkdir "$T/bin"
cat >"$T/bin/docker" <<'EOF'
#!/bin/sh
echo "Error: No such object: bazarr" >&2
exit 1
EOF
chmod +x "$T/bin/docker"
PATH=$T/bin:$PATH bash -c 'MEDIA_DEPLOY_LIB=1 source "$1" "$2" && render_bazarr' _ "$REPO/media/bin/media-deploy" "$REPO" >/dev/null ||
  fail "render_bazarr fails while the bazarr container does not exist yet"
bazarr_conf=$HOME/.local/share/media/bazarr/config/config.yaml
grep -qx "  apikey: $(sed -n 's/^BAZARR_API_KEY=//p' "$env_file")" "$bazarr_conf" || fail "bazarr config lacks the Bazarr API key"
[[ $(stat -c %a "$bazarr_conf") == 600 ]] || fail "bazarr config is not mode 600"

link_files 2>/dev/null
[[ $(readlink "$HOME/.local/bin/media-failure") == "$REPO/media/bin/media-failure" ]] || fail "a media/bin script was not linked"
[[ $(readlink "$HOME/.config/systemd/user/media-failure@.service") == "$REPO/media/systemd/media-failure@.service" ]] ||
  fail "a media/systemd unit was not linked"
[[ $(readlink "$HOME/.config/media/compose.yaml") == "$REPO/media/compose.yaml" ]] || fail "compose.yaml was not linked"
[[ -z $(CHECK=1 link_files) ]] || fail "--check reports links that link_files just made"
rm "$HOME/.local/bin/mediactl"
ln -s "$REPO/media/bin/media-removed" "$HOME/.local/bin/media-removed"
rm "$HOME/.local/bin/media-cleanup" && echo mine >"$HOME/.local/bin/media-cleanup"
report=$(CHECK=1 link_files 2>&1)
grep -q "differs: link $HOME/.local/bin/mediactl" <<<"$report" || fail "--check does not report a missing link"
grep -q "differs: remove $HOME/.local/bin/media-removed" <<<"$report" || fail "--check does not report a link to a removed script"
link_files 2>/dev/null
[[ -L $HOME/.local/bin/mediactl && ! -L $HOME/.local/bin/media-removed ]] || fail "link_files did not restore and prune links"
[[ $(cat "$HOME/.local/bin/media-cleanup") == mine ]] || fail "link_files replaced a file that is not a link"

# links a removed repo file or an old worktree left behind, and one that is not the deploy's
old=$HOME/.workmux/dotfiles/media-proxy/media
ln -s "$old/caddy" "$HOME/.config/media/caddy"
ln -s "$REPO/media/gone" "$HOME/.config/media/gone"
ln -s "$old/bin/media-names" "$HOME/.local/bin/media-names"
ln -s "$old/systemd/media-names.service" "$HOME/.config/systemd/user/media-names.service"
mkdir -p "$HOME/.config/systemd/user/default.target.wants"
ln -s "$HOME/.config/systemd/user/media-names.service" "$HOME/.config/systemd/user/default.target.wants/media-names.service"
ln -s "$T/elsewhere" "$HOME/.local/bin/not-ours"
report=$(CHECK=1 link_files 2>&1)
grep -q "differs: remove $HOME/.config/media/caddy" <<<"$report" || fail "--check does not report a dangling link in ~/.config/media"
[[ -L $HOME/.config/media/caddy ]] || fail "--check removed a link"
link_files 2>/dev/null
for gone in .config/media/caddy .config/media/gone .local/bin/media-names .config/systemd/user/media-names.service \
  .config/systemd/user/default.target.wants/media-names.service; do
  [[ ! -L $HOME/$gone ]] || fail "link_files left the dangling link ~/$gone"
done
[[ -L $HOME/.local/bin/not-ours ]] || fail "link_files removed a dangling link that is not the deploy's"
[[ -L $HOME/.config/media/compose.yaml ]] || fail "link_files pruned a live link"

unset RADARR__AUTH__APIKEY
leak=$( (docker() { printf '%s' "${RADARR__AUTH__APIKEY:-unset}"; } && compose) )
[[ $leak == "$(sed -n 's/^RADARR__AUTH__APIKEY=//p' "$env_file")" ]] || fail "compose does not hand media.env values to compose.yaml"
[[ -z ${RADARR__AUTH__APIKEY:-} ]] || fail "compose leaked a media.env value into the caller"

# fake_arr <done>: Radarr and Sonarr before (0) or after (1) configure_arrs, recording writes in $T/arr.
fake_arr() {
  wait_http() { :; }
  api() {
    local old=3 rss=30
    ((ARR_DONE)) && old=9 rss=0
    case "$2 $3" in
      "GET /downloadclient") if ((ARR_DONE)); then echo '[{"id":4,"name":"seedfast"}]'; else echo '[{"id":4,"name":"qBittorrent","fields":[]}]'; fi ;;
      "GET /config/indexer") echo "{\"id\":1,\"rssSyncInterval\":$rss}" ;;
      "GET /qualityprofile") echo '[{"id":3,"name":"Old"},{"id":9,"name":"Manual"}]' ;;
      "GET /movie" | "GET /series" | "GET /collection") echo "[{\"id\":1,\"qualityProfileId\":$old},{\"id\":2,\"qualityProfileId\":9}]" ;;
      PUT*) echo "$1 $3 $5" >>"$T/arr" ;;
    esac
  }
}
(fake_arr && ARR_DONE=0 && configure_arrs) 2>/dev/null
for want in 'radarr /config/indexer/1 {"id":1,"rssSyncInterval":0}' 'sonarr /config/indexer/1 {"id":1,"rssSyncInterval":0}' \
  'radarr /movie/editor {"movieIds": [1], "qualityProfileId": 9}' 'sonarr /series/editor {"seriesIds": [1], "qualityProfileId": 9}' \
  'radarr /collection {"collectionIds": [1], "qualityProfileId": 9}' \
  'radarr /downloadclient/4?forceSave=true {"id":4,"name":"seedfast","fields":[]}' \
  'sonarr /downloadclient/4?forceSave=true {"id":4,"name":"seedfast","fields":[]}'; do
  grep -qxF "$want" "$T/arr" || fail "configure_arrs did not send: $want"
done
rm "$T/arr"
report=$(fake_arr && ARR_DONE=1 && CHECK=1 && configure_arrs && echo "drift=$DRIFT")
[[ $report == drift=0 && ! -e $T/arr ]] || fail "configure_arrs reports or writes on arrs already without RSS and on Manual"

units=$HOME/.config/systemd/user
mkdir -p "$units" && touch "$units/media-watchdog.timer"
# stack <check>: start_stack against a fake Docker where jellyfin is current, radarr runs an older
# definition and sonarr is not running; prints what start_stack reported and what it ran.
stack() (
  set -e # media-deploy runs under errexit, which $(...) would otherwise drop
  CHECK=$1
  systemctl() {
    case "$*" in
      *list-units*) printf '%s\n' other.service media-gone.timer media-watchdog.timer ;;
      *"FragmentPath other.service") echo "/usr/lib/systemd/user/other.service" ;;
      *"FragmentPath media-"*) echo "$units/$5" ;;
      *daemon-reload* | *is-enabled*) ;;
      *) echo "systemctl $*" ;;
    esac
  }
  docker() {
    case "$*" in
      info*) ;;
      *" jellyfin") echo "true h-jellyfin" ;;
      *" radarr") echo "true h-old" ;;
      inspect*) return 1 ;;
      *) echo "docker $*" ;;
    esac
  }
  compose() {
    case "$*" in
      "config --hash *") printf '%s\n' "jellyfin h-jellyfin" "radarr h-radarr" "sonarr h-sonarr" ;;
      *) echo "compose $*" ;;
    esac
  }
  start_stack 2>&1
)
set +e # an || here would switch errexit off inside stack too
out=$(stack 1)
set -e
grep -q "differs: container radarr" <<<"$out" || fail "--check does not report a container on an old definition: $out"
grep -q "differs: container sonarr" <<<"$out" || fail "--check does not report a stopped container: $out"
grep -q "differs: container whisper" <<<"$out" || fail "--check stopped before the whisper shim: $out"
! grep -q -e "container jellyfin" -e "^compose " -e "^systemctl " <<<"$out" || fail "--check changed or misreported something: $out"
out=$(stack 0)
grep -qx "compose up -d --remove-orphans" <<<"$out" || fail "start_stack did not bring the stack up: $out"
grep -qx "systemctl --user stop media-gone.timer" <<<"$out" || fail "start_stack did not stop a unit that left the repo: $out"
! grep -q "stop other.service" <<<"$out" || fail "start_stack stopped a unit that is not the repo's: $out"
grep -qx "compose restart whisper" <<<"$out" || fail "start_stack did not restart whisper for a new shim: $out"
! grep -q "restart whisper" <<<"$(stack 0)" || fail "start_stack restarts whisper with the shim unchanged"

(source "$REPO/media/bin/media-lib.sh" && for i in {1..13000}; do printf '%0100d\n' "$i"; done >"$MEDIA_LOG" && log "last")
[[ $(wc -l <"$MEDIA_LOG") -le 5000 && $(tail -n1 "$MEDIA_LOG") == *": last" ]] || fail "the log is not trimmed to its latest lines"

((failures == 0)) && echo "media_deploy: ok" || { echo "media_deploy: $failures failure(s)"; exit 1; }
