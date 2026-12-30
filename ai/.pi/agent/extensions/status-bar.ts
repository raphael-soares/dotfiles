import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";
import { execFile } from "node:child_process";
import { homedir } from "node:os";
import { basename, dirname, relative, sep } from "node:path";

const FOLDER_ICON = "\uf07c";
const BRANCH_ICON = "\ue725";
const WORKTREE_ICON = "\uf1bb";
const DIRTY_REFRESH_MS = 15_000;
const SHOWN_STATUSES = new Set(["subagent-slash", "subagent-slash-text"]);

interface GitState {
  ahead: number;
  behind: number;
  added: number;
  removed: number;
  untracked: number;
  conflicts: number;
  worktreeOf: string;
}

const EMPTY_GIT: GitState = { ahead: 0, behind: 0, added: 0, removed: 0, untracked: 0, conflicts: 0, worktreeOf: "" };

function worktreeRepoName(output: string): string {
  const [gitDir, commonDir] = output.trim().split("\n");
  if (!gitDir || !commonDir || gitDir === commonDir) return "";
  const name = basename(commonDir);
  return name === ".git" ? basename(dirname(commonDir)) : name.replace(/\.git$/, "");
}

function parseStatus(output: string): GitState {
  const state = { ...EMPTY_GIT };
  for (const line of output.split("\n")) {
    const ab = line.match(/^# branch\.ab \+(\d+) -(\d+)/);
    if (ab) {
      state.ahead = Number(ab[1]);
      state.behind = Number(ab[2]);
    } else if (line.startsWith("? ")) state.untracked++;
    else if (line.startsWith("u ")) state.conflicts++;
  }
  return state;
}

function formatTokens(count: number): string {
  if (count >= 1_000_000) return `${+(count / 1_000_000).toFixed(1)}M`;
  if (count >= 1_000) return `${Math.round(count / 1_000)}K`;
  return `${count}`;
}

function formatCwd(cwd: string): string {
  const home = homedir();
  const rel = relative(home, cwd);
  if (rel === "") return "~";
  if (rel.startsWith("..") || rel.startsWith(sep)) return cwd;
  return `~${sep}${rel}`;
}

function shortModelName(ctx: ExtensionContext): string {
  const model = ctx.model;
  if (!model) return "no model";
  return (model.name || model.id)
    .replace(/^Claude\s+/i, "")
    .replace(/\s*\([^)]*\)$/, "")
    .replace(/\s+\d+(\.\d+)?[KM]$/i, "");
}

