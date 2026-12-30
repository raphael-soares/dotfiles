import { createRequire } from "node:module";
import { join } from "node:path";
import { type ExtensionAPI, getAgentDir } from "@earendil-works/pi-coding-agent";

// Foreground subagents load no ambient extensions, so the gate and rtk
// must be registered as required child extensions (pi-subagents docs/agents.md,
// "Keep a guard in every child"). pi-subagents lives in the agent dir, so it is
// imported by resolved path. Fails closed: no registration, no launches.
export default function (pi: ExtensionAPI) {
	const modules = join(getAgentDir(), "npm/node_modules");
	const extensions = [
		{ id: "gate", path: join(import.meta.dirname, "gate-workflow.ts") },
		{ id: "rtk", path: join(import.meta.dirname, "rtk-rewrite.ts") },
	];
	let registration: { dispose(): void } | undefined;
	let failure: string | undefined;
	pi.on("session_start", async (_event, ctx) => {
		try {
			const api = createRequire(join(modules, "pi-subagents/package.json")).resolve("pi-subagents/required-child-extensions");
			const { registerRequiredChildExtensions } = await import(api);
			registration?.dispose();
			registration = registerRequiredChildExtensions({ sessionId: ctx.sessionManager.getSessionId(), extensions });
			failure = undefined;
		} catch (error) {
			failure = `Child extensions not registered: ${(error as Error).message}. Fix it and restart Pi.`;
			throw error;
		}
	});
	const launches: Record<string, true> = { subagent: true, subagent_workflow: true, subagent_resume: true };
	pi.on("tool_call", (event) => (failure && launches[event.toolName] ? { block: true, reason: failure } : undefined));
	pi.on("session_shutdown", () => registration?.dispose());
}
