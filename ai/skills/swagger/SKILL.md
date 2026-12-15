---
name: swagger
description: Use ao escrever, revisar ou gerar documentação OpenAPI/Swagger de uma API (springdoc, @Operation, @Schema, @ApiResponse, swagger-ui, /v3/api-docs, Scalar, Redoc, JSON ou YAML de contrato), ao separar definições por consumidor, e quando o Swagger saiu com cara de texto de IA, campo sem descrição, exemplo "string", esquema interno vazando ou a mesma frase repetida em toda rota.
---

# Swagger

O leitor tem o documento e um terminal, mais nada. Cada texto do documento responde a uma pergunta
que o esquema não responde. O que o esquema já diz (tipo, obrigatório, enum, tamanho) não vira
prosa, e fato que você não achou no código, no contrato ou no contexto dado não entra.

Fontes: [Google AIP-192](https://google.aip.dev/192) (o que perguntar a cada campo),
[OpenAPI Initiative](https://learn.openapis.org/specification/docs.html) e
[Scalar](https://scalar.com/learn/openapi/openapi-documentation) (onde cada texto aparece),
[Elastic](https://www.elastic.co/docs/contribute-docs/api-docs/guidelines) (summary, enum, exemplo).
Stack Spring: leia também [springdoc.md](springdoc.md).

## Um documento por consumidor

Quem integra recebe só a definição dele. Rota, esquema e texto da tela interna não aparecem na
definição do parceiro, nem como esquema solto em `components`. Nome técnico e estável: o id do grupo
(`api-v1`, `autsc`) vai para a URL do JSON e para o gerador de cliente de quem integrou; o título
pode mudar, o id não.

## Onde cada coisa vai

| Campo | O que é |
|---|---|
| `info.title` | Nome do produto e da API: `Auditoria Centralizada: API v1` |
| `info.description` | Até 40 linhas, nesta ordem: uma frase do que a API faz; como obter a credencial; uma chamada pronta para colar (curl) com a resposta; servidores; convenções (paginação, limite, idempotência, formato de erro), uma linha cada; ordem das chamadas, se existir, em lista numerada de uma linha por passo. Tutorial longo vai para guia à parte, ligado por `externalDocs` |
| `servers` | URL real de cada ambiente, com `description` (`Homologação`) |
| `components.securitySchemes` | O esquema real (`oauth2` `clientCredentials` com `tokenUrl`, `http basic`), com `description` de como obter a credencial e quanto o token vale. Aplicado em `security` global; a rota de token declara o dela |
| `tags[].description` | Uma frase: o que o recurso é |
| `summary` | Verbo no infinitivo, até 45 caracteres, sem ponto, sem parêntese, sem repetir o caminho: `Encerrar guia` |
| `operationId` | camelCase, único, verbo primeiro: `encerrarGuia` |
| `description` da operação | Só o que muda o uso desta rota: efeito colateral, idempotência, ordem em relação a outra rota, regra de negócio que muda a resposta. Primeira frase em terceira pessoa, começando pelo verbo: `Registra o desfecho...`. Nada a dizer além do summary: omita |
| propriedade e parâmetro | Uma ou duas frases que respondem, das perguntas abaixo, as que se aplicam |
| enum | O efeito de cada valor, quando o nome não basta: `` `CANCELADA`: tira a guia da fila sem parecer `` |
| resposta | Quando acontece **nesta** rota: `Item que não casa com nenhum item da guia`, nunca `Unprocessable Entity` |
| erro comum a todas as rotas (401, 429, 500) | Uma vez, em `components.responses`, e cada rota aponta com `$ref` |
| exemplo | Todo corpo de pedido e de resposta 2xx. Valor fictício no formato válido, que passa no esquema, e os mesmos ids de uma rota para a outra (o `guiaId` criado no envio é o que aparece no encerramento). Nunca dado real: cartão, CPF, código de operadora de verdade |
| webhook (3.1) | Em `webhooks`: corpo, cabeçalhos, assinatura, prazo de resposta e reentrega |

## As perguntas de cada campo (AIP-192)

Responda só as que se aplicam, e só com o que achou:

- O que é, e de onde vem o valor (`o guiaId devolvido em POST /guias`)?
- Unidade (centavos, segundos, bytes) e formato (ISO 8601, E.164)?
- Faixa e limite, inclusivo ou não? O que acontece acima do limite: recusa ou corta?
- Quando vem preenchido? O que vale quando falta (`sem ate, vale o momento da chamada`)?
- Repetir a chamada muda algo?

Restrição vai no esquema (`required`, `maxLength`, `minimum`, `pattern`, `enum`, `format`), não na
prosa. O renderizador mostra, o validador cobra e o gerador de cliente tipa. Por isso a descrição
não diz "Obrigatório", "Opcional", "Número decimal" nem lista os valores do enum.

## Um fato, um lugar

| Fato | Lugar único |
|---|---|
| como obter o token, validade | `securitySchemes.description` e o passo de acesso do `info.description` |
| limite de chamadas | convenções do `info.description` e a resposta 429 compartilhada |
| formato de erro | convenções do `info.description` e o esquema de erro |
| regra de uma rota | `description` daquela rota |
| significado de um campo | a propriedade |

A `description` de uma operação não repete token, limite nem formato de erro. A resposta 200 não
repete a regra que a `description` da rota já disse.

## De onde vem cada fato

Fonte é o código (validação, serviço, tratador de erro, teste), o contexto que você recebeu e o
padrão público que o contrato adota, citado pelo nome (TISS, RFC 9457, ISO 8601). O resto não entra
no documento: vai para a lista de perguntas abertas no relatório ou no corpo da PR. Descrição
inventada é pior que ausente, porque o parceiro confia nela.

- **Status de erro:** comece pelo tratador global (`@ControllerAdvice`, filtro, middleware), que diz
  o que a validação e o "não encontrado" devolvem. Declare cada status que achou, com o quando.
  Status que você não achou não entra, e `default` não ocupa o lugar de status conhecido.
- **Campo óbvio** ganha a frase curta que diz de quem é o dado: `Data de nascimento do
  beneficiário.`
- **Campo cujo sentido você não sabe** (`viaDoCartao`, `registroAnvisa` sem o código dizer o que
  guarda) fica sem `description` e vai para a lista. O auditor acusa, e você justifica o achado no
  relatório. Frase deduzida do nome não conta como descrição.

## Forma do texto

- Frase curta, voz ativa, termo do glossário do projeto, um nome por conceito (`cliente` ou
  `operadora`, não os dois).
- Nome de campo, valor e rota em `código`.
- Cabeçalho e tabela só em `info.description` e em `tags`. Nada de HTML.
- Lista em prosa simples. Rótulo em negrito abrindo cada item ou parágrafo (`**Reenvio:** ...`) não.
- Cada frase traz um fato que dá para conferir: campo, número, status, valor, rota. Frase sem nenhum
  sai.

## Ruim e bom

Tirados de documentos reais gerados sem esta skill:

| Ruim | Bom |
|---|---|
| `desfecho`: `Desfecho da guia na operadora. Obrigatório.` | `desfecho`: `Como o cliente resolveu a guia do lado dele.` (enum e `required` no esquema) |
| `quantidadeAutorizada`: `Quantidade que a operadora autorizou. Opcional. Número decimal.` | `quantidadeAutorizada`: `Quantidade que o cliente autorizou para o item.` |
| summary `Cancela a guia (o cliente desistiu da auditoria)` | summary `Cancelar guia`; a razão vai na `description` |
| 401 `Sem token, token expirado...` copiado em 11 rotas | `components.responses.SemToken` e `$ref` nas 11 |
| 200 `OK` | `Desfecho recebido.` (o que `repetido` quer dizer fica na propriedade) |
| `info.description` de 124 linhas com o fluxo inteiro em prosa | 30 linhas na ordem da tabela, fluxo em passos de uma linha, resto em guia à parte |
| descrição de `registroAnvisa` deduzida do nome, status 409 que o contexto não citava | campo descrito só com o que o código diz; 409 na lista de perguntas abertas |
| `**Autenticação.** ... **Limite de uso.** ... **Erros.** ...` | `## Acesso` com o curl; convenções em lista de uma linha cada |

## Conferência, sempre, antes de dizer que terminou

1. Gere o JSON que o consumidor recebe (o endpoint real, não o arquivo que você imagina).
2. Rode `python3 <dir-da-skill>/scripts/auditar.py <doc.json>`. Conserte até sair com 0, ou
   justifique no relatório cada achado que fica (um por um, com o motivo).
3. Rode o lint do projeto, se houver (Spectral, Redocly, vacuum).
4. Leia o documento como o parceiro: só com ele, dá para pegar o token e fazer a primeira chamada?
   Abra no Swagger UI ou no Scalar e confira o que aparece na tela, não só o JSON.
5. No relatório: o que mudou, os números do auditor antes e depois, e as perguntas abertas.

## Erros que se repetem

- Despejar o guia inteiro no `info.description`.
- Descrever campo repetindo o tipo, o `required` ou o enum.
- Copiar a mesma resposta de erro em cada rota em vez de `components.responses`.
- Deixar a definição do parceiro herdar esquema da API interna.
- Inventar status, limite ou significado de campo para "completar" o documento.
- Exemplo com `"string"` e `0`, ou com dado real.