export default function (pi: ExtensionAPI) {
  let git: GitState = EMPTY_GIT;
  let vimMode = "insert";
  let requestRender: (() => void) | undefined;
  let timer: ReturnType<typeof setInterval> | undefined;

  function refreshDirty(cwd: string) {
    execFile("git", ["status", "--porcelain=v2", "--branch"], { cwd, timeout: 2000 }, (statusError, status) => {
      if (statusError) return update(EMPTY_GIT);
      const next = parseStatus(status);
      execFile("git", ["diff", "HEAD", "--numstat"], { cwd, timeout: 2000 }, (diffError, numstat) => {
        if (!diffError) {
          for (const line of numstat.split("\n")) {
            const [added, removed] = line.split("\t");
            next.added += Number(added) || 0;
            next.removed += Number(removed) || 0;
          }
        }
        execFile(
          "git",
          ["rev-parse", "--path-format=absolute", "--git-dir", "--git-common-dir"],
          { cwd, timeout: 2000 },
          (revError, dirs) => {
            if (!revError) next.worktreeOf = worktreeRepoName(dirs);
            update(next);
          },
        );
      });
    });
  }

  function update(next: GitState) {
    if (JSON.stringify(next) === JSON.stringify(git)) return;
    git = next;
    requestRender?.();
  }

  function install(ctx: ExtensionContext) {
    if (!ctx.hasUI) return;
    refreshDirty(ctx.cwd);
    if (timer) clearInterval(timer);
    timer = setInterval(() => refreshDirty(ctx.cwd), DIRTY_REFRESH_MS);
    timer.unref?.();

    ctx.ui.setFooter((tui, theme, footerData) => {
      requestRender = () => tui.requestRender();
      const unsubscribe = footerData.onBranchChange(() => {
        refreshDirty(ctx.cwd);
        tui.requestRender();
      });
      const sepDot = theme.fg("dim", " · ");

      return {
        dispose() {
          unsubscribe();
          requestRender = undefined;
        },
        invalidate() {},
        render(width: number): string[] {
          const effort = pi.getThinkingLevel();
          const effortPart = effort === "off" ? "" : sepDot + theme.fg("muted", effort);
          const model = theme.fg("accent", shortModelName(ctx)) + effortPart;
          const vimLabel = vimMode.toUpperCase().replace("-", " ");
          const vim = theme.bold(theme.fg(vimMode === "insert" ? "accent" : vimMode === "normal" ? "muted" : "warning", vimLabel));
          const branch = footerData.getGitBranch();
          let branchPart: string | undefined;
          if (branch) {
            const marks = [theme.fg("warning", `${BRANCH_ICON} ${branch}`)];
            if (git.ahead) marks.push(theme.fg("accent", `⇡${git.ahead}`));
            if (git.behind) marks.push(theme.fg("accent", `⇣${git.behind}`));
            if (git.added) marks.push(theme.fg("success", `+${git.added}`));
            if (git.removed) marks.push(theme.fg("error", `-${git.removed}`));
            if (git.untracked) marks.push(theme.fg("muted", `?${git.untracked}`));
            if (git.conflicts) marks.push(theme.bold(theme.fg("error", `!${git.conflicts}`)));
            branchPart = marks.join(" ");
          }

          const usage = ctx.getContextUsage();
          const window = usage?.contextWindow ?? ctx.model?.contextWindow ?? 0;
          const percent = usage?.percent;
          const value = percent == null ? `?/${formatTokens(window)}` : `${percent.toFixed(1)}%/${formatTokens(window)}`;
          const context = theme.fg(percent != null && percent > 85 ? "error" : "warning", value);
          const right = model + sepDot + context;

          const worktreePart = git.worktreeOf ? theme.fg("accent", `${WORKTREE_ICON} ${git.worktreeOf}`) : undefined;
          const fixed = [vim, worktreePart, branchPart].filter(Boolean) as string[];
          const fixedWidth = visibleWidth(fixed.join(sepDot)) + visibleWidth(sepDot) + visibleWidth(right) + 2;
          const cwdRoom = width - fixedWidth - 2;
          const parts = [vim];
          if (cwdRoom > 4) parts.push(theme.fg("text", truncateToWidth(`${FOLDER_ICON} ${formatCwd(ctx.cwd)}`, cwdRoom, "…")));
          if (worktreePart) parts.push(worktreePart);
          if (branchPart) parts.push(branchPart);

          const left = parts.join(sepDot);
          const pad = " ".repeat(Math.max(2, width - visibleWidth(left) - visibleWidth(right)));
          const lines = [truncateToWidth(left + pad + right, width)];

          const statuses = Array.from(footerData.getExtensionStatuses().entries())
            .filter(([key]) => SHOWN_STATUSES.has(key))
            .sort(([a], [b]) => a.localeCompare(b))
            .map(([, text]) => text.replace(/\s+/g, " ").trim())
            .filter((text) => text !== "");
          if (statuses.length > 0) lines.push(truncateToWidth(statuses.join(" "), width, theme.fg("dim", "…")));
          return lines;
        },
      };
    });
  }

  pi.events.on("vimify:ModeChanged", (event) => {
    vimMode = (event as { mode: string }).mode;
    requestRender?.();
  });
  pi.on("session_start", async (_event, ctx) => install(ctx));
  pi.on("agent_end", async (_event, ctx) => refreshDirty(ctx.cwd));
  pi.on("tool_execution_end", async (_event, ctx) => refreshDirty(ctx.cwd));
  pi.on("model_select", async () => requestRender?.());
  pi.on("thinking_level_select", async () => requestRender?.());
  pi.on("session_shutdown", async () => {
    if (timer) clearInterval(timer);
    timer = undefined;
  });
}
