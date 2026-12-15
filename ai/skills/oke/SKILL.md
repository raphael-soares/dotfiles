---
name: oke
description: >
  Use para ver o que está rodando nos projetos da Unimed no OKE (Kubernetes da
  Oracle, painéis oke-dev, oke-hml e oke-prd.unimedsc.coop.br): log de pod,
  erro 500, pod reiniciando, CrashLoopBackOff, deploy que não subiu, eventos,
  "vê o log da junta em hml", qualquer namespace terminado em -dev, -hml ou -prd.
---

# OKE

Tudo passa pelo comando `oke`. Ele escolhe o ambiente pelo sufixo do namespace,
pega o token certo do cofre (itens `OKE DEV`, `OKE HML`, `OKE PRD`) e só lê.
Use direto, sem perguntar ao dono: os três ambientes estão liberados para leitura.

```bash
oke <namespace> pods                   # nome, status, restarts, idade
oke <namespace> events                 # do mais recente ao mais antigo
oke <namespace> pod <pod>              # fase, nó, containers e eventos do pod
oke <namespace> logs <pod> [--container C] [--previous] [--tail N] [--erro] [--desde 30m|2h|1d] [--arquivo]
```

- O namespace é `<projeto>-<ambiente>`: `juntamedica-hml`, `auditoria-centralizada-dev`,
  `portalretencao-dev`. Sem o nome, deduza do `kubernetes/deployment.yaml` do repo
  (`namespace: <projeto>-${BranchName}`) ou pergunte ao dono. Não há como listar namespaces.
- `<pod>` aceita o começo do nome ou o trecho depois do projeto (`backend` acha
  `juntamedic-backend-…`). Ambíguo, o comando lista os candidatos: escolha um e repita.

## Ordem de investigação

1. `pods`: restarts altos ou status diferente de `Running` já mudam a pergunta.
2. `events`: falha de probe, OOMKilled, imagem que não baixa, deploy recente.
3. Pod reiniciou? `logs <pod> --previous --erro` mostra por que o anterior morreu.
4. Erro na aplicação: `logs <pod> --erro --desde 1h`. Se vier "linhas omitidas",
   aperte a janela (`--desde 15m`) ou junte `--tail 50`. Um erro repetido em loop
   (scheduler) enche a saída: cite-o uma vez e procure o que é diferente.
5. Precisa varrer o log inteiro: `--arquivo` grava em `/tmp/agents/oke` e devolve
   o caminho; procure nele com `grep` e traga só o trecho.

Responda com o desfecho (o que quebrou, desde quando) e o trecho curto que prova.

## Limites

- Log tem dado de saúde: traga o trecho que explica o erro, nunca o log inteiro,
  e nunca grave log dentro de repositório.
- Nada de `curl` ou `vault run` à mão contra os painéis, nem rota de Secret: o
  token lê Secret e o valor iria para o modelo. O `oke` não tem essa rota de propósito.
- Só leitura. Reiniciar, apagar pod ou escalar é com o dono, pelo painel.

## Quando o `oke` recusa

| Mensagem | O que fazer |
|---|---|
| `namespace sem ambiente` | Falta o sufixo `-dev`, `-hml` ou `-prd` |
| `o token de <amb> não alcança <ns>` | Nome errado ou projeto fora do token; confira o `deployment.yaml` e diga ao dono |
| `token recusado` | Token vencido; o dono troca o item `OKE <AMB>` no cofre |
| `painel ... inacessível` | Fora da rede da Unimed: `vpn up` e repita |
| cofre trancado | Destrave como manda a skill `cofre` (`visivel`) |
