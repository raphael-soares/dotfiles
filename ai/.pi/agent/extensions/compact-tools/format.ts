export type Tone = "running" | "ok" | "error";

export interface LineParts {
  text: string;
  tone: Tone;
}

export const COMPACT_TOOLS = [
  "bash",
  "read",
  "write",
  "edit",
  "grep",
  "find",
  "ls",
  "todo",
  "web_search",
  "questionnaire",
  "contact_supervisor",
  "subagent",
  "subagent_wait",
  "subagent_status",
  "subagent_steer",
  "subagent_resume",
  "subagent_stop",
  "subagent_reply",
  "subagent_workflow",
  "subagent_agents",
] as const;
export type CompactTool = (typeof COMPACT_TOOLS)[number];

export interface ToolStatus {
  done: boolean;
  isError: boolean;
}

export interface ToolParts {
  kind: string;
  subject: string;
}

export const ICON: Record<Tone, string> = { running: "⋯", ok: "✓", error: "✗" };

function text(value: unknown): string {
  return typeof value === "string" ? value : "";
}

function firstLine(command: string): string {
  return (command.split("\n").find((line) => line.trim() !== "") ?? "").trim();
}

export function toolParts(tool: CompactTool, args: Record<string, unknown>): ToolParts {
  const file = text(args.file_path) || text(args.path);
  const dir = text(args.path) || ".";
  switch (tool) {
    case "bash":
      return { kind: "run", subject: text(args.command).replace(/^\s*\n|\s+$/g, "") };
    case "read":
    case "write":
    case "edit":
      return { kind: tool, subject: file };
    case "grep":
      return { kind: tool, subject: `/${text(args.pattern)}/ ${dir}` };
    case "find":
      return { kind: tool, subject: `${text(args.pattern)} ${dir}` };
    case "ls":
      return { kind: tool, subject: dir };
    case "todo":
      return { kind: tool, subject: [text(args.action), text(args.text) || idOf(args.id)].filter(Boolean).join(" ") };
    case "web_search":
      return { kind: "search", subject: text(args.query) };
    case "questionnaire":
      return { kind: "ask", subject: questionPrompts(args.questions) };
    case "contact_supervisor":
      return { kind: "supervisor", subject: [text(args.reason), text(args.message)].filter(Boolean).join(" ") };
    case "subagent":
      return { kind: "agent", subject: launchSubject(args) };
    case "subagent_workflow":
      return { kind: "workflow", subject: text(args.name) || text(args.file) || text(args.script) };
    default:
      return { kind: `agent ${tool.slice("subagent_".length)}`, subject: idOf(args.id) || idOf(args.replyTo) || text(args.agent) };
  }
}

function idOf(value: unknown): string {
  return typeof value === "number" ? `#${value}` : text(value);
}

function questionPrompts(questions: unknown): string {
  if (!Array.isArray(questions)) return "";
  return questions.map((q) => text((q as { prompt?: unknown })?.prompt)).filter(Boolean).join(" | ");
}

function launchSubject(args: Record<string, unknown>): string {
  if (Array.isArray(args.tasks)) {
    const names = args.tasks.map((t) => text((t as { label?: unknown })?.label) || text((t as { agent?: unknown })?.agent));
    return `${args.tasks.length}x ${names.filter(Boolean).join(", ")}`;
  }
  const who = text(args.label) || text(args.agent);
  return [who, text(args.task)].filter(Boolean).join(": ");
}

export function toneOf(status: ToolStatus): Tone {
  return status.isError ? "error" : status.done ? "ok" : "running";
}

export function toolLine(tool: CompactTool, args: Record<string, unknown>, status: ToolStatus): LineParts {
  const tone = toneOf(status);
  const { kind, subject } = toolParts(tool, args);
  return { text: `${ICON[tone]} ${kind} ${firstLine(subject)}`, tone };
}

export type Sibling = "tight-tool" | "other" | "blank";

export function followsTightTool(before: Sibling[]): boolean {
  for (let index = before.length - 1; index >= 0; index--) {
    if (before[index] !== "blank") return before[index] === "tight-tool";
  }
  return false;
}
