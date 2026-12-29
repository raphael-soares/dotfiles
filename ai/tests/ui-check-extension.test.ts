import assert from "node:assert/strict";
import { test } from "node:test";
import { commandRun, createState, onInput, onStop, onToolResult, type Run } from "../.omp/agent/extensions/ui-check.ts";

const CWD = "/repo";
const REPORT = "ui-check: src/a.tsx: 1 problem(s) on lines you wrote\nsrc/a.tsx:2 r: m\n";
const TYPES = "ui-check: type errors in files you edited: 1\nsrc/a.tsx:3 TS2322: bad\n";

function recorder(output: (args: string[]) => string = () => "") {
  const calls: string[][] = [];
  const run: Run = async (args) => {
    calls.push(args);
    return output(args);
  };
  return { calls, run };
}

const noHook = () => false;

test("an edit returns the ui-check report as context", async () => {
  const state = createState();
  const { calls, run } = recorder(() => REPORT);

  const context = await onToolResult(state, "edit", { path: "src/a.tsx" }, false, CWD, run, noHook);

  assert.equal(context, REPORT);
  assert.deepEqual(calls, [["edit", "/repo/src/a.tsx"]]);
});

test("every path of a multi-file edit is checked", async () => {
  const state = createState();
  const { calls, run } = recorder();

  await onToolResult(state, "ast_edit", { paths: ["/repo/a.tsx", "/repo/b.vue"] }, false, CWD, run, noHook);

  assert.deepEqual(calls, [
    ["edit", "/repo/a.tsx"],
    ["edit", "/repo/b.vue"],
  ]);
});

test("a failed edit, another tool or a file ui-check does not handle runs nothing", async () => {
  const state = createState();
  const { calls, run } = recorder(() => REPORT);

  const results = [
    await onToolResult(state, "edit", { path: "a.tsx" }, true, CWD, run, noHook),
    await onToolResult(state, "read", { path: "a.tsx" }, false, CWD, run, noHook),
    await onToolResult(state, "write", { path: "notes.md" }, false, CWD, run, noHook),
  ];

  assert.deepEqual(results, [undefined, undefined, undefined]);
  assert.deepEqual(calls, []);
});

test("a repository with its own omp post hook is left to it", async () => {
  const state = createState();
  const { calls, run } = recorder(() => REPORT);

  const context = await onToolResult(state, "write", { path: "a.tsx" }, false, CWD, run, () => true);
  const stop = await onStop(state, CWD, run);

  assert.equal(context, undefined);
  assert.equal(stop, undefined);
  assert.deepEqual(calls, []);
});

test("the not installed line shows once per root", async () => {
  const state = createState();
  const missing = "ui-check: ESLint is not installed in /repo: run npm ci\n";
  const { run } = recorder(() => missing);

  const first = await onToolResult(state, "write", { path: "a.tsx" }, false, CWD, run, noHook);
  const second = await onToolResult(state, "write", { path: "b.tsx" }, false, CWD, run, noHook);

  assert.equal(first, missing);
  assert.equal(second, undefined);
});

test("stop type checks only when a UI file was edited", async () => {
  const state = createState();
  const { calls, run } = recorder((args) => (args[0] === "types" ? TYPES : ""));

  await onToolResult(state, "write", { path: "src/util.ts" }, false, CWD, run, noHook);
  const beforeUi = await onStop(state, CWD, run);
  await onToolResult(state, "write", { path: "src/a.tsx" }, false, CWD, run, noHook);
  const afterUi = await onStop(state, CWD, run);

  assert.equal(beforeUi, undefined);
  assert.equal(afterUi?.continue, true);
  assert.match(afterUi?.additionalContext ?? "", /TS2322/);
  assert.deepEqual(calls.at(-1), ["types", "/repo/src/util.ts", "/repo/src/a.tsx"]);
});

test("stop continues at most twice per prompt", async () => {
  const state = createState();
  const { run } = recorder((args) => (args[0] === "types" ? TYPES : ""));
  const editAndStop = async () => {
    await onToolResult(state, "write", { path: "a.tsx" }, false, CWD, run, noHook);
    return onStop(state, CWD, run);
  };

  const rounds = [await editAndStop(), await editAndStop(), await editAndStop()];
  onInput(state);
  const afterNewPrompt = await editAndStop();

  assert.deepEqual(
    rounds.map((r) => r?.continue),
    [true, true, undefined],
  );
  assert.equal(afterNewPrompt?.continue, true);
});

test("a follow-up that edits no UI file lets the session stop without another check", async () => {
  const state = createState();
  const { calls, run } = recorder((args) => (args[0] === "types" ? TYPES : ""));
  await onToolResult(state, "write", { path: "a.tsx" }, false, CWD, run, noHook);
  await onStop(state, CWD, run);
  const callsAfterFirstStop = calls.length;

  const second = await onStop(state, CWD, run);

  assert.equal(second, undefined);
  assert.equal(calls.length, callsAfterFirstStop);
});

test("a clean type check lets the session stop", async () => {
  const state = createState();
  const { run } = recorder();
  await onToolResult(state, "write", { path: "a.tsx" }, false, CWD, run, noHook);

  assert.equal(await onStop(state, CWD, run), undefined);
});

test("a ui-check that cannot run says so once, and does not hold the session at stop", async () => {
  const state = createState();
  const run = commandRun("/nonexistent/ui-check");

  const first = await onToolResult(state, "write", { path: "a.tsx" }, false, "/", run, noHook);
  const second = await onToolResult(state, "write", { path: "b.tsx" }, false, "/", run, noHook);
  const stop = await onStop(state, "/", run);

  assert.match(first ?? "", /^ui-check failed to run: /);
  assert.equal(second, undefined);
  assert.equal(stop, undefined);
});
