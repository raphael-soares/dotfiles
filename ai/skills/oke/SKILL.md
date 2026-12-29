---
name: oke
description: >
  Use to see what is running in the Unimed projects on OKE (Oracle's
  Kubernetes, panels oke-dev, oke-hml and oke-prd.unimedsc.coop.br): pod log,
  500 error, restarting pod, CrashLoopBackOff, deploy that did not come up,
  events, "see the junta log in hml", any namespace ending in -dev, -hml or -prd.
---

# OKE

Everything goes through the `oke` command. It picks the environment from the
namespace suffix, gets the right token from the vault (items `OKE DEV`,
`OKE HML`, `OKE PRD`) and only reads. Use it directly, without asking the owner:
the three environments are cleared for reading.

```bash
oke <namespace> pods                   # name, status, restarts, age
oke <namespace> events                 # newest to oldest
oke <namespace> pod <pod>              # phase, node, containers and pod events
oke <namespace> logs <pod> [--container C] [--previous] [--tail N] [--errors] [--since 30m|2h|1d] [--file]
```

- The namespace is `<project>-<environment>`: `juntamedica-hml`, `auditoria-centralizada-dev`,
  `portalretencao-dev`. Without the name, deduce it from the repo's
  `kubernetes/deployment.yaml` (`namespace: <project>-${BranchName}`) or ask the
  owner. There is no way to list namespaces.
- `<pod>` accepts the start of the name or the part after the project (`backend`
  finds `juntamedic-backend-…`). If ambiguous, the command lists the candidates:
  pick one and repeat.

## Investigation order

1. `pods`: high restarts or a status other than `Running` already change the question.
2. `events`: probe failure, OOMKilled, image that does not pull, recent deploy.
3. Pod restarted? `logs <pod> --previous --errors` shows why the previous one died.
4. Application error: `logs <pod> --errors --since 1h`. If it says "lines omitted",
   narrow the window (`--since 15m`) or add `--tail 50`. An error repeating in a
   loop (scheduler) floods the output: cite it once and look for what is different.
5. Need to scan the whole log: `--file` writes to `/tmp/agents/oke` and returns
   the path; search it with `grep` and bring back only the excerpt.

Answer with the outcome (what broke, since when) and the short excerpt that proves it.

## Limits

- Logs contain health data: bring the excerpt that explains the error, never the
  whole log, and never write a log inside a repository.
- No hand-made `curl` or `vault run` against the panels, and no Secret route: the
  token reads Secrets and the value would go to the model. `oke` has no such
  route on purpose.
- Read only. Restarting, deleting a pod or scaling is the owner's job, through the panel.

## When `oke` refuses

| Message | What to do |
|---|---|
| `namespace without environment` | The `-dev`, `-hml` or `-prd` suffix is missing |
| `the <env> token does not reach <ns>` | Wrong name or project outside the token; check `deployment.yaml` and tell the owner |
| `token rejected` | Expired token; the owner replaces the `OKE <ENV>` item in the vault |
| `dashboard ... unreachable` | Outside the Unimed network: `vpn up` and repeat |
| vault locked | Unlock as the `vault` skill says (`visible`) |
