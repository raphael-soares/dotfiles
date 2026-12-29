#!/usr/bin/env bash
# oke against fake vault and curl that answer from JSON files, in a throwaway home.
# shellcheck disable=SC2016,SC2034  # the expect bodies are eval'd later on purpose
set -euo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME=$T/home
O=$REPO/work/bin/oke
R=$T/responses
mkdir -p "$HOME" "$T/bin" "$R"
export PATH=$T/bin:$PATH TZ=UTC OKE_OUTPUT_DIR=$T/files
unset OKE_TOKEN OKE_TOKEN_AMB

cat >"$T/bin/vault" <<EOF
#!/usr/bin/env bash
set -euo pipefail
[[ \$1 == run && \$4 == -- ]] || exit 2
printf '%s\n' "\$2" >>"$T/vault.log"
if [[ -e $T/empty_token ]]; then export "\$3="; else export "\$3=tok-\$2"; fi
shift 4
exec "\$@"
EOF

# Records argv and the -K stdin config apart, answers a GET from $R/<route with / as _>.json and a
# redirect probe (-w '%{redirect_url}') with oke-prd-green for oke-prd.
cat >"$T/bin/curl" <<EOF
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "\$*" >>"$T/curl.argv"
url='' w='' cfg=''
while ((\$#)); do
  case \$1 in
    -K) [[ \$2 == - ]] && cfg=\$(cat); shift 2 ;;
    -w) w=\$2; shift 2 ;;
    -o|-m|--max-time) shift 2 ;;
    -*) shift ;;
    *) url=\$1; shift ;;
  esac
done
[[ -e $T/no_network ]] && exit 7
if [[ \$w == *redirect_url* ]]; then
  printf 'PROBE %s %s\n' "\$url" "\$cfg" >>"$T/curl.log"
  if [[ -e $T/bad_redirect ]]; then printf 'https://fake-dashboard.example.com/'
  elif [[ \$url == https://oke-prd.unimedsc.coop.br/* ]]; then printf 'https://oke-prd-green.unimedsc.coop.br/'; fi
  exit 0
fi
printf '%s %s\n' "\$url" "\$cfg" >>"$T/curl.log"
if [[ -e $T/bad_token ]]; then
  echo '{"errors":[{"ErrStatus":{"reason":"Unauthorized","code":401}}]}'; exit 0
fi
route=\${url#*/api/v1/}; route=\${route%%\?*}
f="$R/\${route//\//_}.json"
if [[ -f \$f ]]; then cat "\$f"
else echo '{"errors":[{"ErrStatus":{"reason":"Forbidden","code":403}}]}'; fi
EOF
chmod +x "$T/bin/vault" "$T/bin/curl"

now_ts=$(date -u +%s)
iso() { date -u -d "@$((now_ts - $1))" +%Y-%m-%dT%H:%M:%SZ; }
pods() {
  jq -n --arg a "$(iso 7200)" --arg b "$(iso 259200)" '{listMeta: {totalItems: 2}, errors: [], pods: [
    {objectMeta: {name: "juntamedic-backend-6f8955c494-thpvs", creationTimestamp: $a}, status: "Running", restartCount: 0},
    {objectMeta: {name: "juntamedic-frontend-85ddfdf895-qr4w2", creationTimestamp: $b}, status: "CrashLoopBackOff", restartCount: 7}]}'
}
for ns in juntamedica-dev juntamedica-hml juntamedica-prd; do pods >"$R/pod_$ns.json"; done
B=juntamedic-backend-6f8955c494-thpvs F=juntamedic-frontend-85ddfdf895-qr4w2
jq -n --arg a "$(iso 7200)" '{errors: [], objectMeta: {name: "'$B'", creationTimestamp: $a}, podPhase: "Running",
  nodeName: "10.36.254.33", restartCount: 0, containers: [{name: "juntamedic-backend"}]}' >"$R/pod_juntamedica-dev_$B.json"
jq -n --arg a "$(iso 600)" '{errors: [], events: [{type: "Warning", reason: "Unhealthy", message: "Readiness probe failed", lastSeen: $a, objectName: "'$B'"}]}' \
  >"$R/pod_juntamedica-dev_${B}_event.json"
jq -n --arg velho "$(iso 5400)" --arg novo "$(iso 120)" '{errors: [], events: [
  {type: "Normal", reason: "Scheduled", message: "Successfully assigned", lastSeen: $velho, objectName: "'$F'"},
  {type: "Warning", reason: "BackOff", message: "Back-off restarting failed container", lastSeen: $novo, objectName: "'$F'"}]}' \
  >"$R/event_juntamedica-dev.json"
