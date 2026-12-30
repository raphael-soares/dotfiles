import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { spawn } from "node:child_process";
import { Type } from "typebox";

const DESCRIPTION = `Run a command in a new tab of the owner's herdr session, where he can see it, type into it, stop it with Ctrl+C or close it.

Use it only for:
- commands that need the owner: sudo, interactive logins (gh auth login, aws sso login), password or passphrase prompts, rbw unlock. The tab takes the keyboard and the call returns the output and exit code when the command ends.
- long-running dev servers (Spring Boot, Vite, npm run dev) with background: true. The tab opens without taking the keyboard and the call returns the terminal address at once. Read the server's output with \`hc read <address>\` and stop it with \`hc kill <address>\`.

Do not use it for builds, test suites, package installs or anything else that needs no one: run those in bash.`;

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
			if (signal?.aborted) throw new Error("aborted");
			const name = `visible-${Date.now().toString(36)}`;
			const args = ["run", "--name", name, "--timeout", "3600", ...(params.background ? ["--bg", "--outlive-parent"] : []), "--", "bash", "-c", params.command];
			const child = spawn("hc", args, { cwd: params.cwd ?? ctx.cwd, stdio: ["ignore", "pipe", "pipe"] });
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
			const text = output.trimEnd();
			const address = params.background && exitCode === 0 ? (JSON.parse(text).address as string) : undefined;
			const body = address ? `Started in a tab: ${address}` : text || "(no output)";
			return {
				content: [{ type: "text", text: exitCode === 0 ? body : `${body}\nexit ${exitCode}` }],
				details: { exitCode, address },
			};
		},
	});
}
