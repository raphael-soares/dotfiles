---
name: writing-tests
description: Write or review an automated test that catches real bugs and survives refactoring, in any stack (Java/Spring, JS/TS, Python). Use before writing a new test, when reviewing an existing test, and when a test breaks without a bug or passes with a bug.
---

# Tests: a good test, not a brittle test

A brittle test (breaks without a bug, passes with a bug) is worse than no test:
it gives false safety and becomes a maintenance tax. This guide is about what
makes a test good, not about the mechanics of any framework.

## The rule that fixes 80% of brittleness: behavior, not implementation

Test the **what** (observable result, public contract), not the **how**
(internal steps, private fields, call order). If the implementation changes but
the behavior stays the same, the test MUST NOT break.

- Assert on the return, the final state or the observable effect, not on "called
  method X with arg Y". `verify(mock).save(...)` as the main assertion is almost
  always an implementation test in disguise.
- Do not touch privates, internal fields or the chosen data structure. Test
  `lista.get(0) == 5`, never `lista._items instanceof ArrayList`.
- Mock only at the boundary (I/O, network, clock, randomness, external service).
  If the test mocks everything, it tests the mocks, not the code.

## Structure: Arrange, Act, Assert

Three visible blocks, separated by a blank line: set up the scenario, run the
action, verify the result. A giant Arrange, or one with logic (loop, if), is a
sign of a test doing too much. A builder or fixture for test data, not hand
assembly in every test.

## One logical assertion per test

A test validates one behavior. It may have several `assert`s as long as they
describe the same thing (fields of the same returned object). Do not mix happy
path, error and edge in the same test. When it breaks, the name alone says what
regressed.

## What to test: the paths that matter, not lines

Per use case or requirement:

- **Happy path:** the normal flow works.
- **Edge cases:** 0, null, empty, limit, duplicate, negative.
- **Error cases:** what happens when it goes wrong (the right exception,
  message, rollback).

Do not test a trivial getter/setter, dumb DTO mapping or framework behavior.
Coverage is a consequence of testing requirements, not the goal: 60% of good
tests is worth more than 90% of brittle ones.

## The name describes input and expected behavior

`aplicaDescontoQuandoClienteVip()`, `deveRejeitarDivisaoPorZero()`. Never
`test1`, `testOk`, `testPreco`.

## Independent tests

Each test runs alone and in any order. No shared mutable state, no depending on
another having run first. Global state (database, static, singleton) resets in
setup/teardown.

## Signs of a bad test

- An assertion on a private, a trivial getter or an internal structure.
- `verify(...)` of an internal call as the central assertion.
- Mocking everything, including what is being tested.
- Several asserts of unrelated scenarios in the same test.
- Flaky: usually time, order or shared state. It is a bug in the test: fix it or
  delete it, do not ignore it.
- A huge Arrange with data the test does not use.
- A generic name that does not say what it validates.

## Sanity test (mental mutation)

After writing: "if I break the rule this test covers, does it fail?" If it does
not fail, the test is decorative. Adjust until a real behavior change breaks the
test and a pure refactor does not.
