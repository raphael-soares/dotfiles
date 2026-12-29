---
name: project-init
description: Onboarding for a new project (no CLAUDE.md). Explores the repo, interviews the user and creates the base the rest of the workflow needs (CLAUDE.md, CONTEXT.md and the first ADR) BEFORE any task. Use when the project has no Claude setup, when the user asks to "set up the project", "onboarding", "create the CLAUDE.md", or when a session starts in a blank repo.
---

# project-init: getting a project ready to work

A project without `CLAUDE.md` is a project Claude does not understand. Before
implementing, refactoring or reviewing anything, build the base: explore the
code, **interview the user** about the product and the domain, and write the
documents the rest of the workflow consumes: Superpowers `brainstorming` reads
`CLAUDE.md`, `CONTEXT.md` and the ADRs before designing.

> Talk to the user in **pt-BR, in clear prose**. This is discovery, not
> execution: do not compress. The files you write are in English, except
> domain terms the business uses in Portuguese.

Do not skip the interview. Reading the code tells you HOW; only the user knows
WHAT and WHY: the domain, the roles, the invariants, what is out of bounds.

## The cycle

1. **Check**: does the project already have `CLAUDE.md`? If so, it is not blank:
   ask whether to review/update the base, and do not overwrite without
   confirmation.
2. **Exploration**: read the repo and gather what can be inferred alone.
3. **Interview**: one question at a time, with your recommended answer. This is
   the heart of the skill.
4. **Convergence**: summarize what you understood and ask for an explicit "yes".
5. **Writing**: create the base files and show what was created.
6. **Next step**: tell the user the project is ready and how to start.

## 1. Check

Look for `CLAUDE.md` at the root and a `.claude/`. If they exist, the project
already has a base: offer to review/complete instead of recreating. If not,
continue.

## 2. Exploration: find out what the code already says

Before asking, gather on your own (so the interview becomes confirmation, not
an interrogation from zero):

- **Stack and build**: manifests (`package.json`, `pom.xml`, `build.gradle`,
  `go.mod`, `Cargo.toml`, `pyproject.toml`, etc.), versions, framework.
- **How to run and test**: scripts, `Makefile`, `docker-compose.yml`, README.
- **Structure**: main folders, entry points, layers/modules.
- **Apparent domain**: entity names, tables, routes, migrations.
- **Git**: existing branches, default branch, hooks, commit convention.
- **Existing docs**: README, `docs/`, ADRs, specs.

List what you found and mark what is an **assumption to confirm** with the user.

## 3. Interview: understand the product

One front at a time, with your recommendation based on what you explored. Do not
dump everything at once; dig into the most uncertain point first. Cover:

- **Product**: what the system does and for whom. Which problem it solves.
- **Roles / users**: who uses it and what each role can do (the base of RBAC).
- **Ubiquitous language**: the central entities and domain terms, under the name
  the business uses. Confirm the ones you inferred from the code.
- **Inviolable invariants**: the rules that can never be broken (tenant
  isolation, SSOT, "X is born from Y, never by hand", security/privacy limits).
  They are what the other skills will defend.
- **Git flow**: integration branch, protected branch, commit convention, how a
  PR is opened.
- **Run / test / build**: confirm the commands you inferred.
- **Priority and out of scope**: what matters now, what must not be touched.

If an area has no clear answer, record it as a gap: it is a known risk, not a
hole to fill by inventing.

## 4. Convergence

Return a short summary: product in one sentence, roles, central entities,
invariants, run/test commands, git flow. Ask: **"Shall I close the base like
this?"** Only write the files with explicit confirmation.

## 5. Writing: the project base

Create these files. Use the ubiquitous language confirmed in the interview in
all of them.

### `CLAUDE.md` (root): the project map

```markdown
# CLAUDE.md: <Project name>

## What it is
<1-2 sentences: the product and for whom.>

## Stack
| Component | Tech |
|---|---|
| <e.g. API> | <...> |
| <e.g. Frontend> | <...> |
| <e.g. Infra> | <...> |

## Commands
\```bash
<run>      # ...
<test>     # ...
<build>    # ...
\```

## Git
- Integration branch: `<dev>` · Protected branch: `<main>`
- <branch and commit convention; never commit directly to the protected branch>

## Inviolable invariants
- <rule 1: the why>
- <rule 2: the why>

## Roles
| Role | Can |
|---|---|
| <...> | <...> |

## Documentation map
| Doc | When to read |
|---|---|
| `CONTEXT.md` | Domain language, entities, bounded contexts |
| `docs/adr/` | Architecture decisions and why |
| <docs that appear later> | <...> |
```

### `CONTEXT.md` (root): the domain language

Ubiquitous glossary plus a view of the bounded contexts. It is where the design
takes its terms from (fixed rules, Process section). Structure:

```markdown
# CONTEXT: <Project name>

## Domain in one sentence
<...>

## Bounded contexts
- **<context>**: <responsibility, what comes in and goes out>

## Ubiquitous glossary
| Term | Meaning in the domain |
|---|---|
| <Entity> | <what it is, in the business vocabulary> |

## Invariants
- <the same rules as CLAUDE.md, in domain terms>
```

### `docs/adr/0001-record-decisions-with-adr.md`: seed of the decision log

The first ADR records the decision to use ADRs itself. Use the standard format
(context, decision, consequences). From here on, every architecture decision
becomes a new ADR in that folder.

```markdown
# 1. Record architecture decisions with ADRs

Date: <YYYY-MM-DD>
Status: accepted

## Context
We need a lightweight record of the WHY of architecture decisions, for the team
and for the agents working on the project.

## Decision
Record each significant decision as an ADR in `docs/adr/`, numbered and
immutable once accepted. Changed your mind? A new ADR that supersedes the old one.

## Consequences
A versioned, browsable history of decisions; one extra step when deciding
something structural.
```

### Project UI layer (when the repository has a UI)

The `interface` skill looks for this layer first; without it every screen
falls back to the generic baseline. Add:

- **Design guide:** where it lives (`docs/design-system.md` or the package's
  docs), linked from the `CLAUDE.md` documentation map.
- **Screen-type table** in the guide: one row per type (list, detail, form,
  settings, dialog...) with its reference file, a real screen that passes the
  lint. Rows without a screen yet say so, and get a file when the first one
  exists.
- **UI lint rules:** where they go (an ESLint file such as
  `eslint-ui-rules.mjs`, stylelint, or the stack's own checker), so a rule the
  guide states becomes a check instead of prose.
- **UI vocabulary** in the `CONTEXT.md` glossary: one term per concept as the
  user says it, and the words that leave the screen.

## 6. Next step

Say the base is ready and point to the start of the flow: describe the first
feature, and Superpowers `brainstorming` will read this `CLAUDE.md` for domain,
roles and invariants.

## Limits

- Do not implement any feature here: this skill only builds the base.
- Do not invent the domain: a term, rule or role that did not come from the user
  or the code, ask.
- Do not overwrite an existing `CLAUDE.md`/`CONTEXT.md` without confirmation.
