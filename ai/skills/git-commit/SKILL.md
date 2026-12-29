---
name: git-commit
description: Generate or review a git commit message (or PR title) using Conventional Commits tuned for release-please, so versions bump correctly and the CHANGELOG stays clean. Use this BEFORE every git commit, whenever writing a commit message, or when titling a pull request, in any repo that uses release-please or Conventional Commits.
---

# git-commit: commits that release-please likes

Repos that use **release-please** generate the version and `CHANGELOG.md` from
the commit history. **The commit is the input; the release is the output.** A bad
commit means a wrong version and a bad changelog, silently. Even without
release-please, the format below keeps the history readable.

If the project's `CLAUDE.md` declares its own commit rules (valid scopes,
version stage, exceptions), they take precedence over the generic examples here.

## Format

```
<type>(<scope>)<!>: <description>
                              <- blank line
<body: the WHY of the change>
                              <- blank line
<footers>
```

## Types and what each does in the release

| Type | Version | CHANGELOG |
|---|---|---|
| `feat` | **minor** up | yes: Features |
| `fix` | **patch** up | yes: Fixes |
| `perf` | none | yes: Performance |
| `refactor` | none | yes: Refactoring |
| `docs` | none | yes: Documentation |
| `test`, `chore`, `ci`, `build`, `style`, `revert` | none | hidden |

What **decides the version** is `feat`, `fix` and contract breaks. Pick the type
by what the change **is**, not by the file you touched (editing a controller to
fix a bug is `fix`, not `refactor`).

**The version stage changes the effect of a break.** In a `0.x` project, `feat`
and breaks usually become **minor** and `1.0.0` is a manual milestone; in a
`1.x+` project, a break becomes **major**. Check the stage and the release config
in the project's `CLAUDE.md` or `release-please-config.json` before marking a
version.

## Contract break: the most important rule

Every break **must** be marked. Without the mark, release-please cuts the wrong
version and the break disappears from the changelog, the worst kind of release
bug.

Mark it both ways:

1. `!` after the scope in the header: `feat(api)!: ...`
2. a `BREAKING CHANGE: <what broke and how to migrate>` footer

It is a break when: an endpoint is removed or renamed, a request/response
contract changes, an enum value is removed, auth changes, a migration drops or
renames a column, a default behavior changes, an env var is renamed.

```
feat(auth)!: require tenant in the JWT instead of the X-Tenant-Id header

BREAKING CHANGE: the X-Tenant-Id header is no longer accepted. Clients must
send the tenant in the JWT claim. Tokens issued before the deploy stop
working.
```

## Scope

One scope per commit, lowercase. Not mandatory, but strongly recommended: it
helps scan the changelog. Use the scopes the project's `CLAUDE.md` defines; if
there is no list, use the module or area touched (e.g. `auth`, `api`, `ui`,
`deps`, `ci`, or the domain module name).

## The description IS the changelog line

release-please copies the description **literally** into `CHANGELOG.md`. Write
it as a release note, not as a message to yourself.

- Imperative verb, in English: "add", "fix", "remove". A repo whose history is
  in another language (TEAjudo, Unimed: infinitive in pt-BR, "adicionar",
  "corrigir") keeps it.
- Say what changed for the user: no file names, no internal jargon, no
  "tweaks" or "changes".
- 72 characters or fewer. No trailing period.

| Bad | Good |
|---|---|
| `fix: service tweak` | `fix(balance): correct balance that ignored same-day entries` |
| `feat: edit controller` | `feat(schedule): add time conflict validation` |
| `chore: several things` | `refactor(clinical): extract calculation to the domain` |

## Body and footers

- **Body**: the **why**, when it is not obvious: root cause of a bug, reason for
  a decision, accepted trade-off. Wrap at ~100 columns. It can be omitted if the
  title says it all.
- **Footers**: `Refs: #123` or `Closes #123` (links and closes the issue);
  `BREAKING CHANGE: ...` for breaks.
- AI attribution and `Co-authored-by`: rule in `AGENTS.md`, Commits and PRs
  section.

## One commit = one logical change

Each commit becomes a changelog item. "Fixes several things" is one vague item.

- One feature or one fix per commit. Do not mix refactor with feat.
- A schema migration goes in the **same** commit as the code that uses it.
- Never commit code that breaks a test or the build.

## PR title (when the merge is a squash)

With **squash merge**, the commit that lands on the branch is the **PR title**,
and that is what release-please reads.

- The **PR title** must also be a valid Conventional Commit.
- `feature/* -> dev`: squash is fine, the PR title becomes the changelog line.
- `dev -> main` (or the protected branch): prefer a **merge commit**, not
  squash, so release-please sees each commit and builds the full changelog.
  Squashing the integration collapses the whole release into one line.

## Checklist before committing

1. Does the type reflect what the change **is**? (`feat`/`fix` move the version)
2. Contract break? `!` in the header **and** a `BREAKING CHANGE:` footer.
3. Does the description read well as a changelog line? 72 chars or fewer, no
   trailing period.
4. Only one logical change in this commit?
5. Does the body explain the why (if not obvious)?
6. Tests and build pass.

A `commit-msg` hook (commitlint, githooks) can reject a malformed header, but it
only checks **structure**. A good description is on you.
