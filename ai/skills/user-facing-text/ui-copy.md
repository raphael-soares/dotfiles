# UI copy cards

One card per kind of text on a screen. Each card says what the sentence must
carry and in which order; the examples show the text itself, in pt-BR (Ruim/Bom)
and in English (Bad/Good).

The project's vocabulary (its glossary, its banned words, its status labels)
lives in the project's repository and wins over these cards. Where the sources
disagree, the cards keep sentence case and no exclamation mark: the gov.br
guide asks for Title Case buttons and "sucesso!", the owner's products do not.

Rules for every card:

- Sentence case, no Title Case. No exclamation mark, no emoji.
- No em dash or en dash between words. A lone dash as an empty value is fine.
- The word the user uses in their work, never the team's or the code's.
- No status code, stack, or technical name ("500", "payload", "null").
- No "Ops", no joke, no blame ("você digitou errado").

## Button

Rule: a verb in the infinitive that says what happens, plus the object when the
verb alone is ambiguous. Never "OK", "Sim" or "Confirmar" alone. A button that
only navigates names the destination. An icon-only button gets an `aria-label`
with the same verb.

| Ruim | Bom |
|---|---|
| OK | Salvar paciente |
| Sim / Não | Excluir / Cancelar |
| Clique aqui | Ver agenda |

| Bad | Good |
|---|---|
| OK | Save patient |
| Yes / No | Delete / Cancel |
| Click here | Open schedule |

## Field label and help

Rule: the label is the noun of the data, at most three words, above the field.
Required has no mark; optional says "(opcional)" or "(optional)". Help goes
under the field and says the format or where to find the data, in one
sentence.

| Ruim | Bom |
|---|---|
| Informe aqui o CPF do paciente * | CPF |
| Nº Cart. | Número da carteirinha |
| Ajuda: campo de e-mail | Enviamos o convite para este e-mail. |

| Bad | Good |
|---|---|
| Please enter the patient's ID * | Patient ID |
| Tel. No. | Phone |
| Help: email field | The invitation goes to this address. |

## Placeholder

Rule: an example of a valid value, or nothing. Never the label, never an
instruction the user needs after typing starts.

| Ruim | Bom |
|---|---|
| Digite o nome | Maria da Silva |
| CPF | 000.000.000-00 |

| Bad | Good |
|---|---|
| Type the name | Jane Doe |
| Date | 2026-03-14 |

## Error

Rule: what went wrong, then what to do, in that order. On the field when it
belongs to a field; in the area when an area failed, with a retry. Never the
look of an empty state.

| Ruim | Bom |
|---|---|
| Valor inválido | O CPF tem 11 dígitos. Confira o número. |
| Erro 500 | Não foi possível carregar os pacientes. Tente novamente. |
| Você digitou o e-mail errado | Informe o e-mail no formato nome@dominio.com. |

| Bad | Good |
|---|---|
| Invalid value | The ID has 11 digits. Check the number. |
| Error 500 | Patients could not load. Try again. |
| You typed the email wrong | Enter the email as name@domain.com. |

## Empty

Rule: what the list holds and why it is empty, then the way out when there is
one (usually the create action). One sentence, plus the button.

| Ruim | Bom |
|---|---|
| Nada aqui | Nenhum convênio cadastrado. [Cadastrar convênio] |
| Você não possui pacientes :( | Os pacientes que você atender aparecem aqui. |

| Bad | Good |
|---|---|
| Nothing here | No health plans yet. [Add health plan] |
| You have no patients :( | Patients you see will show up here. |

## Empty because of a filter

Rule: say that the filter caused it, and offer to clear it. Never the same text
as the empty state, never a create action.

| Ruim | Bom |
|---|---|
| Nenhum convênio cadastrado. | Nenhum resultado com esses filtros. [Limpar filtros] |
| Não encontramos nada! | Nenhum paciente com "Silva". [Limpar busca] |

| Bad | Good |
|---|---|
| No health plans yet. | No results with these filters. [Clear filters] |
| We couldn't find anything! | No patient named "Silva". [Clear search] |

## Confirmation of a destructive action

Rule: the title is a question with the object; the description is the
consequence, including what cannot be undone; the button repeats the verb of
the question. Only for what cannot be undone; what can be undone does not ask.

| Ruim | Bom |
|---|---|
| Tem certeza? [Sim] | Desativar o convênio Unimed? A clínica deixa de agendar por ele. [Desativar] |
| Atenção! Deseja continuar? [Confirmar] | Excluir "Laudo 2026.pdf"? A ação não pode ser desfeita. [Excluir documento] |

| Bad | Good |
|---|---|
| Are you sure? [Yes] | Deactivate the Unimed plan? The clinic stops booking with it. [Deactivate] |
| Warning! Continue? [Confirm] | Delete "Report 2026.pdf"? This cannot be undone. [Delete document] |

## Warning

Rule: the fact, then its effect on the user, then what they can do. One or two
sentences, no "Atenção" prefix: the component already looks like a warning.

| Ruim | Bom |
|---|---|
| Atenção: verifique seu cadastro | Seu cadastro é mantido pela operadora. Para corrigir algum dado, fale com ela. |
| Cuidado ao mudar o preço! | Isso muda o valor faturado em 3 convênios. |

| Bad | Good |
|---|---|
| Warning: check your profile | Your profile is managed by the plan. To fix a field, contact them. |
| Careful changing the price! | This changes the billed amount in 3 plans. |

## Success

Rule: the object and the past participle, nothing else. Shown only when the
result is not already visible on the screen.

| Ruim | Bom |
|---|---|
| Operação realizada com sucesso! | Agendamento remarcado. |
| Os dados foram salvos com êxito no sistema | Paciente salvo. |

| Bad | Good |
|---|---|
| Operation completed successfully! | Appointment moved. |
| The data was successfully saved to the system | Patient saved. |

## Loading

Rule: prefer the shape of the content (skeleton) over text. When text is
needed, the verb in the gerund with the object and "…" (the ellipsis
character), on the element that is waiting.

| Ruim | Bom |
|---|---|
| Carregando... (sozinho no meio da tela) | Salvando paciente… (no botão) |
| Aguarde | Enviando lote… |

| Bad | Good |
|---|---|
| Loading... (alone in the middle) | Saving patient… (on the button) |
| Please wait | Sending batch… |

Sources: TEAjudo `docs/design-system.md` (form, states and vocabulary), the
Unimed "Escrita" page in `@unimedsc/ui`, and the gov.br design system
microcopy guide (https://www.gov.br/ds/padroes/writing/microcopy).
