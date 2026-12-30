import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { installGate } from "../../../lib/gate-workflow.ts";

// RPC mode (hidden subagents) reports hasUI=true, so only the TUI may ask the owner.
export default function (pi: ExtensionAPI) {
  installGate({
    on: (event, handler) =>
      pi.on(event, (call, ctx) => handler(call, { cwd: ctx.cwd, ui: ctx.ui, hasUI: ctx.hasUI && ctx.mode === "tui" })),
  });
}
