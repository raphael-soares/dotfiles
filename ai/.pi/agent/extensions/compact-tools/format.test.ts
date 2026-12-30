import assert from "node:assert/strict";
import { test } from "node:test";
import { followsTightTool, toolLine, toolParts } from "./format.ts";

const done = { done: true, isError: false };

test("successful bash shows check mark, run and the command", () => {
  assert.deepEqual(toolLine("bash", { command: "npm test" }, done), { text: "✓ run npm test", tone: "ok" });
});

test("failed tool shows a cross and the error tone", () => {
  assert.deepEqual(toolLine("bash", { command: "npm test" }, { done: true, isError: true }), {
    text: "✗ run npm test",
    tone: "error",
  });
  assert.equal(toolLine("read", { path: "missing.ts" }, { done: true, isError: true }).tone, "error");
});

test("running tool shows the running mark", () => {
  assert.equal(toolLine("bash", { command: "sleep 5" }, { done: false, isError: false }).text, "⋯ run sleep 5");
});

test("multi-line command shows only its first non-blank line", () => {
  assert.equal(toolLine("bash", { command: "\ncat <<EOF\nx\nEOF" }, done).text, "✓ run cat <<EOF");
});

test("expanded parts keep the whole multi-line command apart from the kind", () => {
  assert.deepEqual(toolParts("bash", { command: "cat <<EOF\nx\nEOF\n" }), { kind: "run", subject: "cat <<EOF\nx\nEOF" });
  assert.deepEqual(toolParts("read", { path: "a.ts" }), { kind: "read", subject: "a.ts" });
});

test("read and write show the path, preferring file_path over path", () => {
  assert.equal(toolLine("read", { path: "a/b.ts" }, done).text, "✓ read a/b.ts");
  assert.equal(toolLine("read", { file_path: "x.ts", path: "y.ts" }, done).text, "✓ read x.ts");
  assert.equal(toolLine("write", { path: "new.ts", content: "x" }, done).text, "✓ write new.ts");
  assert.equal(toolLine("edit", { path: "a.ts", edits: [] }, done).text, "✓ edit a.ts");
});

test("grep, find and ls default to the current directory", () => {
  assert.equal(toolLine("grep", { pattern: "vim", path: "src" }, done).text, "✓ grep /vim/ src");
  assert.equal(toolLine("grep", { pattern: "vim" }, done).text, "✓ grep /vim/ .");
  assert.equal(toolLine("find", { pattern: "*.ts" }, done).text, "✓ find *.ts .");
  assert.equal(toolLine("ls", {}, done).text, "✓ ls .");
});

test("a one-line tool right after another stacks without a gap", () => {
  assert.equal(followsTightTool(["other", "tight-tool"]), true);
});

test("an empty assistant turn between two tools does not break the stack", () => {
  assert.equal(followsTightTool(["tight-tool", "blank", "blank"]), true);
});

test("the first tool after text or an expanded tool keeps its gap", () => {
  assert.equal(followsTightTool(["tight-tool", "other"]), false);
  assert.equal(followsTightTool([]), false);
});

test("a single subagent launch shows its label and task", () => {
  assert.equal(
    toolLine("subagent", { agent: "scout", label: "find usages", task: "look for X\nmore" }, done).text,
    "✓ agent find usages: look for X",
  );
});

test("a parallel launch shows how many children and their names", () => {
  assert.equal(
    toolLine("subagent", { tasks: [{ agent: "scout", label: "a" }, { agent: "worker" }] }, done).text,
    "✓ agent 2x a, worker",
  );
});

test("subagent control tools show the action and the run id", () => {
  assert.equal(toolLine("subagent_status", { id: "ab12" }, done).text, "✓ agent status ab12");
});

test("todo shows the action and the item", () => {
  assert.equal(toolLine("todo", { action: "toggle", id: 3 }, done).text, "✓ todo toggle #3");
});

test("questionnaire shows the question prompts", () => {
  assert.equal(toolLine("questionnaire", { questions: [{ prompt: "Qual?" }] }, done).text, "✓ ask Qual?");
});
