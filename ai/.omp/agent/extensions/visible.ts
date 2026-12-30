import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";
import { DESCRIPTION, runVisible } from "../../../lib/visible.ts";

export default function (pi: ExtensionAPI) {
	pi.setLabel("visible");
	const z = pi.zod;

	pi.registerTool({
		name: "visible",
		label: "Visible tab",
		description: DESCRIPTION,
		parameters: z.object({
			command: z.string().describe("Shell command, run with bash -c"),
			background: z.boolean().optional().describe("Dev server: open without the keyboard and return the address at once"),
			cwd: z.string().optional().describe("Working directory (default: the session's)"),
		}),
		async execute(_id, params, signal, _onUpdate, ctx) {
			const { text, exitCode, address } = await runVisible(params, ctx.cwd, signal);
			return { content: [{ type: "text", text }], details: { exitCode, address } };
		},
	});
}
