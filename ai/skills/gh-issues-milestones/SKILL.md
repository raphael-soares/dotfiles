---
name: gh-issues-milestones
description: Use when creating, editing, moving, splitting or closing GitHub issues and milestones with gh in any repo that organizes work by milestone; empty milestone filter, duplicated issue after batch, stale issue bodies.
---

# Issues and milestones with gh

The convention (title `NN. Name`, suffix `17a.`, `00. Tech health`, one-sentence
description) is in the Milestones section of the fixed rules. This skill is the
how-to. A repo with its own issues skill (the `skill_prefix` of `workflow.json`)
adds its rules to these.

## State lives on GitHub

Queue, order and dependencies live in each milestone description and in the
native issue dependencies. Never copy the milestone list into a skill, doc or
memory: it goes stale on the first merge. Before deciding where an issue goes,
query:

```bash
gh api "repos/<owner>/<repo>/milestones?state=open&per_page=100" \
  --jq 'sort_by(.title)[] | "\(.number)\t\(.title)\t\(.description)"'
```

The internal number (`.number`, used in the API and the URL) differs from the
number in the title. `gh issue list --milestone "<title with accent>"` can come
back empty with no error: list the issues through the API with the number,
`issues?milestone=<n>&state=all`. Right after closing or moving, the list and
the milestone counters still show the old state for a few seconds.

## Procedure

1. **Milestone.** Create: `gh api -X POST repos/<owner>/<repo>/milestones -f title=... -f description=...`,
   after looking for the exact title in `milestones?state=all`. Rename or
   close: `PATCH .../milestones/<n> -f title=... -f state=closed`. A milestone
   with no open issue gets closed.
2. **Create issues.** Body always via `--body-file` (or stdin), never inline.
   Milestone at creation: `gh issue create --milestone "<title>"`.
   - Batch: make the script idempotent (look for the exact title before
     creating) and use a high timeout. Interrupted midway? List the recent
     issues before repeating: the last one may have been created without
     returning the URL.
   - Issues that cite each other: create them all, then a second pass of
     `gh issue edit --body-file` with the numbers now known.
   - Before creating, look for an issue on the same subject, closed ones too.
3. **Dependency is native:** `gh issue edit N --add-blocked-by M`, not only in
   the text. Two issues that touch the same file get a dependency to fix the
   order.
4. **Edit an existing body.** Read with `gh issue view N --json body --jq .body`,
   check `body.count(old) == 1` before the `replace` and write with
   `--body-file`. Without the check, it replaces the wrong passage or silently
   replaces nothing.
5. **Split a milestone.** Rename the original to the first part (the internal
   number and the history of the closed ones stay with it) and create the others
   with a suffix (`20a`, `20b`...). For each issue that changes part, in one
   pass:
   - title: `[NN.k]` becomes the new code (`[20.6]` becomes `[20b.1]`);
   - body: the `#n [NN.k]` citations of the moved issues and any link to the old
     milestone now point to the new part;
   - `gh issue edit --milestone "<new title>"`.
   A closed issue keeps its title. At the end, search `\[NN\.\d+\]` in the open
   bodies: only citations of closed issues remain.
6. **Abandoned plan** (issues cite a branch, wave or step that the execution
   skipped). Measure reality (`issues?milestone=<n>&state=all` against the code
   on the remote branch), discuss with the owner and only then: close as
   `not planned` the step that does not exist, moving its done criterion to the
   issue that stays; rewrite the open bodies; rewrite the milestone description.
7. **Close.** `gh issue close N --reason completed|"not planned" --comment "..."`
   citing the PR or the commit. A duplicate gets the `duplicate` label. `Closes #N`
   from a PR in another repo does not close the issue: cite `<owner>/<repo>#N`
   and close it by hand.

## Verification

- The list of open milestones, sorted by title, matches the decided queue.
- `issues?milestone=none&state=open` (without PRs) only returns what the repo
  rule accepts without a milestone (the `daily-check` label).
- Dependencies: `gh issue list --search "is:open is:blocked"` returns only
  issues with an open blocker.
- Open bodies with no em dash, en dash or placeholder.
