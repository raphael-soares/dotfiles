---
name: research
description: Use when the owner runs /search or asks for web research, deep research, "pesquisa", "o que estão falando de", opinions or reviews from Reddit, X, Hacker News or YouTube, or what happened with a product, person or event recently. Not for searching code or files.
---

# Research: cited facts and what people say

Answer a question from the web the way a careful researcher would: facts from
primary sources, each with a link and a date, kept apart from community
reaction, with every channel that failed named in the answer.

## 1. Size the run

| Effort | When | Shape | Plan gate |
|---|---|---|---|
| Quick | narrow or factual question, or the owner says "rápida" | main agent only, about 5 to 10 tool calls | none, start at once |
| Standard | default | 3 searcher subagents, 1 verifier, 1 reviewer, at most one extra round; 25 to 40 calls | yes |
| Deep | only when the owner says "profunda" or "deep" | more searchers split by angle and language, up to three rounds | yes |

Channels per effort (section 3), all of them attempted, none skipped for
speed:

| Effort | Web | Reddit | Engine | X |
|---|---|---|---|---|
| Quick | yes | yes | yes, `quick` | when the topic is current or social |
| Standard | yes | yes | yes, `standard` | yes |
| Deep | yes | yes | yes, `deep` | yes |

The engine takes about 5 seconds; "busca rápida" is never a reason to skip it.

Plan gate: before searching, send three lines and wait for "ok": the question
as you understood it, the channels, the size in agent calls. Skip the gate and
run standard when nobody can answer (you are a subagent or an automation).

Time window: what the owner said; otherwise the last 30 days for "what are
people saying" questions, no limit for factual ones.

## 2. Scratch

`SCRATCH=/tmp/agents/research-<slug>`. Raw findings and the engine's state go
there. Delete it at the end of the run, whatever happened.

## 3. Channels

Queries in English, plus the question's language when the topic is local
(Brazilian product, law, company). Two or three phrasings per channel, not one.

- **Web and primary sources.** `web_search`, then `read` every page you cite.
  A search snippet is a lead, never a source. Prefer the vendor, the repo,
  the changelog, the official statement.
- **Reddit.** `web_search` with `site:reddit.com <terms>` (recency set), then
  `read` the thread URL. Read the comments too: page with `:N-` until the top
  comments are covered. Record subreddit, author, score when shown, date.
  The engine cannot reach Reddit from this network (HTTP 403), so this path is
  the Reddit channel.
- **X.** `web_search` with `site:x.com <terms>`. It ignores recency: keep only
  posts whose date you can see inside the window, and say when X gave nothing
  current. In quick runs only when the topic is current or social.
- **Engine (Hacker News, Polymarket, GitHub, YouTube).** First
  `bash <skill-dir>/scripts/engine.sh --diagnose "$SCRATCH"` to list active
  sources. Then write a plan and run
  `bash <skill-dir>/scripts/engine.sh "$SCRATCH" "<topic>" <quick|standard|deep>`
  with the plan JSON on stdin through a quoted heredoc
  (`<<'PLAN_EOF'`). Exit 3 means the engine could not be installed: name its
  channels as failed and go on. Without `youtube` in the list, say YouTube was
  unavailable and that `sudo dnf install yt-dlp` enables it.

Plan schema (1 to 4 subqueries; primary weight 1.0, others 0.3 to 0.8):

```json
{"intent": "opinion", "freshness_mode": "balanced_recent", "cluster_mode": "debate",
 "subqueries": [{"label": "primary", "search_query": "easyeffects pipewire",
   "ranking_query": "What do Linux users say about EasyEffects on PipeWire?",
   "sources": ["hackernews", "github", "polymarket", "youtube"], "weight": 1.0}]}
```

- `intent`: breaking_news, product, comparison, how_to, opinion, prediction,
  factual, concept. `freshness_mode`: strict_recent for breaking_news and
  prediction, evergreen_ok for concept and how_to, else balanced_recent.
  `cluster_mode`: story (breaking_news), debate (comparison, opinion), market
  (prediction), workflow (how_to), else none.
- `sources`: only active ones from `--diagnose`, never `grounding`; leave
  `reddit` in, it costs nothing and returns if the block lifts.
- `search_query`: keywords as titles are written; no dates, no "news",
  no "latest". `ranking_query`: a plain question, with disambiguation for
  common-word names.
- Read the whole output: clusters, `## Top Community Comments`,
  `## Polymarket Markets`, `## Source Coverage`.

## 4. Searchers, verifier, reviewer (standard and deep)

Give each searcher one channel group (web and primary; Reddit and X; engine)
with the question, the window and the scratch path. Each returns claims in
this shape and nothing else:

```json
{"claim": "...", "kind": "fact|reaction", "url": "...", "date": "YYYY-MM-DD",
 "quote": "exact sentence from the page", "engagement": "312 upvotes", "channel": "reddit"}
```

- **Verifier**, a fresh subagent: opens every URL, checks the quote is on the
  page and supports the claim, sets `verdict`: confirmed, plausible (page
  supports it only partly) or unsupported. Unsupported claims are dropped.
- **Reviewer**, a fresh subagent: searches for counter-evidence on the main
  conclusions and names the gaps. If a gap changes the answer, run one more
  round on it (deep: up to three rounds in total).

Without a subagent tool, or when you are already a subagent, do these steps
yourself in sequence: open every URL behind a line in **Fatos** (engine items
included) before writing it, and say in the answer that verification was done
in the same context. Quick runs skip verifier and reviewer and say "não
verificado de forma independente".

## 5. The answer

In chat, in Portuguese, in this order:

1. **Resposta**: two or three lines that answer the question.
2. **Fatos**: each line a fact with its link and date; plausible ones marked.
3. **O que as pessoas dizem**: themes, each with one or two short quotes
   carrying platform, author or subreddit, engagement and link. Polymarket
   odds go here with the market name and how they moved.
4. **Divergências e lacunas**: where sources disagree; every channel that
   failed, came back empty or only had old items (for example "X: nada dentro
   do período"); the verification note.
5. **Fontes**: the links used, grouped by channel.

Facts never sit inside the reactions list, and a reaction is never stated as
fact.

## 6. Saving

Nothing is saved unless the owner asks. When he asks, use `ask` for the
place: suggest `~/Drive/<Area>/...` when he needs it on the phone or the
other machine and a local folder otherwise (rules in
`~/.dotfiles/docs/home.md`), then write the answer as Markdown there.

## Common mistakes

- Citing a page you only saw as a snippet.
- One Reddit query and stopping at the first thread, or reading only the
  post and not the comments.
- Reporting an X post from years ago as current.
- Leaving failed channels in your head instead of the answer.
- Passing the topic to the engine unquoted, or with `--save-dir`.
