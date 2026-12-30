import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const TITLE_MODEL = { provider: "pi-sub-anthropic", id: "claude-haiku-5-5" };
const MAX_PROMPT = 2000;
const SYSTEM_PROMPT =
  "You name coding sessions. Reply with only a title of 2 to 5 words in the language of the request, " +
  "no quotes, no final punctuation, no emoji. Name the task, not the person.";

function plainPrompt(prompt: string): string {
  return prompt
    .replace(/<(EXTREMELY_IMPORTANT|system-reminder)>[\s\S]*?<\/\1>/g, "")
    .trim()
    .slice(0, MAX_PROMPT);
}

function cleanTitle(text: string): string {
  return text.split("\n")[0].replace(/^["'`]+|["'`.]+$/g, "").trim().slice(0, 60);
}

// Like omp's title generator: the first prompt names the session, and Pi puts
// the name in the terminal title and the session list. /name still overrides it.
export default function (pi: ExtensionAPI) {
  let asked = false;

  pi.on("session_start", () => {
    asked = false;
  });

  pi.on("before_agent_start", (event, ctx) => {
    if (asked || !ctx.hasUI || event.messageType !== "user" || pi.getSessionName()) return;
    const prompt = plainPrompt(event.prompt ?? "");
    if (!prompt) return;
    asked = true;
    const model = ctx.modelRegistry.find(TITLE_MODEL.provider, TITLE_MODEL.id);
    if (!model) return;

    ctx.modelRegistry
      .complete(
        model,
        {
          systemPrompt: SYSTEM_PROMPT,
          messages: [{ role: "user", content: [{ type: "text", text: prompt }], timestamp: Date.now() }],
        },
        { cacheRetention: "none" },
      )
      .then((response) => {
        const text = response.content.map((part) => (part.type === "text" ? part.text : "")).join("");
        const title = cleanTitle(text);
        if (title && !pi.getSessionName()) pi.setSessionName(title);
      })
      .catch(() => {});
  });
}
