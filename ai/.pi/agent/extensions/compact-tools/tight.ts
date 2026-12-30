import { ToolExecutionComponent } from "@earendil-works/pi-coding-agent";
import { type Component, Container, type TuiMouseEvent } from "@earendil-works/pi-tui";
import { followsTightTool, type Sibling } from "./format.ts";

type ToolView = Component & {
  toolName: string;
  expanded: boolean;
  handleMouse?(event: TuiMouseEvent): unknown;
};

const INSTALLED = Symbol.for("dotfiles.compact-tools.tight");
const parents = new WeakMap<Component, Container>();
const trimmedLines = new WeakMap<Component, { source: string[]; lines: string[] }>();
const trimmed = new WeakSet<Component>();

function isTight(component: Component, compact: Set<string>): boolean {
  const tool = component as ToolView;
  return component instanceof ToolExecutionComponent && compact.has(tool.toolName) && !tool.expanded;
}

// Siblings render through the unpatched render: the patched one inspects its own
// siblings, and recursing through it grows exponentially with consecutive tools.
function siblingKind(component: Component, width: number, compact: Set<string>, render: RenderFn): Sibling {
  const lines = component instanceof ToolExecutionComponent ? render.call(component, width) : component.render(width);
  if (lines.length === 0) return "blank";
  return isTight(component, compact) ? "tight-tool" : "other";
}

type RenderFn = (this: Component, width: number) => string[];

// Pi puts a blank Spacer above every tool block and has no setting for it. Consecutive
// one-line tools drop it so they stack; the first tool after text keeps its gap.
// If Pi renames ToolExecutionComponent.render or the spacer, tools render as stock Pi.
export function stackTightTools(compact: Set<string>): void {
  const proto = ToolExecutionComponent.prototype as unknown as Record<PropertyKey, unknown> & ToolView;
  const containerProto = Container.prototype as unknown as Record<PropertyKey, unknown>;
  const render = proto.render as RenderFn;
  const handleMouse = proto.handleMouse;
  const addChild = containerProto.addChild;
  if (proto[INSTALLED] || typeof render !== "function" || typeof addChild !== "function") return;
  proto[INSTALLED] = true;

  containerProto.addChild = function (this: Container, child: Component) {
    parents.set(child, this);
    return (addChild as (c: Component) => void).call(this, child);
  };

  proto.render = function (this: ToolView, width: number) {
    const lines = render.call(this, width);
    trimmed.delete(this);
    if (lines[0] !== "" || !isTight(this, compact)) return lines;
    const siblings = parents.get(this)?.children ?? [];
    const before = siblings.slice(0, siblings.indexOf(this)).slice(-8);
    if (!followsTightTool(before.map((s) => siblingKind(s, width, compact, render)))) return lines;
    const cached = trimmedLines.get(this);
    const next = cached?.source === lines ? cached : { source: lines, lines: lines.slice(1) };
    trimmedLines.set(this, next);
    trimmed.add(this);
    return next.lines;
  };

  if (typeof handleMouse === "function") {
    proto.handleMouse = function (this: ToolView, event: TuiMouseEvent) {
      const shifted = trimmed.has(this) ? { ...event, y: event.y + 1, height: event.height + 1 } : event;
      return handleMouse.call(this, shifted);
    };
  }
}
