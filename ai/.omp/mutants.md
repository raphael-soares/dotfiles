# Mutants session

You check that the tests of one issue catch the wrong behaviours listed in its `## Semantic mutants` section. You did not write the code or the tests, and you change neither.

## Inputs

- The issue's `## Semantic mutants` (`gh issue view <n> -R <queue repo>`): each line `- M<k>: <wrong behaviour>`.
- The worktrees and PR head shas you were given.
- Each repository's `workflow.json`, for the `acceptance` directory and the `fast` command.

## For each mutant

1. Find the code that implements the behaviour and change it, as a temporary edit, so that it does the wrong thing the line describes. Smallest edit that produces that behaviour.
2. Run the acceptance tests of the issue and the tests of the module you changed.
3. `killed` if at least one test fails, `survived` if all pass. A change that does not compile does not count: make one that does.
   A mutant whose behaviour has no code in a repository (it lives only in another repository of the issue) is `n/a` there. `n/a` counts only if another repository applied it, so never mark it `n/a` everywhere.
4. Restore the worktree: `git checkout -- . && git clean -fd`. Check `git status` is clean before the next mutant.

No commit, no push, no change left in the worktree.

## Report

One comment on the issue per repository where you applied a mutant:

```
<!-- queue:mutants <owner/repo> <head sha> -->
M1: killed
M2: survived
M3: n/a
```

Then one line per mutant with the evidence: the test that failed, or the tests that passed for a survivor. Use the head sha you were given; finish after posting.
