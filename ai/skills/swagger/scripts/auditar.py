"""Audita um documento OpenAPI 3.x em JSON contra as regras da skill swagger.

Uso: python3 auditar.py doc.json [doc2.json ...]
Sai com 1 se achar qualquer problema. YAML: converta antes (yq -o json).
"""
import json
import re
import sys
from collections import defaultdict

METODOS = ("get", "put", "post", "delete", "patch", "head", "options")
FRASE_DE_STATUS = {"ok", "created", "accepted", "no content", "bad request", "unauthorized", "forbidden",
                   "not found", "conflict", "unprocessable entity", "too many requests",
                   "internal server error", "default response", "sucesso", "erro", "success", "error"}
ECO_DO_ESQUEMA = re.compile(r"\b(obrigat[oó]ri[oa]|opcional|n[uú]mero decimal|n[uú]mero inteiro|booleano|"
                            r"do tipo|campo de texto|string|integer|boolean)\b", re.I)
ROTULO_EM_NEGRITO = re.compile(r"^\s*(?:[-*]\s+)?\*\*[^*\n]{1,40}?[:.]?\*\*:?", re.M)
TRACO_LONGO = re.compile("[\u2013\u2014]")
LIMITE_INFO = 40
LIMITE_SUMMARY = 45
AMOSTRA = 8


def textos(no, caminho="#"):
    if isinstance(no, dict):
        for chave, valor in no.items():
            if chave in ("description", "summary") and isinstance(valor, str):
                yield f"{caminho}/{chave}", valor
            elif chave not in ("example", "examples", "value"):
                yield from textos(valor, f"{caminho}/{chave}")
    elif isinstance(no, list):
        for i, valor in enumerate(no):
            yield from textos(valor, f"{caminho}/{i}")


def propriedades(no, caminho="#"):
    if isinstance(no, dict):
        for nome, p in (no.get("properties") or {}).items():
            yield f"{caminho}/properties/{nome}", nome, p
        for chave, valor in no.items():
            if chave not in ("example", "examples"):
                yield from propriedades(valor, f"{caminho}/{chave}")
    elif isinstance(no, list):
        for i, valor in enumerate(no):
            yield from propriedades(valor, f"{caminho}/{i}")


def refs(no):
    if isinstance(no, dict):
        if isinstance(no.get("$ref"), str):
            yield no["$ref"]
        for valor in no.values():
            yield from refs(valor)
    elif isinstance(no, list):
        for valor in no:
            yield from refs(valor)


def esquemas_soltos(doc):
    esquemas = (doc.get("components") or {}).get("schemas") or {}
    prefixo = "#/components/schemas/"
    vistos, fila = set(), list(refs({k: doc.get(k) for k in ("paths", "webhooks")}))
    for nome in ("responses", "parameters", "requestBodies", "headers"):
        fila += list(refs((doc.get("components") or {}).get(nome) or {}))
    while fila:
        ref = fila.pop()
        if ref.startswith(prefixo):
            nome = ref[len(prefixo):]
            if nome not in vistos and nome in esquemas:
                vistos.add(nome)
                fila += list(refs(esquemas[nome]))
    return sorted(set(esquemas) - vistos)


def resolver(doc, esquema):
    ref = esquema.get("$ref") if isinstance(esquema, dict) else None
    if isinstance(ref, str) and ref.startswith("#/components/schemas/"):
        return ((doc.get("components") or {}).get("schemas") or {}).get(ref.rsplit("/", 1)[1]) or {}
    return esquema


def operacoes(doc):
    for grupo in ("paths", "webhooks"):
        for caminho, item in (doc.get(grupo) or {}).items():
            for metodo, op in item.items():
                if metodo in METODOS and isinstance(op, dict):
                    yield f"{metodo.upper()} {caminho}", op


def frases(texto):
    limpo = re.sub(r"`[^`]*`", "`x`", texto)
    for frase in re.split(r"(?<=[.!?])\s+|\n+", limpo):
        frase = frase.strip(" -*").lower()
        if len(frase.split()) >= 6:
            yield frase


