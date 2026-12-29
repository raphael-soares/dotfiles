---
name: swagger
description: Use when writing, reviewing or generating OpenAPI/Swagger documentation for an API (springdoc, @Operation, @Schema, @ApiResponse, swagger-ui, /v3/api-docs, Scalar, Redoc, JSON or YAML contract), when splitting definitions per consumer, and when the Swagger came out sounding like AI text, with fields missing a description, "string" examples, internal schemas leaking or the same sentence repeated on every route.
---

# Swagger

The reader has the document and a terminal, nothing else. Every text in the document answers a
question the schema does not answer. What the schema already says (type, required, enum, length) does
not become prose, and a fact you did not find in the code, the contract or the given context does not
go in.

The APIs this skill targets are Unimed APIs in Portuguese: write the document texts (descriptions,
summaries, examples) in Portuguese. The Portuguese snippets below are the output language, not
instructions.

Sources: [Google AIP-192](https://google.aip.dev/192) (what to ask of each field),
[OpenAPI Initiative](https://learn.openapis.org/specification/docs.html) and
[Scalar](https://scalar.com/learn/openapi/openapi-documentation) (where each text appears),
[Elastic](https://www.elastic.co/docs/contribute-docs/api-docs/guidelines) (summary, enum, example).
Spring stack: also read [springdoc.md](springdoc.md).

## One document per consumer

Whoever integrates receives only their own definition. An internal route, schema or screen text does not
appear in the partner definition, not even as a loose schema in `components`. Technical and stable name:
the group id (`api-v1`, `autsc`) goes into the JSON URL and into the client generator of whoever
integrated; the title can change, the id cannot.

## Where each thing goes

| Field | What it is |
|---|---|
| `info.title` | Product and API name: `Auditoria Centralizada: API v1` |
| `info.description` | Up to 40 lines, in this order: one sentence on what the API does; how to get the credential; a ready-to-paste call (curl) with the response; servers; conventions (pagination, limit, idempotency, error format), one line each; order of calls, if any, as a numbered list with one line per step. A long tutorial goes in a separate guide, linked by `externalDocs` |
| `servers` | The real URL of each environment, with `description` (`Homologação`) |
| `components.securitySchemes` | The real scheme (`oauth2` `clientCredentials` with `tokenUrl`, `http basic`), with a `description` of how to get the credential and how long the token lasts. Applied in global `security`; the token route declares its own |
| `tags[].description` | One sentence: what the resource is |
| `summary` | Infinitive verb (Portuguese), up to 45 characters, no period, no parenthesis, not repeating the path: `Encerrar guia` |
| `operationId` | camelCase, unique, verb first: `encerrarGuia` |
| operation `description` | Only what changes the use of this route: side effect, idempotency, order relative to another route, business rule that changes the response. First sentence in third person, starting with the verb: `Registra o desfecho...`. Nothing to add beyond the summary: omit it |
| property and parameter | One or two sentences that answer, from the questions below, the ones that apply |
| enum | The effect of each value, when the name is not enough: `` `CANCELADA`: tira a guia da fila sem parecer `` |
| response | When it happens on **this** route: `Item que não casa com nenhum item da guia`, never `Unprocessable Entity` |
| error common to all routes (401, 429, 500) | Once, in `components.responses`, and each route points to it with `$ref` |
| example | Every request body and every 2xx response body. A fictional value in the valid format, that passes the schema, with the same ids from one route to the next (the `guiaId` created on submit is the one that appears on close). Never real data: card, CPF, real operator code |
| webhook (3.1) | In `webhooks`: body, headers, signature, response deadline and redelivery |

## The questions for each field (AIP-192)

Answer only the ones that apply, and only with what you found:

- What is it, and where does the value come from (`o guiaId devolvido em POST /guias`)?
- Unit (cents, seconds, bytes) and format (ISO 8601, E.164)?
- Range and limit, inclusive or not? What happens above the limit: refusal or truncation?
- When is it filled in? What applies when it is missing (`sem ate, vale o momento da chamada`)?
- Does repeating the call change anything?

A constraint goes in the schema (`required`, `maxLength`, `minimum`, `pattern`, `enum`, `format`), not
in the prose. The renderer shows it, the validator enforces it and the client generator types it. That is
why the description does not say "Obrigatório", "Opcional", "Número decimal" and does not list the enum
values.

## One fact, one place

| Fact | Only place |
|---|---|
| how to get the token, validity | `securitySchemes.description` and the access step of `info.description` |
| call limit | conventions of `info.description` and the shared 429 response |
| error format | conventions of `info.description` and the error schema |
| rule of one route | `description` of that route |
| meaning of a field | the property |

An operation `description` does not repeat token, limit or error format. The 200 response does not
repeat the rule the route `description` already stated.

## Where each fact comes from

The source is the code (validation, service, error handler, test), the context you were given and the
public standard the contract adopts, cited by name (TISS, RFC 9457, ISO 8601). The rest does not go in
the document: it goes to the open-questions list in the report or in the PR body. An invented description
is worse than a missing one, because the partner trusts it.

- **Error status:** start from the global handler (`@ControllerAdvice`, filter, middleware), which says
  what validation and "not found" return. Declare each status you found, with the when. A status you did
  not find does not go in, and `default` does not take the place of a known status.
- **Obvious field** gets the short sentence that says whose data it is: `Data de nascimento do
  beneficiário.`
- **A field whose meaning you do not know** (`viaDoCartao`, `registroAnvisa` where the code does not say
  what it stores) stays without a `description` and goes to the list. The auditor flags it, and you
  justify the finding in the report. A sentence deduced from the name does not count as a description.

## Text form

- Short sentence, active voice, term from the project glossary, one name per concept (`cliente` or
  `operadora`, not both).
- Field names, values and routes in `code`.
- Headings and tables only in `info.description` and in `tags`. No HTML.
- Lists in plain prose. A bold label opening each item or paragraph (`**Reenvio:** ...`) is not allowed.
- Each sentence carries a fact that can be checked: field, number, status, value, route. A sentence with
  none goes out.

## Bad and good

Taken from real documents generated without this skill:

| Bad | Good |
|---|---|
| `desfecho`: `Desfecho da guia na operadora. Obrigatório.` | `desfecho`: `Como o cliente resolveu a guia do lado dele.` (enum and `required` in the schema) |
| `quantidadeAutorizada`: `Quantidade que a operadora autorizou. Opcional. Número decimal.` | `quantidadeAutorizada`: `Quantidade que o cliente autorizou para o item.` |
| summary `Cancela a guia (o cliente desistiu da auditoria)` | summary `Cancelar guia`; the reason goes in the `description` |
| 401 `Sem token, token expirado...` copied on 11 routes | `components.responses.SemToken` and `$ref` on the 11 |
| 200 `OK` | `Desfecho recebido.` (what `repetido` means stays in the property) |
| 124-line `info.description` with the whole flow in prose | 30 lines in the order of the table, flow in one-line steps, the rest in a separate guide |
| `registroAnvisa` description deduced from the name, a 409 status the context never cited | field described only with what the code says; 409 in the open-questions list |
| `**Autenticação.** ... **Limite de uso.** ... **Erros.** ...` | `## Acesso` with the curl; conventions in a one-line-each list |

## Check, always, before saying you are done

1. Generate the JSON the consumer receives (the real endpoint, not the file you imagine).
2. Run `python3 <skill-dir>/scripts/audit.py <doc.json>`. Fix until it exits 0, or justify in the
   report each finding that stays (one by one, with the reason).
3. Run the project lint, if any (Spectral, Redocly, vacuum).
4. Read the document as the partner would: with only it, can they get the token and make the first call?
   Open it in Swagger UI or Scalar and check what shows on screen, not only the JSON.
5. In the report: what changed, the auditor numbers before and after, and the open questions.

## Recurring mistakes

- Dumping the whole guide into `info.description`.
- Describing a field by repeating the type, the `required` or the enum.
- Copying the same error response on every route instead of `components.responses`.
- Letting the partner definition inherit schemas from the internal API.
- Inventing a status, limit or field meaning to "complete" the document.
- An example with `"string"` and `0`, or with real data.
