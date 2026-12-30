import type { ExtensionAPI, Theme, ToolRenderers } from "@earendil-works/pi-coding-agent";
import { type Component, Container, Text, truncateToWidth, visibleWidth, wrapTextWithAnsi } from "@earendil-works/pi-tui";
import { stackTightTools } from "./tight.ts";
import { COMPACT_TOOLS, type CompactTool, ICON, type LineParts, type Tone, toneOf, toolLine, toolParts } from "./format.ts";

const COMPACT = new Set<string>(COMPACT_TOOLS);
const FRAME_SIDES = 4;

type RenderCall = NonNullable<ToolRenderers["renderCall"]>;
type RenderResult = NonNullable<ToolRenderers["renderResult"]>;
type CallContext = Parameters<RenderCall>[2];

interface CompactState {
  line?: OneLine;
  callFrame?: CallFrame;
  resultFrame?: ResultFrame;
  finished?: boolean;
  originalResult?: Component;
}

interface Look {
  tone: Tone;
  theme: Theme;
  pad: number;
}

// Pi themes have no muted red token, so the error red is faded with SGR dim.
function paint(text: string, tone: Tone, theme: Theme): string {
  if (tone === "error") return `\x1b[2m${theme.fg("error", text)}\x1b[22m`;
  return theme.fg("dim", text);
}

function innerWidth(width: number, pad: number): number {
  return Math.max(1, width - pad - FRAME_SIDES);
}

function framedRow(line: string, inner: number, look: Look): string {
  const body = truncateToWidth(line, inner, "…");
  const fill = " ".repeat(Math.max(0, inner - visibleWidth(body)));
  const side = (text: string) => paint(text, look.tone, look.theme);
  return " ".repeat(look.pad) + side("│ ") + body + fill + side(" │");
}

function rule(left: string, right: string, inner: number, look: Look, label = ""): string {
  const head = label ? `${left}─ ${label} ` : left;
  const dashes = "─".repeat(Math.max(0, inner + FRAME_SIDES - visibleWidth(head) - 1));
  return " ".repeat(look.pad) + paint(head + dashes + right, look.tone, look.theme);
}

class OneLine implements Component {
  private parts: LineParts = { text: "", tone: "running" };
  private look: Look | undefined;

  set(parts: LineParts, look: Look): void {
    this.parts = parts;
    this.look = look;
  }

  invalidate(): void {}

  render(width: number): string[] {
    if (!this.look) return [];
    const line = truncateToWidth(" ".repeat(this.look.pad) + this.parts.text, width, "…");
    return [paint(line, this.parts.tone, this.look.theme)];
  }
}

class CallFrame implements Component {
  private label = "";
  private subject = "";
  private look: Look | undefined;

  set(label: string, subject: string, look: Look): void {
    this.label = label;
    this.subject = subject;
    this.look = look;
  }

  invalidate(): void {}

  render(width: number): string[] {
    const look = this.look;
    if (!look) return [];
    const inner = innerWidth(width, look.pad);
    const rows = this.subject.split("\n").flatMap((line) => wrapTextWithAnsi(line, inner));
    return [rule("╭", "╮", inner, look, this.label), ...rows.map((row) => framedRow(row, inner, look))];
  }
}

class ResultFrame implements Component {
  private body: Component | undefined;
  private look: Look | undefined;

  set(body: Component, look: Look): void {
    this.body = body;
    this.look = look;
  }

  invalidate(): void {
    this.body?.invalidate();
  }

  render(width: number): string[] {
    const look = this.look;
    if (!look || !this.body) return [];
    const inner = innerWidth(width, look.pad);
    const rows = this.body.render(inner).map((row) => framedRow(row, inner, look));
    return [rule("├", "┤", inner, look), ...rows, rule("╰", "╯", inner, look)];
  }
}

function compactState(ctx: CallContext): CompactState {
  const shared = ctx.state as { compact?: CompactState };
  shared.compact ??= {};
  return shared.compact;
}

function lookOf(ctx: CallContext, state: CompactState, theme: Theme): Look {
  const done = state.finished === true || ctx.durationMs !== undefined || ctx.isError;
  return { tone: toneOf({ done, isError: ctx.isError }), theme, pad: ctx.outputPad };
}

function collapsed(tool: CompactTool, args: unknown, ctx: CallContext, theme: Theme, state: CompactState): OneLine {
  const look = lookOf(ctx, state, theme);
  const parts = toolLine(tool, args as Record<string, unknown>, { done: look.tone !== "running", isError: ctx.isError });
  state.line ??= new OneLine();
  state.line.set(parts, look);
  return state.line;
}

function expandedCall(tool: CompactTool, args: unknown, ctx: CallContext, theme: Theme, state: CompactState): CallFrame {
  const look = lookOf(ctx, state, theme);
  const { kind, subject } = toolParts(tool, args as Record<string, unknown>);
  state.callFrame ??= new CallFrame();
  state.callFrame.set(`${ICON[look.tone]} ${kind}`, subject, look);
  return state.callFrame;
}

function resultText(result: { content?: unknown }): string {
  if (!Array.isArray(result.content)) return "";
  return result.content
    .map((part) => (part && typeof part === "object" && "text" in part ? String(part.text) : ""))
    .join("\n");
}

function compactRenderers(tool: CompactTool, next: () => ToolRenderers | undefined): ToolRenderers {
  const renderCall: RenderCall = (args, theme, ctx) => {
    const state = compactState(ctx);
    if (ctx.expanded) return expandedCall(tool, args, ctx, theme, state);
    return collapsed(tool, args, ctx, theme, state);
  };

  const renderResult: RenderResult = (result, options, theme, ctx) => {
    const state = compactState(ctx);
    if (!options.isPartial) state.finished = true;
    if (options.expanded) {
      const original =
        next()?.renderResult?.(result, options, theme, { ...ctx, lastComponent: state.originalResult }) ??
        new Text(theme.fg("toolOutput", resultText(result)), 0, 0);
      state.originalResult = original;
      expandedCall(tool, ctx.args, ctx, theme, state);
      state.resultFrame ??= new ResultFrame();
      state.resultFrame.set(original, lookOf(ctx, state, theme));
      return state.resultFrame;
    }
    collapsed(tool, ctx.args, ctx, theme, state);
    return new Container();
  };

  return { renderShell: "self", renderCall, renderResult };
}

export default function (pi: ExtensionAPI) {
  stackTightTools(COMPACT);
  pi.registerToolRenderer((toolName, next) => {
    if (!COMPACT.has(toolName)) return next();
    return compactRenderers(toolName as CompactTool, next);
  });
}