def auditar(doc):
    achados = defaultdict(list)
    info = doc.get("info") or {}
    linhas = len((info.get("description") or "").splitlines())
    if linhas > LIMITE_INFO:
        achados["info.description longa"].append(f"{linhas} linhas (teto {LIMITE_INFO}); tutorial vai para guia à parte")
    if not doc.get("servers"):
        achados["sem servers"].append("o leitor não sabe para onde mandar a primeira chamada")
    if not doc.get("security") and not all(op.get("security") is not None for _, op in operacoes(doc)):
        achados["sem security"].append("declare o esquema e aplique global ou por operação")

    for onde, nome, p in propriedades(doc):
        if isinstance(p, dict) and not p.get("description") and not p.get("readOnly") and p.get("$ref") is None:
            achados["propriedade sem descrição"].append(onde)
        elif isinstance(p, dict) and p.get("$ref") is not None and not p.get("description"):
            achados["propriedade sem descrição"].append(onde + " ($ref sem description ao lado)")
        descricao = (p or {}).get("description") or ""
        if ECO_DO_ESQUEMA.search(descricao):
            achados["prosa que repete o esquema"].append(f"{onde}: {ECO_DO_ESQUEMA.search(descricao).group(0)!r}")
        valores = (p or {}).get("enum") or ((p or {}).get("items") or {}).get("enum") or []
        if len(valores) > 1 and all(str(v) in descricao for v in valores):
            achados["prosa que lista o enum"].append(f"{onde}: diga o efeito de cada valor, não a lista")

    for nome in esquemas_soltos(doc):
        achados["esquema que nenhuma rota usa"].append(nome)

    for rotulo, op in operacoes(doc):
        resumo = op.get("summary") or ""
        if not resumo:
            achados["operação sem summary"].append(rotulo)
        elif len(resumo) > LIMITE_SUMMARY or resumo.rstrip().endswith((".", ")")) or "(" in resumo:
            achados["summary fora do padrão"].append(f"{rotulo}: {resumo!r}")
        if not op.get("operationId"):
            achados["operação sem operationId"].append(rotulo)
        corpos = [("pedido", (op.get("requestBody") or {}).get("content") or {})]
        corpos += [(s, r.get("content") or {}) for s, r in (op.get("responses") or {}).items()
                   if s.startswith("2") and isinstance(r, dict)]
        for qual, conteudo in corpos:
            for tipo, media in conteudo.items():
                esquema = resolver(doc, media.get("schema") or {})
                if "json" in tipo and media.get("example") is None and not media.get("examples") \
                        and esquema.get("example") is None and not esquema.get("examples"):
                    achados["corpo sem exemplo"].append(f"{rotulo} {qual} {tipo}")
        for status, resposta in (op.get("responses") or {}).items():
            texto = ((resposta or {}).get("description") or "").strip().rstrip(".").lower()
            if "$ref" not in (resposta or {}) and texto in FRASE_DE_STATUS:
                achados["resposta sem quando"].append(f"{rotulo} {status}: {resposta.get('description')!r}")

    vistas = defaultdict(set)
    for onde, texto in textos(doc):
        for frase in frases(texto):
            vistas[frase].add(onde.split("/responses/")[0] if "/responses/" in onde else onde)
        if len(ROTULO_EM_NEGRITO.findall(texto)) >= 2:
            achados["rótulo em negrito em série"].append(onde)
        if TRACO_LONGO.search(texto):
            achados["travessão ou meia-risca"].append(onde)
    for frase, lugares in vistas.items():
        if len(lugares) >= 3:
            achados["mesma frase em vários lugares"].append(f"{len(lugares)}x: {frase[:90]}")
    return achados


def main(arquivos):
    falhou = False
    for arquivo in arquivos:
        with open(arquivo, encoding="utf-8") as f:
            achados = auditar(json.load(f))
        print(f"{arquivo}: {sum(map(len, achados.values()))} achados")
        for regra, itens in sorted(achados.items(), key=lambda kv: -len(kv[1])):
            falhou = True
            print(f"  {regra}: {len(itens)}")
            for item in itens[:AMOSTRA]:
                print(f"    {item}")
            if len(itens) > AMOSTRA:
                print(f"    ... mais {len(itens) - AMOSTRA}")
    return 1 if falhou else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
