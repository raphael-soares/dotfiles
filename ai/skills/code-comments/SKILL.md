---
name: code-comments
description: Write, review or delete code comments (inline, docstring, JSDoc, Javadoc, template comment) with a budget per category and a line cap. Use BEFORE writing or changing any comment, when reviewing comment-heavy code, and in the card's final review before opening a PR.
---

# Code comments

The default is zero. A comment is debt paid in three currencies: tokens on every
read of the file, noise for whoever reads the code, and a lie when the code
changes and the comment stays. Research is consistent on this: up to half of
comment changes happen detached from the code, and an outdated comment hurts
more than no comment.

## The two tests, before writing

1. **Can you write this comment just by reading the line below it?** Then
   delete it. If the code needs an explanation to be understood, the fix is a
   better name or an extracted function, not a comment.
2. **Is this about the code or about the decision?** A decision (why we chose
   this, what was discarded, which business constraint forced it) is an ADR.
   The code keeps the id.

## The five categories, and only them

| Category | Example | Cap |
|---|---|---|
| Non-obvious contract | `Tempo em ms. Fim exclusivo. Quem chama fecha o stream.` | 3 lines |
| Workaround | `Vuetify 3.9 não emite update:modelValue em select múltiplo vazio (issue #19842).` | 3 lines |
| Trap | `Itera de trás pra frente: splice no meio reindexa o resto.` | 2 lines |
| Traceability | `REQ-AUD-08`, `ADR-0012` | 1 line |
| TODO with owner | `TODO(#123): trocar quando o endpoint de lote existir.` | 1 line |

A contract only on an API that another module consumes. An internal function
gets no docstring. A workaround without the named cause is not a workaround,
it is an excuse: fix the code.

No block goes over five lines, in any file, not even at the top.

## Bad -> good

| Bad | Good |
|---|---|
| `<!-- Diálogo de confirmação de exclusão -->` above `<ConfirmDialog>` | nothing |
| `<!-- 9. Diálogo de Detalhes da Priorização (REQ-AUD-05) -->` | `<!-- REQ-AUD-05 -->` |
| `// ===== Computed =====` | nothing |
| `/** Retorna o total da guia. */` above `obterTotal()` | nothing |
| `// agora também trata o caso de lista vazia` | nothing, the diff already shows it |
| `// gambiarra: o backend devia mandar isso pronto, mas por enquanto...` | fix it, or a one-line `TODO(#id)` |
| 23 lines explaining why the call order is this one | `// Ordem obrigatória: ADR-0012.` plus the ADR |

## An essay becomes an ADR

Past five lines, the text leaves the code and becomes `docs/adr/NNNN-slug.md` in
the standard format (context, decision, consequences). The code keeps one line
with the id. A project without `docs/adr/`: create the folder together with the
ADR; a project that keeps decisions elsewhere: use its place. What is already
written in the project's spec does not become an ADR: cite the requirement id.

Gain: whoever reads the code does not pay for the text, whoever wants the
decision finds it whole, and the history is versioned in a file that does not
vanish in a refactor.

## Docstring, JSDoc and Javadoc

They exist for whoever **uses** the symbol without opening its body, and say
only what the signature does not: unit, null, limit, side effect, exception the
caller handles, who releases the resource. They never describe the
implementation, and never repeat the method name in prose. On an internal
symbol, the default is still zero.

## Comments in tests

The test name is the documentation (`deveRejeitarDivisaoPorZero`). A comment in
a test only when the scenario is non-obvious: a fixture value that looks odd
and exists for a reason, a `sleep` that exists because of a clock. The
`// Arrange`, `// Act`, `// Assert` banners do not belong: the blank line
already separates the three blocks.

## Language and form

Comments in the language of the repo's code: English in new and personal repos,
the repo's own language where it has an established convention (Unimed, TEAjudo).
Direct sentence, lowercase when it is a continuation, no em dash, no emoji, no
mention of the agent, the prompt or the card.

## The review, before opening a PR

In the card's final review, list the comments that **your** diff added:

```bash
git diff <base>...HEAD -U0 | grep -E '^\+[[:space:]]*(//|/\*|\*|#|<!--)'
```

For each line: does it fall in one of the five categories? No, delete it. Did
the block pass five lines? It becomes an ADR. Is a comment left describing code
you rewrote? Update or delete it, because a wrong comment is worse than none.

## Mistakes that repeat

- Translating the code into prose on top of it.
- A section banner to organize a big file. The fix is splitting the file.
- A welcome docblock at the top of every new file.
- Explaining the discarded alternative inside the code.
- Leaving an old comment describing the previous behavior after changing the
  function.
- A `TODO` without an issue, which nobody will find again.
