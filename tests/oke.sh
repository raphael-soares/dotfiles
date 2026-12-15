#!/usr/bin/env bash
# oke against fake vault and curl that answer from JSON files, in a throwaway home.
# shellcheck disable=SC2016,SC2034  # the expect bodies are eval'd later on purpose
set -euo pipefail

REPO=$(cd "$(dirname "$0")/.." && pwd)
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
export HOME=$T/home
O=$REPO/work/bin/oke
R=$T/respostas
mkdir -p "$HOME" "$T/bin" "$R"
export PATH=$T/bin:$PATH TZ=UTC OKE_ARQUIVOS=$T/arquivos
unset OKE_TOKEN OKE_TOKEN_AMB

cat >"$T/bin/vault" <<EOF
#!/usr/bin/env bash
set -euo pipefail
[[ \$1 == run && \$4 == -- ]] || exit 2
printf '%s\n' "\$2" >>"$T/vault.log"
if [[ -e $T/token_vazio ]]; then export "\$3="; else export "\$3=tok-\$2"; fi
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
[[ -e $T/sem_rede ]] && exit 7
if [[ \$w == *redirect_url* ]]; then
  printf 'PROBE %s %s\n' "\$url" "\$cfg" >>"$T/curl.log"
  if [[ -e $T/redir_mau ]]; then printf 'https://painel-falso.example.com/'
  elif [[ \$url == https://oke-prd.unimedsc.coop.br/* ]]; then printf 'https://oke-prd-green.unimedsc.coop.br/'; fi
  exit 0
fi
printf '%s %s\n' "\$url" "\$cfg" >>"$T/curl.log"
if [[ -e $T/token_ruim ]]; then
  echo '{"errors":[{"ErrStatus":{"reason":"Unauthorized","code":401}}]}'; exit 0
fi
rota=\${url#*/api/v1/}; rota=\${rota%%\?*}
f="$R/\${rota//\//_}.json"
if [[ -f \$f ]]; then cat "\$f"
else echo '{"errors":[{"ErrStatus":{"reason":"Forbidden","code":403}}]}'; fi
EOF
chmod +x "$T/bin/vault" "$T/bin/curl"

agora=$(date -u +%s)
iso() { date -u -d "@$((agora - $1))" +%Y-%m-%dT%H:%M:%SZ; }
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
linha() { jq -nc --arg t "$(date -u -d "@$((agora - $1))" +%Y-%m-%dT%H:%M:%S).123456789Z" --arg c "$2" '{timestamp: $t, content: $c}'; }
{
  linha 10800 "INFO antigo subiu"
  linha 10790 "ERROR antigo falhou"
  linha 600 "INFO requisição recebida"
  linha 590 "ERROR c.u.j.Processo - falha ao salvar"
  linha 590 "java.lang.IllegalStateException: sem parecer"
  linha 590 $'\tat c.u.j.Processo.salvar(Processo.java:42)'
  linha 590 "Caused by: java.sql.SQLException: ORA-00001"
  linha 590 $'\t... 12 more'
  linha 580 "INFO depois do erro"
} | jq -s '{errors: [], info: {containerName: "juntamedic-backend"}, logs: .}' >"$R/log_juntamedica-dev_${B}_juntamedic-backend.json"
for i in $(seq 800); do linha 60 "GET /saude $i"; done \
  | jq -s '{errors: [], info: {containerName: "nginx-sidecar"}, logs: .}' >"$R/log_juntamedica-dev_${F}_nginx-sidecar.json"
hora() { date -u -d "@$((agora - $1))" +%H:%M:%S; }

fail=0
expect() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
reset() { rm -f "$T/vault.log" "$T/curl.log" "$T/curl.argv" "$T/sem_rede" "$T/token_ruim"; }

reset
out=$("$O" juntamedica-hml pods 2>&1) || true
expect "sufixo -hml usa o item OKE HML e o painel de hml" \
  '[[ $(cat "$T/vault.log") == "OKE HML" ]] && grep -q "^https://oke-hml.unimedsc.coop.br/api/v1/pod/juntamedica-hml " "$T/curl.log"'
expect "pods lista uma linha por pod com status, restarts e idade" \
  '[[ $out == *"juntamedic-backend-6f8955c494-thpvs  Running  restarts=0  2h"* && $out == *"juntamedic-frontend-85ddfdf895-qr4w2  CrashLoopBackOff  restarts=7  3d"* ]]'
expect "o token vai ao curl pelo stdin" 'grep -q "Authorization: Bearer tok-OKE HML" "$T/curl.log"'
expect "o token nunca aparece na saída nem no argv do curl" '[[ -s $T/curl.argv && $out != *tok-OKE* ]] && ! grep -q tok-OKE "$T/curl.argv"'

reset
expect "namespace sem ambiente é recusado sem tocar no cofre" \
  '! out=$("$O" juntamedica pods 2>&1) && [[ $out == *"namespace sem ambiente (-dev, -hml, -prd)"* && ! -e $T/vault.log ]]'

reset
"$O" juntamedica-prd pods >/dev/null 2>&1 || true
expect "prd segue o redirecionamento até o host final" \
  'grep -q "^https://oke-prd-green.unimedsc.coop.br/api/v1/pod/juntamedica-prd " "$T/curl.log"'
expect "a sondagem do redirecionamento vai sem token" 'grep -q "^PROBE https://oke-prd.unimedsc.coop.br/ *$" "$T/curl.log"'

reset
expect "namespace fora do alcance do token diz isso" \
  '! out=$("$O" auditoria-dev pods 2>&1) && [[ $out == *"o token de dev não alcança auditoria-dev"* ]]'

reset; touch "$T/token_ruim"
expect "token recusado manda trocar o item no cofre" \
  '! out=$("$O" juntamedica-dev pods 2>&1) && [[ $out == *"token recusado, troque o item OKE DEV no cofre"* ]]'

reset; touch "$T/sem_rede"
expect "painel inacessível sugere a VPN" \
  '! out=$("$O" juntamedica-dev pods 2>&1) && [[ $out == *"painel oke-dev.unimedsc.coop.br inacessível"*"vpn up"* ]]'

reset
expect "subcomando desconhecido sai 2 com o uso" '"$O" juntamedica-dev delete >/dev/null 2>&1; [[ $? == 2 ]]'

reset
out=$("$O" juntamedica-dev pod backend 2>&1) || true
expect "pod aceita o trecho do nome depois do projeto" 'grep -q "/api/v1/pod/juntamedica-dev/$B " "$T/curl.log"'
expect "pod mostra fase, nó, restarts e containers" \
  '[[ $out == *Running* && $out == *10.36.254.33* && $out == *restarts=0* && $out == *"containers: juntamedic-backend"* ]]'
expect "pod mostra os eventos do pod" '[[ $out == *"10m  Warning  Unhealthy  Readiness probe failed"* ]]'

reset
expect "prefixo ambíguo lista os candidatos e não escolhe" \
  '! out=$("$O" juntamedica-dev pod juntamedic 2>&1) && [[ $out == *"$B"* && $out == *"$F"* ]] && ! grep -q "/pod/juntamedica-dev/juntamedic" "$T/curl.log"'

reset
expect "prefixo sem pod diz isso" \
  '! out=$("$O" juntamedica-dev pod xyz 2>&1) && [[ $out == *"nenhum pod começa com xyz em juntamedica-dev"* ]]'

reset
out=$("$O" juntamedica-dev events 2>&1) || true
expect "events vem do mais recente ao mais antigo, uma linha por evento" \
  '[[ $(head -1 <<<"$out") == "2m  Warning  BackOff  $F  Back-off restarting failed container" && $(sed -n 2p <<<"$out") == "1h  Normal  Scheduled  $F  Successfully assigned" ]]'

reset
out=$("$O" juntamedica-dev logs backend 2>&1) || true
expect "logs pede as últimas 200 linhas do container atual" \
  'grep -q "/api/v1/log/juntamedica-dev/$B/juntamedic-backend?.*offsetFrom=-200&offsetTo=0.*previous=false" "$T/curl.log"'
expect "logs mostra hora e conteúdo de cada linha" '[[ $(head -1 <<<"$out") == "$(hora 10800) INFO antigo subiu" && $(wc -l <<<"$out") == 9 ]]'

reset
"$O" juntamedica-dev logs backend --previous --tail 50 >/dev/null 2>&1 || true
expect "--previous e --tail chegam à rota" 'grep -q "offsetFrom=-50&.*previous=true" "$T/curl.log"'

reset
expect "pod com vários containers pede --container e lista os nomes" \
  '! out=$("$O" juntamedica-dev logs frontend 2>&1) && [[ $out == *"--container"* && $out == *nginx-sidecar* && $out == *juntamedic-frontend* ]]'

reset
expect "--container fora da lista é recusado" '! "$O" juntamedica-dev logs frontend --container x >/dev/null 2>&1'

reset
out=$("$O" juntamedica-dev logs backend --erro 2>&1) || true
expect "--erro pega o ERROR, a pilha e o Caused by, sem INFO" \
  '[[ $(wc -l <<<"$out") == 6 && $out == *"ERROR antigo falhou"* && $out == *"Processo.java:42"* && $out == *"ORA-00001"* && $out == *"... 12 more"* && $out != *INFO* ]]'
expect "--erro busca o log inteiro" 'grep -q "offsetFrom=-100000&" "$T/curl.log"'

reset
out=$("$O" juntamedica-dev logs backend --desde 1h 2>&1) || true
expect "--desde 1h deixa de fora o que tem 3h" '[[ $(wc -l <<<"$out") == 7 && $out != *antigo* ]]'
out=$("$O" juntamedica-dev logs backend --desde 1h --erro 2>&1) || true
expect "--desde e --erro juntos" '[[ $(wc -l <<<"$out") == 5 && $out != *antigo* ]]'

reset
out=$("$O" juntamedica-dev logs frontend --container nginx-sidecar 2>&1) || true
expect "mais de 500 linhas mostra as últimas 500 e avisa" \
  '[[ $(grep -c "GET /saude" <<<"$out") == 500 && $out == *"GET /saude 800"* && $out == *"300 linhas omitidas; use --desde ou --arquivo"* ]]'

reset
mkdir -p "$T/repo" && cd "$T/repo"
out=$("$O" juntamedica-dev logs frontend --container nginx-sidecar --arquivo 2>&1) || true
f=$(find "$T/arquivos" -name "juntamedica-dev-$F-*.log" 2>/dev/null | head -1) || true
expect "--arquivo grava tudo fora do diretório atual, modo 600, e imprime só o caminho" \
  '[[ -n $f && $(wc -l <"$f") == 800 && $(stat -c %a "$f") == 600 && -z $(ls -A "$T/repo") && $out == "$f (800 linhas)" ]]'
cd "$REPO"

reset
expect "--desde inválido sai 2" '"$O" juntamedica-dev logs backend --desde ontem >/dev/null 2>&1; [[ $? == 2 ]]'

reset
expect "namespace fora do formato do Kubernetes é recusado antes do curl" \
  '! out=$("$O" "x/../../secret/ns-dev" pods 2>&1) && [[ $out == *"namespace inválido"* && ! -e $T/curl.log && ! -e $T/vault.log ]]'

reset; touch "$T/redir_mau"
expect "redirecionamento para fora de unimedsc.coop.br não recebe o token" \
  '! out=$("$O" juntamedica-dev pods 2>&1) && [[ $out == *"redirecionamento inesperado"* ]] && ! grep -q "^https://painel-falso" "$T/curl.log"'
rm -f "$T/redir_mau"

reset; touch "$T/token_vazio"
expect "item do cofre sem token para com erro em vez de repetir o vault" \
  '! out=$(timeout 5 "$O" juntamedica-dev pods 2>&1) && [[ $out == *"item OKE DEV sem token"* && $(wc -l <"$T/vault.log") == 1 ]]'
rm -f "$T/token_vazio"

exit "$fail"
