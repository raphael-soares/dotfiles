import { CustomEditor, type ExtensionAPI, type ExtensionContext } from "@earendil-works/pi-coding-agent";
import type { TuiMouseEvent, TuiMouseEventResult } from "@earendil-works/pi-tui";

const PANEL_BG = "toolPendingBg";
const INSTALLED = Symbol.for("dotfiles.prompt-panel");
const BG_RESET = /\x1b\[(?:0|49)?m/g;

type BorderRenderer = (width: number, hiddenLineCount: number) => string;
type PanelEditor = {
  render(width: number): string[];
  handleMouse(event: TuiMouseEvent): TuiMouseEventResult | undefined;
  renderTopBorder: BorderRenderer;
  renderBottomBorder: BorderRenderer;
  renderedVisibleLineCount: number;
  embedWorkingStatus: boolean;
};
type EditorFactory = NonNullable<ReturnType<ExtensionContext["ui"]["getEditorComponent"]>>;

function halfRow(render: BorderRenderer, block: string, panelBg: () => string): BorderRenderer {
  return (width, hiddenLineCount) => {
    const bg = panelBg();
    const line = render(width, hiddenLineCount);
    // Without reported terminal colors the panel has no color of its own to draw the blocks in.
    if (!bg.startsWith("\x1b[48;")) return line.replaceAll("─", " ");
    const fg = bg.replace("[48;", "[38;");
    return line.replace(/─+/g, (rule) => `${fg}${block.repeat(rule.length)}\x1b[39m`);
  };
}

// vimify paints Visual with selectedBg, which is almost as bright as the panel and disappears on it.
function invertSelection(line: string, selectionBg: string): string {
  if (!selectionBg.startsWith("\x1b[48;")) return line;
  return line
    .split(selectionBg)
    .map((part, index) => (index === 0 ? part : `\x1b[7m${part.replace("\x1b[49m", "\x1b[27m")}`))
    .join("");
}

function install(ctx: ExtensionContext) {
  if (!ctx.hasUI) return;
  const previous = ctx.ui.getEditorComponent();
  if (previous && INSTALLED in previous) return;

  const factory: EditorFactory = (tui, theme, keybindings) => {
    const editor =
      previous?.(tui, theme, keybindings) ?? new CustomEditor(tui, theme, keybindings);
    const panel = editor as unknown as PanelEditor;

    // "Working" gets its own row above the prompt instead of sitting in the top edge.
    panel.embedWorkingStatus = false;
    const panelBg = () => ctx.ui.theme.getBgAnsi(PANEL_BG);

    // The border rows stay, as half-height padding: Pi maps mouse clicks to rows counting them.
    panel.renderTopBorder = halfRow(panel.renderTopBorder.bind(editor), "▄", panelBg);
    panel.renderBottomBorder = halfRow(panel.renderBottomBorder.bind(editor), "▀", panelBg);

    // vimify wraps this editor right after the factory returns, and its Visual selection resets
    // the background. The microtask puts the panel outside that wrapper, so it can restore it.
    queueMicrotask(() => {
      const render = panel.render.bind(editor);
      const handleMouse = panel.handleMouse.bind(editor);
      let menuRows = 0;
      let promptRows = 0;

      // Pi draws the autocomplete menu below the prompt; here it goes above.
      panel.render = (width) => {
        const bg = panelBg();
        const selectionBg = ctx.ui.theme.getBgAnsi("selectedBg");
        const lines = render(width);
        promptRows = panel.renderedVisibleLineCount + 2;
        const menu = lines.slice(promptRows);
        menuRows = menu.length;
        const prompt = lines
          .slice(0, promptRows)
          .map((line, row) =>
            row === 0 || row === promptRows - 1
              ? line
              : `${bg}${invertSelection(line, selectionBg).replace(BG_RESET, (reset) => reset + bg)}\x1b[49m`,
          );
        return [...menu, ...prompt];
      };
      panel.handleMouse = (event) =>
        handleMouse({ ...event, y: event.y < menuRows ? event.y + promptRows : event.y - menuRows });
    });
    return editor;
  };

  // Keeps vimify's own marker on the outer factory, so it does not wrap the editor twice.
  if (previous) {
    for (const key of Object.getOwnPropertySymbols(previous)) Object.defineProperty(factory, key, { value: true });
  }
  Object.defineProperty(factory, INSTALLED, { value: true });
  ctx.ui.setEditorComponent(factory);
}

export default function (pi: ExtensionAPI) {
  pi.on("session_start", async (_event, ctx) => install(ctx));
}
