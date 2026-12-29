---
name: vault
description: >
  Use for the owner's Bitwarden vault ("cofre"): organize items and folders,
  find duplicates, store a new password, token or key, use a secret in a
  command, and the machine's secrets (Dotfiles folder, SSH keys, secrets
  pull/put/run/check). Do not use for another person's secret or another vault.
---

# Vault

The vault is the owner's Bitwarden, accessed only through `rbw`. Two tools:

| Tool | Purpose |
|---|---|
| `vault` | Organize, store and use secrets. Listings never show a password, note, field or TOTP |
| `secrets` | Machine secrets in the vault's `Dotfiles` folder: `env *`, `ssh *` |

What neither does (move an item to another folder, rename, attachment, Send,
card) is done by the owner in the Bitwarden app.

## Golden rule

A secret value never enters the conversation. Everything you read goes to the
model, outside the owner's PC.

- Do not run `rbw get`, `cat` on a secret file, or `secrets run -- env` with
  the output visible.
- To see what exists: `vault ls [search]`, `vault folders`, `vault dupes` and
  `secrets ls`.
- If the owner pastes a secret in the chat, tell them it is now in the history
  and suggest rotating it.

## Unlock

- `rbw` stays unlocked for 8 h. When locked, run it yourself through the
  `visible` tool (or the `visivel --` command):
  `sh -c 'rbw stop-agent; rbw unlock'`. This opens a tab in the owner's session
  and the pinentry popup, where they type the master password. `stop-agent`
  avoids the old agent that has no graphical environment (pinentry fails with
  `unexpected EOF`); `visible` makes the new agent start outside the agent
  shell's sandbox, where `rbw sync` and `vault add` fail with
  `Function not implemented (os error 38)`. Do not ask the owner to unlock in a
  terminal of their own.
- The deploy never asks for a password: with `rbw` locked it keeps the copies
  already on disk.

## Organize

1. `vault ls` and `vault dupes` to build the proposal: new folders,
   standardized names (the service name, like "GitHub"), duplicates, items
   without a URL.
2. Show the proposal as a table and wait for the owner to approve.
3. Moving to a folder and renaming: the owner does it in the app. Deleting:
   `vault rm <id>`, only after confirming each item with the owner, citing
   name and id.

A duplicate with the same name and host may have different passwords. You do
not compare them: ask the owner which one stays.

## Store

- New password for a site: `vault add <name> --user <u> --uri <url> --folder <folder> --generate 32`.
  The generated password is not shown; the owner gets it in the app.
- Token that is in a variable or file: `--from-env VAR` or `--from-file path`.
  Never paste the value into a command.
- Machine secret: `secrets put "<item>" <file>` (or through standard input),
  without printing. The name says the destination:
  - `env personal`, `env aws`, `env media`: `KEY=value` lines. To change a
    value, build the whole file without displaying it and `put` it;
  - `ssh key <name>`: private key, goes to `~/.ssh/keys/<name>`;
  - `ssh config`, `ssh config.d/<area>.conf`: files in `~/.ssh`;
  Then `secrets pull` writes to disk. You may create and replace without
  asking; deleting only with the owner.
- A code project's secret does not go in the vault: it lives in the project's
  own manager (TEAjudo: AWS SSM at `/teajudo/<env>/`, read with
  `aws ssm get-parameters-by-path --with-decryption`). The local `.env` comes
  from `.env.example` and holds no secret.
- Notes of an item back to a file, without printing: `vault env <item> <file>`.

## Use with permission

Before each use of an item outside the `Dotfiles` folder, ask the owner with
`ask`: which item, for which command. Once approved, inject it straight into
the process:

```bash
vault run "GitHub token" GH_TOKEN -- gh repo list
vault run "Servidor X" --field username DB_USER -- ...
```

The command's output may echo the secret (`env`, `--verbose`, `set -x`): do
not run a command like that with a secret injected.

Exception: the items `OKE DEV`, `OKE HML` and `OKE PRD` are used by the `oke`
command (skill `oke`) without asking, because it only reads. Outside `oke`, the
rule above applies, and calling the dashboards by hand is forbidden.

## Machine secrets

- `secrets pull`: syncs the `Dotfiles` folder and writes each item in place
  (mode 600, only what changed). Run it after the owner edits in the app.
- `secrets run -- command`: runs the command with `env personal` as variables.
- `secrets aws`: hands `env aws` to the AWS default profile's
  `credential_process`. Do not run it with the output visible; to check, use
  `aws sts get-caller-identity`.
- `secrets check`: reports a missing local copy, a file readable by others,
  plaintext credentials left in home (`~/.netrc`, AWS credentials, a `.env`
  with a key, token or password outside `~/Code`) and a key in `~/.ssh/keys`
  with no vault item. The deploy and the media daily check run it. If it finds
  something: `secrets put` and delete the file.
