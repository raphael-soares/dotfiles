import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";
import { execFile, spawnSync } from "node:child_process";
import { existsSync, readdirSync } from "node:fs";
import { dirname, extname, join, resolve } from "node:path";

export type Run = (args: string[], cwd: string) => Promise<string>;
export type State = { pending: Set<string>; rounds: number; warned: Set<string> };

const EDIT_TOOLS: Record<string, true> = { edit: true, write: true, ast_edit: true };
const CHECKED: Record<string, true> = Object.fromEntries(
  [".js", ".jsx", ".ts", ".tsx", ".mjs", ".cjs", ".mts", ".cts", ".vue", ".svelte", ".astro", ".css", ".scss", ".html", ".qml"].map(
    (ext) => [ext, true],
  ),
);
const UI: Record<string, true> = { ".tsx": true, ".jsx": true, ".vue": true, ".svelte": true };
const MAX_ROUNDS = 2;

export function createState(): State {
  return { pending: new Set(), rounds: 0, warned: new Set() };
}

export function editedPaths(input: Record<string, unknown>, cwd: string): string[] {
  const raw = Array.isArray(input.paths) ? input.paths : [input.path];
  return raw.filter((p): p is string => typeof p === "string" && p !== "").map((p) => resolve(cwd, p));
}

export async function onToolResult(
  state: State,
  toolName: string,
  input: Record<string, unknown>,
  isError: boolean,
  cwd: string,
  run: Run,
  hasOwnHook: (file: string) => boolean,
): Promise<string | undefined> {
  if (isError || !EDIT_TOOLS[toolName]) return;
  const reports: string[] = [];
  for (const file of editedPaths(input, cwd)) {
    if (!CHECKED[extname(file).toLowerCase()] || hasOwnHook(file)) continue;
    state.pending.add(file);
    const lines = (await run(["edit", file], cwd)).split("\n").filter((line) => {
      if (!/^ui-check(: .* is not installed in | failed to run: )/.test(line)) return line !== "";
      if (state.warned.has(line)) return false;
      state.warned.add(line);
      return true;
    });
    if (lines.length) reports.push(`${lines.join("\n")}\n`);
  }
  return reports.length ? reports.join("") : undefined;
}

export async function onStop(
  state: State,
  cwd: string,
  run: Run,
): Promise<{ continue: true; additionalContext: string } | undefined> {
  if (state.rounds >= MAX_ROUNDS) return;
  const files = [...state.pending];
  if (!files.some((file) => UI[extname(file).toLowerCase()])) return;
  state.pending.clear();
  const errors = await run(["types", ...files], cwd);
  if (!errors.trim() || errors.startsWith("ui-check failed to run: ")) return;
  state.rounds++;
  return { continue: true, additionalContext: `${errors}Fix these type errors before you finish.` };
}

export function onInput(state: State): void {
  state.rounds = 0;
}

// ui-check exits 0 with its report; any error means it did not run (missing node, crash, timeout).
export function commandRun(bin: string): Run {
  return (args, cwd) => {
    const { promise, resolve } = Promise.withResolvers<string>();
    execFile(bin, args, { cwd, timeout: 200_000, maxBuffer: 16 * 1024 * 1024, encoding: "utf8" }, (error, stdout, stderr) => {
      if (!error) return resolve(stdout);
      const reason = `${stderr}`.split("\n").find((line) => line.trim()) ?? error.message;
      resolve(`ui-check failed to run: ${reason.trim()}\n`);
    });
    return promise;
  };
}

const realRun = commandRun("ui-check");

// A repository that ships its own omp post hook runs its own checks.
function repoHasOwnHook(file: string): boolean {
  const top = spawnSync("git", ["-C", dirname(file), "rev-parse", "--show-toplevel"], { encoding: "utf8" });
  if (top.status !== 0) return false;
  const hooks = join(top.stdout.trim(), ".omp", "hooks", "post");
  return existsSync(hooks) && readdirSync(hooks).length > 0;
}

export default function (pi: ExtensionAPI) {
  pi.setLabel("ui check");
  const state = createState();

  pi.on("input", () => onInput(state));

  pi.on("tool_result", async (event, ctx) => {
    const input = (event.input ?? {}) as Record<string, unknown>;
    const additionalContext = await onToolResult(state, event.toolName, input, event.isError, ctx.cwd, realRun, repoHasOwnHook);
    if (additionalContext) return { additionalContext };
  });

  pi.on("session_stop", async (_event, ctx) => onStop(state, ctx.cwd, realRun));
}
