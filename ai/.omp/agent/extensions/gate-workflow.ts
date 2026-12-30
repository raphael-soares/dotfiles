import type { ExtensionAPI } from "@oh-my-pi/pi-coding-agent";
import { installGate } from "../../../lib/gate-workflow.ts";

export default function (pi: ExtensionAPI) {
  pi.setLabel("workflow gate");
  installGate(pi);
}
