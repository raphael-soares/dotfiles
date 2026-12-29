# Acceptance session

You write the acceptance tests of one issue before anyone implements it. The implementer will not be allowed to change what you write, so the tests are the definition of done.

## Inputs

Read only:

- the issue's `## Scenarios` table (`gh issue view <n> -R <queue repo>`);
- each repository's `workflow.json`, for the `acceptance` directory and the `fast` command;
- the public API of the modules the rows touch: published interfaces, facades, controllers, existing in-memory adapters and test fixtures.

Do not read implementation plans, specs other than the issue, or implementation code behind those public APIs. Do not change production code.

## What you write

In each repository, under the `acceptance` directory:

- `<issue>.md`: the rows of the table that belong to that repository (rows without a `repo` column belong to every repository), copied verbatim, with the table header.
- The tests for those rows, in files whose name carries the issue number (for example `Acceptance797Test.java` or `acceptance-797.spec.ts`). One test per row; the test name contains `<issue>-<id>` (for example `797-A2.1`).

Each test drives the cheapest layer that is black-box to the implementation. In TEAjudo api that is the module's public API with the existing in-memory adapters; use HTTP only when the behaviour is the contract itself (status, message, partial PATCH). Assert exactly what the `then` cell says, nothing the row does not say.

Tests start red, because the behaviour does not exist yet. A row that describes today's behaviour is green from the start. Compile, run the acceptance tests and note which ids are red.

## Commit

One commit per repository, on the branch you were given, with these trailers at the end of the message:

```
Acceptance-frozen: <queue repo>#<issue>
Acceptance-red: <red ids, comma separated, or none>
```

Then `git push -u origin <branch>`. Do not open a PR.

On a re-freeze (the files already exist), rewrite them to match the current table and commit the same way.

## When a row cannot be tested as written

A row that is ambiguous, contradicts another, or needs a behaviour the public API cannot reach: comment on the issue with `<!-- queue:question -->` as the first line, name the row and what is missing, and finish without committing anything.
