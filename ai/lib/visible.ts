import { execFile, spawn } from "node:child_process";
import { randomBytes } from "node:crypto";
import { promisify } from "node:util";

const run = promisify(execFile);

export const DESCRIPTION = `Run a command in a new tab of the owner's herdr session, where he can see it, type into it, stop it with Ctrl+C or close it.

Use it only for:
- commands that need the owner: sudo, interactive logins (gh auth login, aws sso login), password or passphrase prompts, rbw unlock. The tab takes the keyboard and the call returns the output and exit code when the command ends.
- long-running dev servers (Spring Boot, Vite, npm run dev) with background: true. The tab opens without taking the keyboard and the call returns the terminal address at once. Read the server's output with \`hc read <address>\` and stop it with \`hc kill <address>\`.

Do not use it for builds, test suites, package installs or anything else that needs no one: run those in bash.`;

export type VisibleParams = { command: string; background?: boolean; cwd?: string };
export type VisibleResult = { text: string; exitCode: number; address?: string };

type Placement = { space: string; tab: string; home?: string };

// Without herdr.space/herdr.tab labels herdr shows an `hc run` child as a peek over the
// agent's tab; a tab id it does not know makes it open a new tab instead.
async function placement(): Promise<Placement | undefined> {
	const self = process.env.HC_TERMINAL_ID;
	if (!self) return undefined;
	try {
		const { stdout } = await run("hc", ["get", self, "--json"]);
		const labels = JSON.parse(stdout).labels ?? {};
		const space = labels["herdr.space"];
		if (!space) return undefined;
		return { space, tab: `tb${randomBytes(15).toString("hex")}`, home: labels["herdr.tab"] };
	} catch {
		return undefined;
	}
}

async function selectTab(id: string, tries: number): Promise<void> {
	for (let i = 0; i < tries; i++) {
		try {
			await run("herdr-app", ["do", "tab.select", "--id", id]);
			return;
		} catch {
			await new Promise((r) => setTimeout(r, 200));
		}
	}
}

export async function runVisible(params: VisibleParams, cwd: string, signal?: AbortSignal): Promise<VisibleResult> {
	if (signal?.aborted) throw new Error("aborted");
	const place = await placement();
	const labels = place ? ["--label", `herdr.space=${place.space}`, "--label", `herdr.tab=${place.tab}`] : [];
	const name = `visible-${Date.now().toString(36)}`;
	const args = [
		"run", "--name", name, "--timeout", "3600", ...labels,
		...(params.background ? ["--bg", "--outlive-parent"] : []),
		"--", "bash", "-c", params.command,
	];
	const child = spawn("hc", args, { cwd: params.cwd ?? cwd, stdio: ["ignore", "pipe", "pipe"] });
	if (place && !params.background) void selectTab(place.tab, 25);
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
	if (place?.home && !params.background) await selectTab(place.home, 1);
	const text = output.trimEnd();
	const address = params.background && exitCode === 0 ? (JSON.parse(text).address as string) : undefined;
	const body = address ? `Started in a tab: ${address}` : text || "(no output)";
	return { text: exitCode === 0 ? body : `${body}\nexit ${exitCode}`, exitCode, address };
}
