# Acesso de leitura ao OKE da Unimed

## Por quê

Vários projetos da Unimed rodam no OKE (Kubernetes da Oracle). Para depurar, o dono
entra no Kubernetes Dashboard de cada ambiente, cola o token do cofre e baixa o log
na mão. Ele quer passar só o namespace ao agente e receber a resposta: estado dos
pods, eventos, o trecho de log que explica o erro.

## Como o acesso funciona hoje (medido em 2026-12-11)

| Ambiente | Painel | Item do cofre | Conta do token | Lê Secret |
|---|---|---|---|---|
| dev | `oke-dev.unimedsc.coop.br` | `OKE DEV` (pasta Unimed) | `dev-admin` | sim |
| hml | `oke-hml.unimedsc.coop.br` | `OKE HML` | `dev-ro` | sim |
| prd | `oke-prd.unimedsc.coop.br`, 301 para `oke-prd-blue` | `OKE PRD` | `dev-ro` | sim |

- Kubernetes Dashboard v2, login só por token; a API do painel aceita
  `Authorization: Bearer` direto. Não há acesso à API do cluster nem CLI da OCI.
- O token é por namespace: listar namespaces e o cluster todo é proibido.
- O namespace segue `<projeto>-<ambiente>` (`juntamedica-dev|hml|prd`, todos com pods).
- O `curl -L` perde o token ao seguir o 301 do PRD para outro host.

## Objetivo

O agente recebe um namespace e responde sobre ele sem pedir nada ao dono:
pods e restarts, eventos, detalhe de um pod, log atual ou do container anterior.

## Fora do escopo

- Escrita de qualquer tipo (reiniciar, apagar, escalar, editar), mesmo que o token permita.
- Ler Secret. ConfigMap só nomes, se algum dia entrar.
- Shell no pod (`exec`).
- Descobrir namespaces que o token não alcança.

## Antiobjetivos

- Token ou valor de Secret aparecendo na conversa.
- Log inteiro despejado no modelo: log da Junta Médica tem dado de saúde.
- Arquivo de log gravado dentro de repositório.

## Abordagens

- **A. Só SKILL.md com receitas de curl.** Barato, mas as travas ficam em texto
  que o agente precisa lembrar a cada chamada.
- **B. Comando `oke` mais SKILL.md curto. Escolhida pelo dono.** A trava fica no
  código, como o `vault` e a skill `cofre`.
- **C. kubectl com kubeconfig.** Descartada: só o painel é alcançável.

## Decidido

- Entrada é o namespace; o sufixo `-dev|-hml|-prd` escolhe item do cofre e painel.
  Namespace sem sufixo conhecido é erro com mensagem clara.
- Sem pergunta antes de usar os itens `OKE *`, nos três ambientes, por ser só
  leitura. Exceção à regra de "perguntar a cada uso" da skill `cofre`, registrada nas duas skills.
- O comando só faz GET numa lista fechada de rotas de leitura; Secret e escrita
  não existem nele.
- PRD: o destino do redirecionamento é resolvido sem token e a chamada vai direto
  ao host final (hoje `-blue`, amanhã pode ser `-green`).
- Log sai recortado: últimas N linhas por padrão, filtro por erro e janela de tempo.
  Download para arquivo só fora de repositório (`/tmp/agents/oke`).
- Forbidden ou namespace inexistente: o comando diz isso e para, sem tentar outro nome.

## Decisões minhas (o construtor pode ajustar)

- O comando mora em `work/bin/oke` (pacote `work`, que já instala em `~/.local/bin`
  na máquina do trabalho); a skill em `ai/.omp/agent/skills/oke/SKILL.md`.
- Bash, como `vault` e `secrets`; o token entra pelo `vault run`.
- Subcomandos: `pods`, `pod <nome>` (detalhe e eventos do pod), `events`,
  `logs <pod> [--container C] [--previous] [--tail N] [--erro] [--desde 1h]`.
  O pod aceita prefixo (`backend` casa `juntamedic-backend-...`).
- Saída curta em texto, uma linha por pod ou evento.
- Teste em `tests/oke.sh` com `vault` e `curl` falsos: escolha do ambiente pelo
  sufixo, PRD com redirecionamento, recusa de namespace sem sufixo, token nunca na
  saída. Entra no `checks.yml`.
- A skill passa pelo ciclo da `writing-skills`: cenário sem a skill, depois com ela.

## Para o construtor

- Formato exato de cada rota do Dashboard v2 (log com `previous`, paginação de linhas).
- Como `--erro` recorta: linha com `ERROR`/`Exception` e a pilha que vem depois.
