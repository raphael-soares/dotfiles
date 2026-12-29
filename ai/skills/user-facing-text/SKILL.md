---
name: user-facing-text
description: Write or review text a person will read (end-of-task reply, PR description, screen message, email, release note) in plain Portuguese, without internal jargon, and UI copy in pt-BR or English (buttons, labels, errors, empty states, confirmations). Use before sending any long text to the user ("mensagem pro usuário"), when writing a PR body, and when creating or reviewing UI copy. Does not apply to code, commits or comments.
---

# User-facing text

Text a person reads has one job: they understand it on the first pass. If they
must reread, or stop to decode a word, the text failed, no matter whether each
sentence was technically correct.

This skill is about **being understood**. The `writing-style` guideline is about
**not sounding like AI**. Both apply together; when they conflict, being
understood wins. Code comments are the `code-comments` skill.

The text itself is written in plain pt-BR. The examples below are the text to
write or avoid, so they stay in Portuguese.

## The test, before sending

Read it as if you were the other person and answer:

1. **Does it answer what they asked?** If they asked "terminou?", the first line
   says whether it finished.
2. **Do they know every word?** Every word that only exists inside the code is
   debt.
3. **Can you cut half?** Almost always. Cut it.

Failed any one: rewrite.

## Start with the result, not the path

The first line is the outcome: what is ready, what broke, what is missing, what
you need from them. The path there comes after, if at all.

| Ruim | Bom |
|---|---|
| "Investiguei o service, li o repositório e descobri que a query não filtrava..." | "O relatório mostrava paciente de outro convênio. Corrigido." |
| "Rodei type-check, lint e a suíte, todos limpos, e o build gerou a rota nova." | "Está tudo passando." |

They saw you working. Do not narrate again what already showed on screen.

## Jargon: translate or cut

An internal term goes in only when it is the real name of the thing **for them**:
what shows on their screen, in the contract, in the ticket. Otherwise, say the
effect.

| Jargão | O que dizer |
|---|---|
| "prestador-scoped cross-operadora" | "a clínica vê os pacientes dela em todos os convênios" |
| "vai dar lazy load por linha" | "ficaria lento em lista grande" |
| "`??` só pega null e undefined" | "campo vazio passava batido" |
| "o squash colapsa no título do PR" | "no histórico vai aparecer só o título do PR" |
| "roster do prestador" (em tela) | "lista do prestador" |
| "DataIntegrityViolation vira 409" | "o cadastro falhava com erro de duplicado" |

Rule of thumb: if the sentence only makes sense to someone who read the diff, it
is a code comment, not a message.

## Technical detail only when it changes their decision

Before explaining a detail, ask: **does this change what they will do now?**

- Yes: one line, with the term translated. ("Mergeie a api antes do front, senão
  a tela quebra.")
- No: leave it out. The detail lives in the code, the comment, the commit body.

A trade-off you resolved alone and that worked needs no paragraph. The decision
is enough.

## Length

- **Chat reply:** the outcome, and only what they need to decide. Past one
  screen, cut.
- **PR description:** the problem, the decision and how to verify. The reviewer
  reads the diff for the rest.
- **UI text:** the shortest sentence the person understands with no context at
  all. Zero internal vocabulary: the reader is the customer, not the team. One
  card per kind of text (button, label, error, empty, confirmation...) in
  [ui-copy.md](ui-copy.md).

## Formatting

It serves scanning, not decoration. Heading and list when there are real items;
prose when it is reasoning. Do not turn two sentences into a table. Do not bold
a whole sentence.

## Mistakes that repeat

- Recapping what they just watched happen.
- Listing everything that was verified, when "está passando" is enough.
- Explaining the alternative you discarded, when they did not ask.
- A loose English term ("scoped", "roster", "lazy", "snapshot") in pt-BR text.
- Burying what they need to do at the end of the third paragraph.
- Apologizing and explaining the error in detail, instead of saying what got
  fixed.
