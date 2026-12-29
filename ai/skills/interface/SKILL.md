---
name: interface
description: Use before creating or changing any screen, component, dialog, form, list, window or panel, in any stack (web, Vue, React, egui, GTK, QML), and when a UI change comes back with missing states, invented components or a layout that breaks on a phone.
---

# Interface: a screen that fits the system it lives in

The project's design system wins over this skill. This skill is the order of
work around it, and the baseline when the project has none.

## 1. Brief

One line each: who uses the screen, to do what, with which data, and who may
do what (roles that see or act differently).

## 2. Project layer

Look for the project's design system before anything else:

- a skill about it (the pointer in `CLAUDE.md` or `AGENTS.md`),
- `docs/design-system.md`, `docs/PADROES-DE-TELA.md` or a guidelines folder,
- an MCP of the component package.

When there is one, follow its screen-type table and open its reference file for
the type. Copy from that file, not from the nearest screen: the nearest screen
may be the old pattern.

## 3. Sketch, before code

Write this block in your reply, filled. Every slot is required; "n/a" needs the
reason.

```
Screen type:    <one type from the project's list>
Reference file: <path, or "none: no design system">
Components:     <the real names in the project, nothing invented>
States:
  loading:            <what shows, in the shape of the content>
  empty:              <sentence + the way out>
  empty by filter:    <sentence + clear filters; never the empty text>
  error:              <sentence + retry; never the look of empty>
  no permission:      <what this role sees, or n/a: one role>
  long, dense data:   <longest name, 200 rows, 5 tags: what wraps, cuts, pages>
Copy:           <every button, title and message, per the UI copy cards>
```

A component the project does not have does not exist. Need something close to
an existing one? Generalize that one (a prop, a variant); do not build a
parallel one.

Copy follows `user-facing-text/ui-copy.md` and the project's vocabulary.

## 4. Code

The edit check (`ui-check`, or the project's own hook) reports lint and global
rule errors after each edit. Fix them before the next file. A bypass
(`eslint-disable`, `@ts-ignore`) only with the reason after ` -- `, and only
when the rule is wrong for this line, never to get past it.

At the end of the turn the type check of the edited files runs; its errors come
back as a follow-up. Fix them; do not cast them away with `any`.

## 5. Look at it

At most three rounds of look and fix, each with the long, dense data of the
sketch, not with three short rows.

- Web: 375 px and 1280 px wide. Use the project's screenshot script when it has
  one (`scripts/prints <routes>` in TEAjudo), else the omp browser. Nothing
  scrolls sideways at 375 px.
- Desktop: the project's accessibility-tree tests (`egui_kittest` in egui apps)
  and a `computer` screenshot of the running app.
- Look at every state of the sketch, not only the filled one.

## 6. Review

Hand the changed files and the screenshots to `screen-reviewer`, or to the
project's own reviewer when it has one. Fix what it marks as error before
saying the screen is done.

## Baseline without a design system

- Dense application screens, not landing pages: no hero, no marketing card
  grid, no gradient.
- The platform's guidelines: GNOME HIG and Adwaita for GTK, the repository's
  own theme and widget module for egui, the shell's widgets for Noctalia (QML),
  the component library's defaults for web.
- One primary action per view; the rest are secondary or in a menu.
- Touch targets of at least 44 px on touch screens.

## Red flags

| Thought | Reality |
|---|---|
| "EmptyState covers empty and no results" | Two states, two texts: the filtered one offers to clear the filter. |
| "The owner is in a hurry, one screenshot is enough" | Two widths and the long data, or the phone layout ships broken. |
| "This screen is like that one, I'll copy it" | Copy the reference file of the type; the neighbour may be old. |
| "The lint rule is too strict here" | Fix the line. A bypass needs a reason a reviewer accepts. |
| "I'll add a small component for this" | Look for the existing one and generalize it. |
