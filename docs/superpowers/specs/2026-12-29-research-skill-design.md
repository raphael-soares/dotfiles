# Research skill (`/search`)

## Intent

One command, `/search <anything>`, that answers a question the way a careful
researcher would: what the primary sources say and what people say about it
(Reddit, Hacker News, X, YouTube, Polymarket, GitHub), each claim tied to a
link and a date. The owner uses it for any topic, from "is X worth it" to
"what happened with Y this month". It replaces ad-hoc web searches that miss
the community and mix facts with opinion.

## Goals

- `/search` loads the `research` skill and starts with what the owner typed.
- Facts with a primary source and date, separated from community reaction
  (quotes with platform and engagement). A public test of last30days
  (oshy.tech, 54 reports) found that mixing the two drops news facts from 90%
  to 78%; separating them keeps both.
- Effort scales with the question: quick, standard, deep.
- Every channel that failed or came back thin is named in the answer
  ("X: only old posts found"), never silently dropped.

## Non-goals

- No X cookies, no paid API keys of any kind.
- No `/last30days` command: the engine is reachable only through this skill.
- No saved report by default.
- No persistent source vault or library.

## Anti-goals

- A report that reads well but cites pages that do not say what it claims.
- Anything written to the home or Drive without the owner asking.
- Reading browser cookies, installing the last30days author's npm CLIs
  (`digg-pp-cli` and the like) or running its setup wizard.

## Constraints (measured on this machine, 2026-12-29)

- last30days v5.1.2 engine: pure Python stdlib, needs Python 3.12+ (3.14
  present), runs in ~5 s.
- Under an agent host the engine refuses to run without a host query plan
  (`--plan -` on stdin, runbook Step 0.75 shape) or `--auto-resolve`.
- Reddit blocks this network for the engine (HTTP 403 "Blocked"), and its
  keyless web fallbacks (Brave, DuckDuckGo, Startpage) were throttled; a
  host-supplied thread URL also returned 0 items. Reddit therefore comes from
  omp: `web_search` with `site:reddit.com` finds threads and `read` opens them
  with the full text.
- Engine keyless sources that work: Hacker News, Polymarket, GitHub;
  YouTube when `yt-dlp` is on PATH.
- X through `web_search` `site:x.com` ignores recency (returned 2021 posts for a
  one-month query). X is a weak channel and the answer says so when it is.
- `--no-research-persistence --no-browser-cookies --research-only` with no
  save dir writes no report, cache or DB; the engine still writes health files
  to its config dir (`~/.config/last30days` by default).
- `web_search` hit a Parallel rate limit (429) after a few calls and fell back
  to another provider; standard and deep runs must budget searches.
- omp's built-in `search` is a CLI subcommand (`omp search`, `omp q`), not an
  in-session slash command; `ai/.omp/agent/prompts/search.md` defines
  `/search` the same way `automate.md` defines `/automate`.

## Approaches

| Approach | Trade-off | Verdict |
|---|---|---|
| Own skill orchestrating omp tools, last30days engine as one channel (HN, Polymarket, GitHub, YouTube), Reddit and X through omp | Keeps the engine's engagement ranking, story clustering and Polymarket odds at ~5 s per run; Reddit returns to the engine by itself if the block lifts | **Chosen** by the owner |
| Own skill calling open APIs directly (HN Algolia, Polymarket, `gh`, `yt-dlp`), no engine | Nothing third-party to maintain, but loses ranking and clustering and the skill carries per-API instructions | Rejected |
| Fork or vendor last30days | Engine of 127 files and 79 releases to maintain | Rejected |

## Design (decided)

**Files**

- `ai/skills/research/SKILL.md`: the method, in English.
- `ai/skills/research/scripts/engine.sh`: makes sure the pinned engine exists
  at `~/.local/share/last30days` (shallow clone of a fixed tag, v5.1.2), then
  runs it with the no-persistence flags, the plan on stdin and
  `LAST30DAYS_CONFIG_DIR` pointed into the run's scratch folder, so health
  files die with the run. Bumping the tag is an edit to this script.
- `ai/.omp/agent/prompts/search.md`: `Read skill://research and follow it.
  What the user asked: $ARGUMENTS`.
- `yt-dlp` added to `ai/packages.fedora.txt` and `ai/packages.arch.txt`.

**Flow**

1. Read the question, pick the effort (the owner can force it: "rápida",
   "profunda"). Quick: a narrow or factual question. Standard: default.
   Deep: only on explicit request.
2. Quick starts right away. Standard and deep first show a three-line plan
   (question as understood, channels, size in agent calls) and wait for the
   owner's ok.
3. Search, in parallel:
   - web and primary sources (`web_search` with query variants, `read` the
     pages, not just snippets);
   - community: Reddit through `web_search` + `read`, X through
     `site:x.com` with a date check;
   - engine: `engine.sh` with a plan the agent writes (HN, Polymarket,
     GitHub, YouTube when available).
   Quick runs these in the main agent; standard and deep give each to a
   subagent.
4. Verify (standard and deep): a separate subagent opens each cited source
   and marks each claim confirmed, plausible or unsupported; a reviewer looks
   for counter-evidence. Standard allows one extra round for gaps, deep up to
   three. Quick says in the answer that it was not independently verified.
5. Answer in chat, in Portuguese:
   - the answer in two or three lines;
   - facts, each with link and date;
   - what people say: quotes with platform, author handle and engagement
     (upvotes, points, views, odds);
   - disagreements and gaps, including failed or thin channels;
   - sources.
6. Scratch lives in `/tmp/agents/research-<slug>` and is deleted at the end.
   If the owner asks to save, ask where, suggesting a place per
   `docs/home.md` (`~/Drive/<Area>/...` when needed on the phone or the other
   machine, otherwise a local XDG folder), and write the answer as Markdown
   there.

## Left to the builder

- Exact query-plan template and how the agent fills `sources` from the
  engine's `--diagnose` output.
- Subagent prompts and the claim format passed between searchers and the
  verifier.
- The precise call budget per effort level (target: quick about 5 to 10 tool
  calls and no subagents, standard about 25 to 40 calls, deep above that).
- Wording of the skill description so it triggers on "pesquisa", "deep
  research", "o que estão falando de", without stealing plain code searches.

## Builder calls (settled after the builder check)

- The engine clone in `~/.local/share/last30days` stays between runs: it is
  an installed tool, like a package. "Nothing left" means no report, cache or
  health file outside it.
- A failed clone or engine run (offline, git missing) does not stop the
  search: the engine channels are named as failed and the rest continues.
- The skill carries the query-plan schema itself (intent, freshness and
  cluster modes, 1 to 4 subqueries), so it does not depend on the engine's
  runbook layout.
- Without a subagent tool, or when already running as a subagent, standard
  and deep run in sequence in one context, and the answer says the
  verification was done in the same context.
- Invoked without a person to answer (automation, subagent), the plan gate is
  skipped and standard runs.
- Quick still runs the engine (5 s), the web and Reddit; X only when the
  topic is current or social.
- Queries go in English, plus the question's language when the topic is local
  (Brazilian product, law, company).
- `yt-dlp` missing: YouTube is named as unavailable, with the install command
  once.

## Verification

Per `writing-skills`: run a baseline `/search`-style task in a fresh subagent
without the skill and record what it does (channels used, fact/opinion mix,
files written); then with the skill on two topics, one quick and one
standard, and confirm: Reddit threads cited, engine channels present or named
as failed, facts separated from reactions, nothing left in `~/.config/last30days`,
`~/Documents` or `/tmp/agents` after the run.
