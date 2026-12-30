import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { Editor } from "@earendil-works/pi-tui";

// pi-vimify 0.11.0 paints the prompt's Visual selection and runs gj/gk/g0/g$ through
// Editor.buildVisualLineMap, which pi-tui 1.12 replaced with getVisualLayout(width).rows.
// Without it vimify silently skips both. Delete this file once vimify calls getVisualLayout.
type LayoutEditor = { getVisualLayout?(width: number): { rows: unknown[] } };

export default function (_pi: ExtensionAPI) {
  const proto = Editor.prototype as unknown as Record<string, unknown> & LayoutEditor;
  if (typeof proto.buildVisualLineMap === "function" || typeof proto.getVisualLayout !== "function") return;
  proto.buildVisualLineMap = function (this: LayoutEditor, width: number) {
    return this.getVisualLayout?.(width).rows;
  };
}
