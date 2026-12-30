import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { spawn } from "node:child_process";
import { Type } from "typebox";

// The Claude subscription provider has no provider-native search, so searches go through the
// official `claude -p` CLI (subscription login) restricted to its WebSearch tool.
const ARGS = [
	"-p",
	"--model", "sonnet",
	"--tools", "WebSearch",
	"--allowedTools", "WebSearch",
	"--setting-sources", "",
	"--strict-mcp-config",
	"--disable-slash-commands",
	"--no-session-persistence",
];

export default function (pi: ExtensionAPI) {
	pi.registerTool({
		name: "web_search",
		label: "Web search",
		description:
			"Search the web. Returns a short answer with every source URL. A result is a lead, not a source: read the page (curl) before citing it.",
		parameters: Type.Object({
			query: Type.String({ description: "What to search for; operators like site: and quoted phrases work" }),
		}),
		async execute(_id, params, signal) {
			if (signal?.aborted) throw new Error("aborted");
			const prompt = `Search the web for: ${params.query}\nAnswer in a few lines with every source URL and its date when shown.`;
			const child = spawn("claude", [...ARGS, prompt], { cwd: "/tmp", stdio: ["ignore", "pipe", "pipe"] });
			let output = "";
			child.stdout.on("data", (d) => (output += d));
			child.stderr.on("data", (d) => (output += d));
			const abort = () => child.kill("SIGTERM");
			signal?.addEventListener("abort", abort, { once: true });
			const done = Promise.withResolvers<number>();
			child.on("error", done.reject);
			child.on("close", (code) => done.resolve(code ?? 1));
			const exitCode = await done.promise;
			signal?.removeEventListener("abort", abort);
			if (exitCode !== 0) throw new Error(`claude -p exited ${exitCode}: ${output.trim()}`);
			return { content: [{ type: "text", text: output.trim() }], details: {} };
		},
	});
}
