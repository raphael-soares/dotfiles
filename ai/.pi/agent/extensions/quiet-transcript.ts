import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Markdown } from "@earendil-works/pi-tui";

// Pi draws the ``` fence lines of every code block through theme.codeBlockBorder and
// has no setting to drop them. This wraps the internal Markdown.renderToken: code
// tokens get a sentinel border, and lines holding it are removed. If Pi renames
// renderToken, the patch is skipped and fences render as stock Pi.
const FENCE = "fence";

type Token = { type?: unknown };
type MarkdownTheme = { codeBlockBorder: (text: string) => string };
type Patched = { theme?: MarkdownTheme; __quietFences?: true };

function hideCodeFences(): void {
  const proto = Markdown.prototype as unknown as Record<string, unknown> & Patched;
  const original = proto.renderToken;
  if (typeof original !== "function" || proto.__quietFences) return;
  proto.__quietFences = true;

  proto.renderToken = function (this: Patched, token: Token, ...rest: unknown[]) {
    const call = () => (original as (...a: unknown[]) => string[]).call(this, token, ...rest);
    const theme = this.theme;
    if (token?.type !== "code" || !theme) return call();
    const border = theme.codeBlockBorder;
    theme.codeBlockBorder = () => FENCE;
    try {
      return call().filter((line) => !line.includes(FENCE));
    } finally {
      theme.codeBlockBorder = border;
    }
  };
}

export default function (pi: ExtensionAPI) {
  hideCodeFences();
  pi.on("session_start", (_event, ctx) => {
    ctx.ui.setHiddenThinkingLabel("");
  });
}
