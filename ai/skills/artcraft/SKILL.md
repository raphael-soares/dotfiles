---
name: artcraft
description: >
  Use para qualquer trabalho com um app do ArtCraft no PC fedora (VectorCraft,
  PhotoCraft, WordCraft, GridCraft ou qualquer outro Craft instalado): logo,
  vetor, ícone, foto, documento, planilha, PDF, vídeo, áudio; quando o dono pede
  para abrir a janela ou ver o trabalho no app, quer instalar um app novo, ou um
  servidor do app dá erro.
---

# Apps do ArtCraft

Cada app instalado vira um servidor MCP no omp com o nome do app (`vectorcraft`,
`wordcraft`, ...), servido por `craft-mcp <app>` do módulo `creative` do
dotfiles. Esta skill vale para todos: o que muda de um app para outro vem do
próprio servidor, não daqui. Como funciona por dentro: `docs/creative.md`.

## Começar em qualquer app

1. Escolha o app pelo trabalho e pelo formato nativo. Se o servidor não aparece
   no omp, o app não está instalado ou registrado (veja "App novo").
2. Leia as instruções que o servidor manda no `initialize` e liste os comandos
   (`command_list`, `list_commands` ou `commands`, conforme o app) antes de
   chamar algo. Os apps estão em alfa e renomeiam comandos entre versões: nunca
   use nome de comando de memória.
3. Trabalhe sem janela, em `~/Drive/Documents/<Área>/<projeto>/` (é o
   `~/Documents`; passe sempre o caminho real, `~/Drive/Documents`, porque o
   sandbox do app só enxerga esse), e salve no formato nativo do app.
   Exportação (SVG, PNG, PDF, DOCX...) só quando o dono pedir, ao lado do
   nativo.
4. Antes de dizer pronto, renderize (`render_preview`, `render_page`,
   `render_frame`, `screenshot`; o que o app tiver), olhe a imagem e corrija.

## Janela

- **Sem janela por padrão.** `open_window` só quando o dono pedir ("abre a
  janela", "quero ver", "me mostra no app"). Oferecer no fim está ok.
- **Antes de `open_window`:** salve e passe o caminho. O que não foi salvo no
  motor sem janela não vai para a janela.
- **Com a janela aberta** o dono também mexe. Leia o estado atual
  (`doc_inspect`, `inspect_document` ou o equivalente) antes de cada mudança e
  trabalhe no documento aberto, nunca numa cópia. Um pedido do dono vira um lote
  só (`command_batch`, `batch`) com rótulo legível, para um Ctrl+Z desfazer o
  pedido inteiro. Não chame `open_window` de novo.
- **Fechar é do dono.** Peça para ele fechar (e salvar, se quiser). Nunca
  `pkill`, menu Sair ou atalho.
- **Janela fechada:** a próxima chamada falha uma vez com "window was closed ...
  Open <caminho> to continue". Abra esse arquivo de novo antes de seguir.
- App sem porta em `creative/apps` não tem `open_window`: salve e diga o
  caminho, o dono abre à mão, sem histórico compartilhado.

## Erros

- Repasse a mensagem do servidor ao dono em vez de contornar.
- "close and reopen <App>": o app foi aberto antes do deploy e não escuta o
  agente. Peça para fechar e abrir de novo, depois `open_window` outra vez.
- "automation path rejected", "files confined" ou arquivo não encontrado: o app
  só lê e grava dentro de `~/Drive/Documents`. Copie o arquivo para lá.
- Servidor que cai no `initialize` com erro de flag: a versão nova do app mudou
  o `mcp`. Compare com `flatpak run --command=<app>-cli ai.storyteller.<app> mcp
  --help` e ajuste a linha dele em `creative/apps`.

## App novo

Nada de skill nova: basta registrar.

1. `flatpak install --user artcraft-oci ai.storyteller.<app>` (ou pelo ArtCraft
   Launcher).
2. Uma linha em `creative/apps` no dotfiles, com as flags de
   `<app>-cli mcp --help`: porta livre se o app tiver janela controlável,
   `token` se a ajuda pedir, `--compact` se a lista de ferramentas for enorme,
   raízes de automação em `~/Drive/Documents` se ele exigir.
3. `dotter deploy` no fedora e `/mcp reload` no omp.

O que valer a pena lembrar sobre o app novo entra em "Notas por app", em poucas
linhas.

## Notas por app

Armadilhas que o servidor não conta. App sem nota funciona só com o roteiro
acima.

**VectorCraft**
- Forma nova sai com contorno preto: `paint.setStroke {ids, none:true}`.
- `object.rotate` com ângulo positivo gira no sentido anti-horário na tela. Cópia
  em volta de um centro: `{ids, angle, origin:[cx,cy], copy:true}`.
- `paint.setFill` num grupo pinta os filhos.
- Exportar em tamanho de pixel: `document.export {path, scale}`, scale em pixels
  por ponto (viewBox 1000 para 1024 px é 1.024).
- Ícone e avatar: SVG à mão (grid 512 ou 1024, gradientes, `feDropShadow`) que o
  app renderiza e exporta. Confira 16, 32 e 48 px lado a lado; avatar de rede é
  quadrado cheio com o símbolo a ~0,79 do canvas, porque as redes recortam em
  círculo.
- Copiar forma de um bitmap: contorno da máscara (`skimage.measure.find_contours`)
  e ajuste de cúbicas por mínimos quadrados, dividindo onde o erro passar de
  ~3 px. Nada no olho.

**WordCraft**
- Posição: `{"path":[bloco], "off":n, "story":"body"}`; célula de tabela:
  `path:[bloco, linha, coluna, 0]`.
- Trocar parágrafos: `select.range {anchor, focus}` e `text.insert {text,
  paragraphs:true}`. Edite de baixo para cima para os índices não mudarem.
- Linha de tabela inserida herda o estilo Normal: normalize com
  `para.alignLeft`, `para.indents` e `para.lineSpacing`.

**PhotoCraft**
- Só aceita caminho dentro de `~/Drive/Documents`.
