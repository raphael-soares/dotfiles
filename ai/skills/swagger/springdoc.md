# springdoc (Spring Boot)

How to apply SKILL.md when the document comes from springdoc. Reference: [springdoc.org](https://springdoc.org).

## Field text: one source only

Javadoc and `@Schema(description)` on the same field diverge on the first change. Pick one source per
project:

- **Javadoc as the source**, with [therapi-runtime-javadoc](https://springdoc.org/#javadoc-support):
  the method comment becomes the operation `description`, `@return` the response one, and the
  attribute comment (or the record `@param`, since springdoc 2.0.4) the property one. It needs the
  library **and** the `therapi-runtime-javadoc-scribe` annotation processor in the
  `maven-compiler-plugin`; without the processor it fails silently. From then on the Javadoc of that
  DTO is partner-facing text: no "the core rejects", class names or internal detail.
- **`@Schema(description)` as the source**, with no Javadoc repeating the same text.

With both present, the annotation wins.

## Constraint: in the code, not in the text

springdoc reads Bean Validation: `@NotNull`, `@NotBlank` and `@NotEmpty` become `required`; `@Size`,
`@Min`, `@Max`, `@DecimalMin`, `@Pattern` become schema constraints. That is why the description does
not repeat them. An annotation you do not know it translates (`@Digits`, `@Positive`): generate the
JSON and look, instead of repeating the constraint by hand in `@Schema`.

A `String` field with `@Pattern("A|B|C")` comes out as `pattern`, not as `enum`, and the renderer
does not show the list. Use a Java `enum` in the DTO, or `@Schema(allowableValues = {...})`, and say
the effect of each value in the description when the name is not enough.

## Definition per consumer

One `GroupedOpenApi` per consumer, with a stable id (`.group("api-v1")`) and a screen name
(`.displayName(...)`). Filter by path (`pathsToMatch`) or by method
(`addOpenApiMethodFilter`). `springdoc.swagger-ui.urls-primary-name` picks which one opens first.

`GroupedOpenApi` only applies the customizer it declares itself with `addOpenApiCustomizer`. A
global `OpenApiCustomizer` bean does not reach the group.

Spring Data REST routes and their schemas (`EntityModel...`, `CollectionModel...`) enter the
document by another path and ignore the method filter. If `audit.py` flags a schema that no route
uses, prune it in the group customizer and check again.

## Common error and example

- A response that holds for all routes (401, 429, 500): an `OpenApiCustomizer` creates it in
  `components.responses` and puts the `$ref` in each operation. On the route, `@ApiResponse` only for
  its own error, with the when in the `description`.
- Property example: `@Schema(example = "...")`. Whole body: `@ExampleObject` in
  `@RequestBody`/`@ApiResponse`, or a JSON file in `resources` applied by a customizer, so the
  examples share ids.
- A success status that is not 200: `@ResponseStatus` on the method, or springdoc documents 200.

## Whole document

- `info`, `servers` and `securitySchemes` in a group `OpenApiCustomizer`, or in
  `@OpenAPIDefinition`/`@SecurityScheme` on a bean.
- `webhooks` requires OpenAPI 3.1 (`springdoc.api-docs.version=openapi_3_1`) and enters through the
  customizer (`openApi.addWebhooks(name, pathItem)`).
- Contract test: write `/v3/api-docs/<group>` to a versioned file (`docs/api/<group>.json`),
  compare it in the test, and run `audit.py` and the lint on that file in CI.
