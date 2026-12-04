#!/usr/bin/env python3
"""Build SapphireNights.rbxlx from src/ without needing Rojo.

Mirrors default.project.json: *.server.luau -> Script, *.client.luau ->
LocalScript, other *.luau -> ModuleScript. Open the output in Roblox Studio.
Usage: python3 tools/build_place.py [output.rbxlx]
"""
import os
import sys
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MAPPING = [  # (service class, folder chain, source dir); None = scripts go straight in the service
    ("ReplicatedFirst", None, "src/first"),
    ("ReplicatedStorage", ["Shared"], "src/shared"),
    ("ServerScriptService", ["Server"], "src/server"),
    ("StarterPlayer", ["StarterPlayerScripts", "Client"], "src/client"),
]
ref_counter = [0]


def ref():
    ref_counter[0] += 1
    return "RBX%d" % ref_counter[0]


def cdata(text):
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def item(cls, name, children="", source=None):
    props = '<string name="Name">%s</string>' % escape(name)
    if source is not None:
        props += '<ProtectedString name="Source">%s</ProtectedString>' % cdata(source)
    return '<Item class="%s" referent="%s"><Properties>%s</Properties>%s</Item>\n' % (
        cls, ref(), props, children)


def scripts_in(directory):
    out = ""
    for fname in sorted(os.listdir(directory)):
        path = os.path.join(directory, fname)
        if not fname.endswith(".luau"):
            continue
        with open(path, encoding="utf-8") as f:
            source = f.read()
        if fname.endswith(".server.luau"):
            cls, name = "Script", fname[: -len(".server.luau")]
        elif fname.endswith(".client.luau"):
            cls, name = "LocalScript", fname[: -len(".client.luau")]
        else:
            cls, name = "ModuleScript", fname[: -len(".luau")]
        out += item(cls, name, source=source)
    return out


def main():
    output = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "SapphireNights.rbxlx")
    body = item("Workspace", "Workspace")
    for service, chain, src in MAPPING:
        if chain is None:
            body += item(service, service, scripts_in(os.path.join(ROOT, src)))
            continue
        inner = item("Folder", chain[-1], scripts_in(os.path.join(ROOT, src)))
        for name in reversed(chain[:-1]):
            cls = "StarterPlayerScripts" if name == "StarterPlayerScripts" else "Folder"
            inner = item(cls, name, inner)
        body += item(service, service, inner)
    xml = ('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
           'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
           'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">\n'
           + body + "</roblox>\n")
    with open(output, "w", encoding="utf-8") as f:
        f.write(xml)
    print("Wrote", output)


if __name__ == "__main__":
    main()
