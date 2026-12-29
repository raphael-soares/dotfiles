"""Audit an OpenAPI 3.x JSON document against the rules of the swagger skill.

Exits 1 on any finding. YAML: convert first (yq -o json).
The regexes match Portuguese text because the audited APIs are in Portuguese.
"""
import argparse
import json
import re
import sys
from collections import defaultdict

METHODS = ("get", "put", "post", "delete", "patch", "head", "options")
STATUS_PHRASES = {"ok", "created", "accepted", "no content", "bad request", "unauthorized", "forbidden",
                  "not found", "conflict", "unprocessable entity", "too many requests",
                  "internal server error", "default response", "sucesso", "erro", "success", "error"}
SCHEMA_ECHO = re.compile(r"\b(obrigat[oó]ri[oa]|opcional|n[uú]mero decimal|n[uú]mero inteiro|booleano|"
                         r"do tipo|campo de texto|string|integer|boolean)\b", re.I)
BOLD_LABEL = re.compile(r"^\s*(?:[-*]\s+)?\*\*[^*\n]{1,40}?[:.]?\*\*:?", re.M)
LONG_DASH = re.compile("[\u2013\u2014]")
INFO_LIMIT = 40
SUMMARY_LIMIT = 45
SAMPLE = 8


def texts(node, path="#"):
    if isinstance(node, dict):
        for key, value in node.items():
            if key in ("description", "summary") and isinstance(value, str):
                yield f"{path}/{key}", value
            elif key not in ("example", "examples", "value"):
                yield from texts(value, f"{path}/{key}")
    elif isinstance(node, list):
        for i, value in enumerate(node):
            yield from texts(value, f"{path}/{i}")


def properties(node, path="#"):
    if isinstance(node, dict):
        for name, prop in (node.get("properties") or {}).items():
            yield f"{path}/properties/{name}", name, prop
        for key, value in node.items():
            if key not in ("example", "examples"):
                yield from properties(value, f"{path}/{key}")
    elif isinstance(node, list):
        for i, value in enumerate(node):
            yield from properties(value, f"{path}/{i}")


def refs(node):
    if isinstance(node, dict):
        if isinstance(node.get("$ref"), str):
            yield node["$ref"]
        for value in node.values():
            yield from refs(value)
    elif isinstance(node, list):
        for value in node:
            yield from refs(value)


def orphan_schemas(doc):
    schemas = (doc.get("components") or {}).get("schemas") or {}
    prefix = "#/components/schemas/"
    seen, queue = set(), list(refs({k: doc.get(k) for k in ("paths", "webhooks")}))
    for name in ("responses", "parameters", "requestBodies", "headers"):
        queue += list(refs((doc.get("components") or {}).get(name) or {}))
    while queue:
        ref = queue.pop()
        if ref.startswith(prefix):
            name = ref[len(prefix):]
            if name not in seen and name in schemas:
                seen.add(name)
                queue += list(refs(schemas[name]))
    return sorted(set(schemas) - seen)


def resolve(doc, schema):
    ref = schema.get("$ref") if isinstance(schema, dict) else None
    if isinstance(ref, str) and ref.startswith("#/components/schemas/"):
        return ((doc.get("components") or {}).get("schemas") or {}).get(ref.rsplit("/", 1)[1]) or {}
    return schema


def operations(doc):
    for section in ("paths", "webhooks"):
        for path, item in (doc.get(section) or {}).items():
            for method, op in item.items():
                if method in METHODS and isinstance(op, dict):
                    yield f"{method.upper()} {path}", op


def sentences(text):
    clean = re.sub(r"`[^`]*`", "`x`", text)
    for sentence in re.split(r"(?<=[.!?])\s+|\n+", clean):
        sentence = sentence.strip(" -*").lower()
        if len(sentence.split()) >= 6:
            yield sentence


