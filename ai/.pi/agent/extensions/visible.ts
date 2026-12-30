import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Type } from "typebox";
import { DESCRIPTION, runVisible } from "../../../lib/visible.ts";

export default function (pi: ExtensionAPI) {
	pi.registerTool({
		name: "visible",
		label: "Visible tab",
		description: DESCRIPTION,
		parameters: Type.Object({
			command: Type.String({ description: "Shell command, run with bash -c" }),
			background: Type.Optional(Type.Boolean({ description: "Dev server: open without the keyboard and return the address at once" })),
			cwd: Type.Optional(Type.String({ description: "Working directory (default: the session's)" })),
		}),
		async execute(_id, params, signal, _onUpdate, ctx) {
			const { text, exitCode, address } = await runVisible(params, ctx.cwd, signal);
			return { content: [{ type: "text", text }], details: { exitCode, address } };
		},
	});
}