jq -n --arg a "$(iso 7200)" '{errors: [], objectMeta: {name: "'$F'", creationTimestamp: $a}, podPhase: "Running",
  nodeName: "n", restartCount: 7, containers: [{name: "juntamedic-frontend"}, {name: "nginx-sidecar"}]}' >"$R/pod_juntamedica-dev_$F.json"
line() { jq -nc --arg t "$(date -u -d "@$((now_ts - $1))" +%Y-%m-%dT%H:%M:%S).123456789Z" --arg c "$2" '{timestamp: $t, content: $c}'; }
{
  line 10800 "INFO old started"
  line 10790 "ERROR old failed"
  line 600 "INFO request received"
  line 590 "ERROR c.u.j.Processo - failed to save"
  line 590 "java.lang.IllegalStateException: no opinion"
  line 590 $'\tat c.u.j.Processo.salvar(Processo.java:42)'
  line 590 "Caused by: java.sql.SQLException: ORA-00001"
  line 590 $'\t... 12 more'
  line 580 "INFO after the error"
} | jq -s '{errors: [], info: {containerName: "juntamedic-backend"}, logs: .}' >"$R/log_juntamedica-dev_${B}_juntamedic-backend.json"
for i in $(seq 800); do line 60 "GET /health $i"; done \
  | jq -s '{errors: [], info: {containerName: "nginx-sidecar"}, logs: .}' >"$R/log_juntamedica-dev_${F}_nginx-sidecar.json"
hour() { date -u -d "@$((now_ts - $1))" +%H:%M:%S; }

fail=0
expect() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
reset() { rm -f "$T/vault.log" "$T/curl.log" "$T/curl.argv" "$T/no_network" "$T/bad_token"; }

reset
out=$("$O" juntamedica-hml pods 2>&1) || true
expect "suffix -hml uses the OKE HML item and the hml dashboard" \
  '[[ $(cat "$T/vault.log") == "OKE HML" ]] && grep -q "^https://oke-hml.unimedsc.coop.br/api/v1/pod/juntamedica-hml " "$T/curl.log"'
expect "pods lists one line per pod with status, restarts and age" \
  '[[ $out == *"juntamedic-backend-6f8955c494-thpvs  Running  restarts=0  2h"* && $out == *"juntamedic-frontend-85ddfdf895-qr4w2  CrashLoopBackOff  restarts=7  3d"* ]]'
expect "the token reaches curl through stdin" 'grep -q "Authorization: Bearer tok-OKE HML" "$T/curl.log"'
expect "the token never shows in the output or in curl argv" '[[ -s $T/curl.argv && $out != *tok-OKE* ]] && ! grep -q tok-OKE "$T/curl.argv"'

reset
expect "namespace without environment is refused without touching the vault" \
  '! out=$("$O" juntamedica pods 2>&1) && [[ $out == *"namespace without environment (-dev, -hml, -prd)"* && ! -e $T/vault.log ]]'

reset
"$O" juntamedica-prd pods >/dev/null 2>&1 || true
expect "prd follows the redirect to the final host" \
  'grep -q "^https://oke-prd-green.unimedsc.coop.br/api/v1/pod/juntamedica-prd " "$T/curl.log"'
expect "the redirect probe goes without a token" 'grep -q "^PROBE https://oke-prd.unimedsc.coop.br/ *$" "$T/curl.log"'

reset
expect "a namespace outside the token's reach says so" \
  '! out=$("$O" audit-dev pods 2>&1) && [[ $out == *"the dev token does not reach audit-dev"* ]]'

reset; touch "$T/bad_token"
expect "a rejected token says to replace the item in the vault" \
  '! out=$("$O" juntamedica-dev pods 2>&1) && [[ $out == *"token rejected, replace the item OKE DEV in the vault"* ]]'

reset; touch "$T/no_network"
expect "an unreachable dashboard suggests the VPN" \
  '! out=$("$O" juntamedica-dev pods 2>&1) && [[ $out == *"dashboard oke-dev.unimedsc.coop.br unreachable"*"vpn up"* ]]'

reset
expect "an unknown subcommand exits 2 with usage" '"$O" juntamedica-dev delete >/dev/null 2>&1; [[ $? == 2 ]]'

reset
out=$("$O" juntamedica-dev pod backend 2>&1) || true
expect "pod accepts the part of the name after the project" 'grep -q "/api/v1/pod/juntamedica-dev/$B " "$T/curl.log"'
expect "pod shows phase, node, restarts and containers" \
  '[[ $out == *phase\ Running* && $out == *10.36.254.33* && $out == *restarts=0* && $out == *"containers: juntamedic-backend"* ]]'
expect "pod shows the pod's events" '[[ $out == *"10m  Warning  Unhealthy  Readiness probe failed"* ]]'

reset
expect "an ambiguous prefix lists the candidates and does not pick" \
  '! out=$("$O" juntamedica-dev pod juntamedic 2>&1) && [[ $out == *"$B"* && $out == *"$F"* ]] && ! grep -q "/pod/juntamedica-dev/juntamedic" "$T/curl.log"'

