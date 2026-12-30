import { spawnSync } from "node:child_process";
import { homedir } from "node:os";
import { basename, resolve } from "node:path";

export type Sh = (args: string[], cwd: string) => { code: number; out: string };

const PROTECTED_BRANCHES = new Set(["dev", "main", "master"]);
const MSG_WAIT =
  "Do not wait for CI in a loop or with --watch: use `pr-watch <owner/repo> <pr>` in a single call; in a queue session, finish.";

function tokenize(text: string): string[][] {
  const segments: string[][] = [];
  let tokens: string[] = [];
  let current = "";
  let hasToken = false;
  let quote: string | null = null;
  const closeToken = () => {
    if (hasToken) tokens.push(current);
    current = "";
    hasToken = false;
  };
  const closeSegment = () => {
    closeToken();
    if (tokens.length > 0) segments.push(tokens);
    tokens = [];
  };
  for (let i = 0; i < text.length; i++) {
    const c = text[i];
    if (quote) {
      if (c === quote) quote = null;
      else if (c === "\\" && quote === '"' && i + 1 < text.length) current += text[++i];
      else current += c;
      continue;
    }
    if (c === "'" || c === '"') {
      quote = c;
      hasToken = true;
    } else if (c === "\\" && i + 1 < text.length) {
      current += text[++i];
      hasToken = true;
    } else if (c === " " || c === "\t") {
      closeToken();
    } else if (c === "\n" || c === ";" || c === "&" || c === "|") {
      closeSegment();
    } else {
      current += c;
      hasToken = true;
    }
  }
  closeSegment();
  return segments;
}

function subcommand(args: string[]): { sub: string | undefined; rest: string[] } {
  for (let i = 0; i < args.length; i++) {
    const a = args[i];
    if (a === "-C" || a === "-c") i++;
    else if (!a.startsWith("-")) return { sub: a, rest: args.slice(i + 1) };
  }
  return { sub: undefined, rest: [] };
}

function positionals(args: string[], withValue: Set<string>): string[] {
  const out: string[] = [];
  for (let i = 0; i < args.length; i++) {
    const a = args[i];
    if (withValue.has(a)) i++;
    else if (!a.startsWith("-")) out.push(a);
  }
  return out;
}

function valueOf(args: string[], ...names: string[]): string | undefined {
  for (let i = 0; i < args.length; i++) {
    for (const n of names) {
      if (args[i] === n) return args[i + 1];
      if (args[i].startsWith(`${n}=`)) return args[i].slice(n.length + 1);
    }
  }
  return undefined;
}