def audit(doc):
    findings = defaultdict(list)
    info = doc.get("info") or {}
    lines = len((info.get("description") or "").splitlines())
    if lines > INFO_LIMIT:
        findings["long info.description"].append(f"{lines} lines (limit {INFO_LIMIT}); move the tutorial to a separate guide")
    if not doc.get("servers"):
        findings["no servers"].append("the reader does not know where to send the first call")
    if not doc.get("security") and not all(op.get("security") is not None for _, op in operations(doc)):
        findings["no security"].append("declare the scheme and apply it globally or per operation")

    for where, name, prop in properties(doc):
        if isinstance(prop, dict) and not prop.get("description") and not prop.get("readOnly") and prop.get("$ref") is None:
            findings["property without description"].append(where)
        elif isinstance(prop, dict) and prop.get("$ref") is not None and not prop.get("description"):
            findings["property without description"].append(where + " ($ref with no sibling description)")
        description = (prop or {}).get("description") or ""
        if SCHEMA_ECHO.search(description):
            findings["prose that repeats the schema"].append(f"{where}: {SCHEMA_ECHO.search(description).group(0)!r}")
        values = (prop or {}).get("enum") or ((prop or {}).get("items") or {}).get("enum") or []
        if len(values) > 1 and all(str(v) in description for v in values):
            findings["prose that lists the enum"].append(f"{where}: state the effect of each value, not the list")

    for name in orphan_schemas(doc):
        findings["schema that no route uses"].append(name)

    for label, op in operations(doc):
        summary = op.get("summary") or ""
        if not summary:
            findings["operation without summary"].append(label)
        elif len(summary) > SUMMARY_LIMIT or summary.rstrip().endswith((".", ")")) or "(" in summary:
            findings["summary off the pattern"].append(f"{label}: {summary!r}")
        if not op.get("operationId"):
            findings["operation without operationId"].append(label)
        bodies = [("request", (op.get("requestBody") or {}).get("content") or {})]
        bodies += [(s, r.get("content") or {}) for s, r in (op.get("responses") or {}).items()
                   if s.startswith("2") and isinstance(r, dict)]
        for which, content in bodies:
            for media_type, media in content.items():
                schema = resolve(doc, media.get("schema") or {})
                if "json" in media_type and media.get("example") is None and not media.get("examples") \
                        and schema.get("example") is None and not schema.get("examples"):
                    findings["body without example"].append(f"{label} {which} {media_type}")
        for status, response in (op.get("responses") or {}).items():
            text = ((response or {}).get("description") or "").strip().rstrip(".").lower()
            if "$ref" not in (response or {}) and text in STATUS_PHRASES:
                findings["response without a when"].append(f"{label} {status}: {response.get('description')!r}")

    seen = defaultdict(set)
    for where, text in texts(doc):
        for sentence in sentences(text):
            seen[sentence].add(where.split("/responses/")[0] if "/responses/" in where else where)
        if len(BOLD_LABEL.findall(text)) >= 2:
            findings["bold labels in series"].append(where)
        if LONG_DASH.search(text):
            findings["em dash or en dash"].append(where)
    for sentence, places in seen.items():
        if len(places) >= 3:
            findings["same sentence in several places"].append(f"{len(places)}x: {sentence[:90]}")
    return findings


def main(argv):
    parser = argparse.ArgumentParser(description=__doc__.strip().splitlines()[0])
    parser.add_argument("files", nargs="+", metavar="doc.json", help="OpenAPI 3.x documents in JSON")
    failed = False
    for file in parser.parse_args(argv).files:
        with open(file, encoding="utf-8") as f:
            findings = audit(json.load(f))
        print(f"{file}: {sum(map(len, findings.values()))} findings")
        for rule, items in sorted(findings.items(), key=lambda kv: -len(kv[1])):
            failed = True
            print(f"  {rule}: {len(items)}")
            for item in items[:SAMPLE]:
                print(f"    {item}")
            if len(items) > SAMPLE:
                print(f"    ... {len(items) - SAMPLE} more")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
