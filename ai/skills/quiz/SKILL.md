---
name: quiz
description: Use when the owner asks for a questionário, sabatina, "me pergunta", "me testa", exam practice or review with one question at a time, in any university subject.
---

# Quiz: one question at a time, repeating what was missed

An interactive practice session. Each question goes in an `ask` call, the answer
is graded right away, and whatever the owner gets wrong comes back later in a
new form until they get it right.

## Before the first question

1. Find the subject and scope from the directory (`~/Udesc/<subject>`):
   `README.md`, the exam summary (`provas/pN/1-resumo.*`), lessons, slides. Do
   not ask what you can read.
2. If a `<professor>-style.md` exists in this folder for the subject, follow it.
   Sistemas Operacionais (Marisangila Alves): `marisangila-style.md`.
3. Read the mock exams and answer keys that exist only so you **do not repeat**
   their questions: the mock exam is practice the owner still has to do.
4. Create the state in `.scratch/quiz.md` at the subject's root (it survives
   conversation compaction):

```
# Questionário <disciplina>, <data>
Escopo: <temas>
Feitas: 0  Acertos: 0
## Fila de retorno
- volta na pergunta 7: conceito "TLB x tabela de páginas" (errou na 3, trocou abrangência)
## Histórico
- 1 concorrência, V/F, 8/8
```

The first `ask` call says in one line how it works and already carries question
1.

## Each question

Format of the `ask` call:

- `<legend>`: "Pergunta N (tema)" and the statement in the professor's style.
- One correct alternative: `radio` with `name="r"` and the letters as `value`.
- True/false, matching columns or "which are true" with several items: the items
  in a `<p>` or `<pre>`, and the answer in an `<input type="text">` with the
  format in the `placeholder` (`V F F V ...` or `4,1,3,5,2`).
- Never mark an alternative `checked`: the default answer would be the right
  one or would bias.

Vary topic and format. Do not ask two in a row on the same topic, unless the
owner asks for a single topic.

## Grading, in the same turn as the next question

Grade in short text and send the next question in the same turn (grading text
first, then the `ask` call). The grading has, in this order:

1. Right or wrong, and the right answer.
2. For each wrong item: why it is false, naming the neighboring concept whose
   definition was swapped ("isso é a latência rotacional, não o seek").
3. One sentence to fix the difference, only when the owner got it wrong.

A correct answer gets no long explanation: "Certo." and the next one. Update the
state file on every answer.

## Repeating what was missed

- Got any item wrong: the **concept** goes into the return queue to come back 3
  to 5 questions later.
- When it comes back, change the form: another format, another sentence, the
  neighboring concept in its place. Repeating the same question only tests
  memory of the sentence.
- Right on the return: it leaves the queue. Wrong again: it returns once more,
  closer (2 to 3 questions later).
- A queue question has priority over new content when its turn comes.

## End

The session ends when the owner asks, or when the scope is covered and the queue
is empty. Close with: correct answers over total, the concepts that needed more
than one round, and which lesson or summary chapter to review for each. Delete
`.scratch/quiz.md`.

## Common mistakes

| Mistake | Right |
|---|---|
| Sending several questions at once | One per `ask` call |
| Question as loose text in the chat | Always `ask` |
| Absurd false item, easy to discard | False item that swaps the definition for the neighboring concept |
| Calculation, code or long simulation when the exam is theoretical | Concept, comparison and common mistake |
| Copying a mock-exam question | New question on the same concept |
| Got it wrong and the same sentence returns unchanged | The concept returns in another form |
| Over-explaining a correct answer | "Certo." and move on |