reset
expect "a prefix with no pod says so" \
  '! out=$("$O" juntamedica-dev pod xyz 2>&1) && [[ $out == *"no pod starts with xyz in juntamedica-dev"* ]]'

reset
out=$("$O" juntamedica-dev events 2>&1) || true
expect "events come newest first, one line per event" \
  '[[ $(head -1 <<<"$out") == "2m  Warning  BackOff  $F  Back-off restarting failed container" && $(sed -n 2p <<<"$out") == "1h  Normal  Scheduled  $F  Successfully assigned" ]]'

reset
out=$("$O" juntamedica-dev logs backend 2>&1) || true
expect "logs asks for the last 200 lines of the current container" \
  'grep -q "/api/v1/log/juntamedica-dev/$B/juntamedic-backend?.*offsetFrom=-200&offsetTo=0.*previous=false" "$T/curl.log"'
expect "logs shows the hour and content of each line" '[[ $(head -1 <<<"$out") == "$(hour 10800) INFO old started" && $(wc -l <<<"$out") == 9 ]]'

reset
"$O" juntamedica-dev logs backend --previous --tail 50 >/dev/null 2>&1 || true
expect "--previous and --tail reach the route" 'grep -q "offsetFrom=-50&.*previous=true" "$T/curl.log"'

reset
expect "a pod with several containers asks for --container and lists the names" \
  '! out=$("$O" juntamedica-dev logs frontend 2>&1) && [[ $out == *"--container"* && $out == *nginx-sidecar* && $out == *juntamedic-frontend* ]]'

reset
expect "--container outside the list is refused" '! "$O" juntamedica-dev logs frontend --container x >/dev/null 2>&1'

reset
out=$("$O" juntamedica-dev logs backend --errors 2>&1) || true
expect "--errors catches the ERROR, the stack and the Caused by, without INFO" \
  '[[ $(wc -l <<<"$out") == 6 && $out == *"ERROR old failed"* && $out == *"Processo.java:42"* && $out == *"ORA-00001"* && $out == *"... 12 more"* && $out != *INFO* ]]'
expect "--errors fetches the whole log" 'grep -q "offsetFrom=-100000&" "$T/curl.log"'

reset
out=$("$O" juntamedica-dev logs backend --since 1h 2>&1) || true
expect "--since 1h leaves out what is 3h old" '[[ $(wc -l <<<"$out") == 7 && $out != *old* ]]'
out=$("$O" juntamedica-dev logs backend --since 1h --errors 2>&1) || true
expect "--since and --errors together" '[[ $(wc -l <<<"$out") == 5 && $out != *old* ]]'

reset
out=$("$O" juntamedica-dev logs frontend --container nginx-sidecar 2>&1) || true
expect "more than 500 lines shows the last 500 and warns" \
  '[[ $(grep -c "GET /health" <<<"$out") == 500 && $out == *"GET /health 800"* && $out == *"300 lines omitted; use --since or --file"* ]]'

reset
mkdir -p "$T/repo" && cd "$T/repo"
out=$("$O" juntamedica-dev logs frontend --container nginx-sidecar --file 2>&1) || true
f=$(find "$T/files" -name "juntamedica-dev-$F-*.log" 2>/dev/null | head -1) || true
expect "--file writes everything outside the current directory, mode 600, and prints only the path" \
  '[[ -n $f && $(wc -l <"$f") == 800 && $(stat -c %a "$f") == 600 && -z $(ls -A "$T/repo") && $out == "$f (800 lines)" ]]'
cd "$REPO"

reset
expect "--since invalid exits 2" '"$O" juntamedica-dev logs backend --since ontem >/dev/null 2>&1; [[ $? == 2 ]]'

reset
expect "a namespace outside the Kubernetes format is refused before curl" \
  '! out=$("$O" "x/../../secret/ns-dev" pods 2>&1) && [[ $out == *"invalid namespace"* && ! -e $T/curl.log && ! -e $T/vault.log ]]'

reset; touch "$T/bad_redirect"
expect "a redirect outside unimedsc.coop.br does not get the token" \
  '! out=$("$O" juntamedica-dev pods 2>&1) && [[ $out == *"unexpected redirect"* ]] && ! grep -q "^https://fake-dashboard" "$T/curl.log"'
rm -f "$T/bad_redirect"

reset; touch "$T/empty_token"
expect "a vault item without a token stops with an error instead of re-running vault" \
  '! out=$(timeout 5 "$O" juntamedica-dev pods 2>&1) && [[ $out == *"item OKE DEV has no token"* && $(wc -l <"$T/vault.log") == 1 ]]'
rm -f "$T/empty_token"

exit "$fail"