function refspecTarget(refspec: string, current: () => string): string {
  let r = refspec.replace(/^\+/, "");
  if (r.includes(":")) r = r.slice(r.lastIndexOf(":") + 1);
  r = r.replace(/^refs\/heads\//, "");
  return r === "HEAD" ? current() : r;
}

function pushRule(args: string[], dir: string, sh: Sh): string | undefined {
  const { sub, rest } = subcommand(args);
  if (sub !== "push") return;
  const current = () => sh(["git", "rev-parse", "--abbrev-ref", "HEAD"], dir).out.trim();
  const pos = positionals(rest, new Set(["-o", "--push-option", "--repo", "--receive-pack", "--exec"]));
  const refspecs = pos.slice(1);
  const targets = refspecs.length > 0 ? refspecs.map((r) => refspecTarget(r, current)) : [current()];
  const target = targets.find((d) => PROTECTED_BRANCHES.has(d));
  if (target) {
    return `Direct push to \`${target}\` is refused. Push your working branch and open a PR.`;
  }
}

function noVerifyRule(args: string[]): string | undefined {
  const { sub } = subcommand(args);
  if ((sub === "commit" || sub === "push" || sub === "merge") && args.includes("--no-verify")) {
    return "`--no-verify` is refused: fix what the hook reports. If the hook is wrong, ask the owner.";
  }
}

const MERGE_VALUE_FLAGS = new Set([
  "-R",
  "--repo",
  "-b",
  "--body",
  "-F",
  "--body-file",
  "-t",
  "--subject",
  "-A",
  "--author-email",
  "--match-head-commit",
]);

function checkPassed(c: Record<string, unknown>): boolean {
  if (typeof c.conclusion === "string" && c.conclusion !== "") {
    return ["SUCCESS", "SKIPPED", "NEUTRAL"].includes(c.conclusion.toUpperCase());
  }
  if (typeof c.state === "string") return c.state.toUpperCase() === "SUCCESS";
  return false;
}

function mergeRule(args: string[], dir: string, sh: Sh): string | undefined {
  try {
    const selector = positionals(args, MERGE_VALUE_FLAGS)[0];
    const repoArg = valueOf(args, "-R", "--repo");
    const query = sh(
      [
        "gh",
        "pr",
        "view",
        ...(selector ? [selector] : []),
        ...(repoArg ? ["-R", repoArg] : []),
        "--json",
        "url,baseRefName,statusCheckRollup,labels",
      ],
      dir,
    );
    if (query.code !== 0) {
      return "Could not query the PR before merging, so the merge is blocked. Check the CI or leave it to the owner.";
    }
    const pr = JSON.parse(query.out);
    const labels: { name?: string }[] = pr.labels ?? [];
    if (labels.some((l) => l.name === "owner-review")) {
      return "The PR is labelled `owner-review`: it changes frozen acceptance scenarios. Only the owner merges it or removes the label.";
    }
    const base: string = pr.baseRefName;
    const repo = /^https?:\/\/[^/]+\/([^/]+\/[^/]+)\/pull\//.exec(pr.url)?.[1];
    if (!repo || !base) throw new Error("PR without url or base");

    let production: string[] = ["main", "master"];
    const workflow = sh(["gh", "api", `repos/${repo}/contents/workflow.json?ref=${encodeURIComponent(base)}`], dir);
    if (workflow.code === 0) {
      const content = JSON.parse(workflow.out).content;
      const prod = JSON.parse(Buffer.from(String(content), "base64").toString("utf8")).production;
      production = typeof prod === "string" && prod !== "" ? [prod] : [];
    }

    if (production.includes(base)) {
      return `The base \`${base}\` is a production branch: the merge belongs to the owner.`;
    }
    const checks: Record<string, unknown>[] = pr.statusCheckRollup ?? [];
    if (checks.length === 0) return "The PR has no checks: the CI has not run.";
    if (!checks.every(checkPassed)) {
      return "The PR is missing green checks: wait for the CI (`pr-watch <owner/repo> <pr>`) before merging.";
    }
  } catch (e) {
    return `Failed to evaluate the PR before merging (${(e as Error).message}), so the merge is blocked.`;
  }
}

function ghRule(args: string[], dir: string, sh: Sh): string | undefined {
  const { sub, rest } = subcommand(args);
  const other = rest.find((a) => !a.startsWith("-"));
  if (sub === "pr" && other === "merge") {
    const afterMerge = rest.slice(rest.indexOf("merge") + 1);
    if (afterMerge.includes("--admin")) {
      return "`gh pr merge --admin` is refused: wait for the CI to turn green.";
    }
    return mergeRule(afterMerge, dir, sh);
  }
  if (sub === "run" && other === "watch") return MSG_WAIT;
  if (sub === "pr" && other === "checks" && rest.some((a) => a === "--watch" || a.startsWith("--watch="))) {
    return MSG_WAIT;
  }
}

const MAVEN_GOALS = new Set(["test", "verify", "package", "install"]);
const MAVEN_SCOPE = /^-Dtest=|^-Dit\.test=|^-Dgroups=|^-DskipTests|^-Dmaven\.test\.skip|pitest/;

function mavenRule(args: string[], dir: string, sh: Sh): string | undefined {
  if (!args.some((a) => MAVEN_GOALS.has(a))) return;
  if (args.some((a) => MAVEN_SCOPE.test(a))) return;
  const top = sh(["git", "rev-parse", "--show-toplevel"], dir);
  if (top.code !== 0) return;
  const root = top.out.trim();
  if (root === "" || sh(["test", "-f", `${root}/scripts/gate`], dir).code !== 0) return;
  return "Unfiltered Maven runs the whole suite: use `scripts/gate --only test` or `-Dtest=<Class>`. The whole suite runs in CI.";
}

function analyze(tokens: string[], dir: string, sh: Sh, depth: number): string | undefined {
  for (let i = 0; i < tokens.length; i++) {
    const name = basename(tokens[i]);
    const args = tokens.slice(i + 1);
    let reason: string | undefined;
    if (name === "git") reason = noVerifyRule(args) ?? pushRule(args, dir, sh);
    else if (name === "gh") reason = ghRule(args, dir, sh);
    else if (name === "mvnw" || name === "mvn") reason = mavenRule(args, dir, sh);
    if (reason) return reason;
    if (depth < 2 && /\s/.test(tokens[i]) && (tokens[i - 1] === "-c" || tokens[i - 1] === "eval")) {
      for (const seg of tokenize(tokens[i])) {
        const m = analyze(seg, dir, sh, depth + 1);
        if (m) return m;
      }
    }
  }
}

function effectiveDir(command: string, cwd: string): string {
  const m = /(?:^|[\s;&|])cd\s+("[^"]+"|'[^']+'|[^\s;&|]+)\s*&&/.exec(command);
  if (!m) return cwd;
  let target = m[1].replace(/^["']|["']$/g, "");
  if (target === "~" || target.startsWith("~/")) target = homedir() + target.slice(1);
  return resolve(cwd, target);
}

export function decide(command: string, cwd: string, sh: Sh): string | undefined {
  if (
    /\b(while|until|for)\b/.test(command) &&
    /\bsleep\b/.test(command) &&
    /\bgh\s+(run|pr|api|workflow)\b/.test(command)
  ) {
    return MSG_WAIT;
  }
  try {
    const dir = effectiveDir(command, cwd);
    for (const tokens of tokenize(command)) {
      const reason = analyze(tokens, dir, sh, 0);
      if (reason) return reason;
    }
  } catch {
    return;
  }
}

// omp passes ctx.agent; Pi has no agent field and runs subagents without UI.
export type Context = {
  hasUI: boolean;
  agent?: { kind: string };
  ui: { confirm(title: string, message: string): Promise<boolean> };
};

export async function evaluate(command: string, cwd: string, sh: Sh, ctx: Context): Promise<string | undefined> {
  const reason = decide(command, cwd, sh);
  if (!reason) return;
  if (!ctx.hasUI || (ctx.agent && ctx.agent.kind !== "main")) return reason;
  const allowed = await ctx.ui.confirm("Workflow lock", `${reason}\n\nCommand: ${command}\n\nAllow this once?`);
  return allowed ? undefined : `${reason} The owner refused to allow it.`;
}

function realSh(args: string[], cwd: string): { code: number; out: string } {
  const r = spawnSync(args[0], args.slice(1), { cwd, encoding: "utf8", timeout: 10_000 });
  return { code: r.status ?? 1, out: r.stdout ?? "" };
}

type ToolCall = { toolName: string; input: Record<string, unknown> };
type GateHost = {
  on(event: "tool_call", handler: (event: ToolCall, ctx: Context & { cwd: string }) => Promise<{ block: true; reason: string } | undefined>): void;
};

export function installGate(pi: GateHost) {
  pi.on("tool_call", async (event, ctx) => {
    if (event.toolName !== "bash") return;
    const command = event.input.command;
    if (typeof command !== "string" || command.trim() === "") return;
    const reason = await evaluate(command, ctx.cwd, realSh, ctx);
    if (reason) return { block: true, reason };
  });
}
