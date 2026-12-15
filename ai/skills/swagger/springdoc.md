# springdoc (Spring Boot)

Como aplicar o SKILL.md quando o documento sai do springdoc. Referência: [springdoc.org](https://springdoc.org).

## Texto de campo: uma fonte só

Javadoc e `@Schema(description)` no mesmo campo divergem na primeira mudança. Escolha uma fonte por
projeto:

- **Javadoc como fonte**, com o [therapi-runtime-javadoc](https://springdoc.org/#javadoc-support): o
  comentário do método vira a `description` da operação, o `@return` a da resposta e o comentário do
  atributo (ou o `@param` do record, desde o springdoc 2.0.4) a da propriedade. Precisa da
  biblioteca **e** do processador de anotação `therapi-runtime-javadoc-scribe` no
  `maven-compiler-plugin`; sem o processador, falha calada. A partir daí o Javadoc desse DTO é texto
  do parceiro: nada de "o núcleo recusa", nome de classe ou detalhe interno.
- **`@Schema(description)` como fonte**, sem Javadoc repetindo o mesmo texto.

Com as duas presentes, a anotação vence.

## Restrição: no código, não no texto

O springdoc lê Bean Validation: `@NotNull`, `@NotBlank` e `@NotEmpty` viram `required`; `@Size`,
`@Min`, `@Max`, `@DecimalMin`, `@Pattern` viram restrição do esquema. Por isso a descrição não as
repete. Anotação que você não sabe se ele traduz (`@Digits`, `@Positive`): gere o JSON e olhe, em
vez de repetir a restrição à mão no `@Schema`.

Campo `String` com `@Pattern("A|B|C")` sai como `pattern`, não como `enum`, e o renderizador não
mostra a lista. Use um `enum` Java no DTO, ou `@Schema(allowableValues = {...})`, e diga o efeito de
cada valor na descrição quando o nome não basta.

## Definição por consumidor

Um `GroupedOpenApi` por consumidor, com id estável (`.group("api-v1")`) e nome de tela
(`.displayName(...)`). Filtre por caminho (`pathsToMatch`) ou por método
(`addOpenApiMethodFilter`). `springdoc.swagger-ui.urls-primary-name` escolhe a que abre primeiro.

O `GroupedOpenApi` só aplica o customizer que ele mesmo declara com `addOpenApiCustomizer`. Bean
global de `OpenApiCustomizer` não chega ao grupo.

Rotas do Spring Data REST e seus esquemas (`EntityModel...`, `CollectionModel...`) entram no
documento por outro caminho e não obedecem ao filtro de método. Se o `auditar.py` acusar esquema que
nenhuma rota usa, poda no customizer do grupo e confira de novo.

## Erro comum e exemplo

- Resposta que vale para todas as rotas (401, 429, 500): um `OpenApiCustomizer` cria em
  `components.responses` e põe o `$ref` em cada operação. Na rota, `@ApiResponse` só para o erro
  dela, com o quando na `description`.
- Exemplo de propriedade: `@Schema(example = "...")`. Corpo inteiro: `@ExampleObject` no
  `@RequestBody`/`@ApiResponse`, ou um arquivo JSON em `resources` aplicado por customizer, para que
  os exemplos compartilhem ids.
- Status de sucesso que não é 200: `@ResponseStatus` no método, ou o springdoc documenta 200.

## Documento inteiro

- `info`, `servers` e `securitySchemes` num `OpenApiCustomizer` do grupo, ou em
  `@OpenAPIDefinition`/`@SecurityScheme` num bean.
- `webhooks` exige OpenAPI 3.1 (`springdoc.api-docs.version=openapi_3_1`) e entra pelo customizer
  (`openApi.addWebhooks(nome, pathItem)`).
- Teste de contrato: grave `/v3/api-docs/<grupo>` num arquivo versionado (`docs/api/<grupo>.json`),
  compare no teste, e rode o `auditar.py` e o lint sobre esse arquivo na CI.
