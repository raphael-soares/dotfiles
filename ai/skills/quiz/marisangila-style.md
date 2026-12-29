# Prof. Marisangila Alves's style (Sistemas Operacionais, UDESC)

Basis: the real exam of 2024-10-16 (`provas/p1/fontes/4-prova-antiga.typ`). The
exam is always theoretical: no calculation, no code to write, no long
simulation. The question statements stay in Portuguese, as she writes them.

## Formats, with her opening phrase

| Format | Statement | Answer |
|---|---|---|
| Matching | "Relacione as definições a seguir com seus respectivos conceitos:" 5 numbered concepts and 5 shuffled definitions with `( )` | sequence of numbers |
| T/F | "Assinale V para as afirmações verdadeiras e F para as falsas:" 6 to 8 items `a.` to `h.` | `V F F V ...` |
| Statements I to V | "Quais das seguintes afirmações são verdadeiras?" or "Quais das seguintes opções são falsas?", sometimes "...quanto a <assunto>?" | alternatives a) to e) with combinations ("II, IV e V.") |
| ENADE or POSCOMP | "*ENADE 2017* - " + a paragraph citing Tanenbaum or Oliveira, then "De acordo com o exposto, ..." | 5 short alternatives |
| Figure | "Complete a figura..." | in the quiz, replace it with describing the flow in text |

Alternate between asking for the true and the false ones: she does both, and it
catches whoever reads fast.

## How she builds the false items

- Swaps a concept's definition for its neighbor's (critical section and mutual
  exclusion; seek and latency; FIFO and LRU).
- Absolutes: "apenas", "exclusivamente", "todo tipo de", "nunca", "sempre".
- Inverts a comparison: "consome mais recursos do que", "tem mais privilégios
  que".
- A wrong example glued to a right definition: "`fork()`, utilizado para
  escrever em um arquivo".
- An incomplete statement treated as complete: "inclui apenas os estados novo,
  pronto, execução e terminado".

The true ones are textbook sentences, direct, sometimes with the English term in
italics (_thread_, _hardware_, _timesharing_).

## Content sources

P2 scope: Oliveira chapters 3, 5, 6 and 7 (concurrency and IPC, input and
output, physical memory, virtual memory). Not on the exam: file system,
virtualization, process scheduling. Disk scheduling is on. Terms and
definitions: `provas/p2/1-resumo.pdf` and the lessons in
`provas/p2/aulas/fontes/`. Where her slide and Oliveira diverge (memory-mapped
I/O vs I/O space), follow Oliveira and say in the grading that the slide swaps
the descriptions.
