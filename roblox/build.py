#!/usr/bin/env python3
"""Assemble Frostbound - Roblox Edition into a Roblox place file.

    python3 roblox/build.py        ->  roblox/Frostbound.rbxlx  (+ roblox/sourcemap.json)

Folder layout under src/ maps 1:1 onto the Roblox tree:
  directory          -> Folder (or the service / special container of that name)
  Name.server.luau   -> Script
  Name.client.luau   -> LocalScript
  Name.luau          -> ModuleScript
Open the .rbxlx in Roblox Studio (File > Open from File) and publish it.
"""
import json
import os
import uuid
from xml.sax.saxutils import escape

ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(ROOT, "src")
OUT = os.path.join(ROOT, "Frostbound.rbxlx")

SPECIAL = {"StarterPlayerScripts": "StarterPlayerScripts", "StarterCharacterScripts": "StarterCharacterScripts"}


def rgb(r, g, b):
    return ("Color3", (r / 255, g / 255, b / 255))


# Properties set in the file (things scripts cannot change at runtime, or that
# should already look right in Studio's edit mode).
SERVICE_PROPS = {
    "Workspace": {
        "StreamingEnabled": ("bool", True),
        "StreamingMinRadius": ("int", 128),
        "StreamingTargetRadius": ("int", 1024),
        "FallenPartsDestroyHeight": ("float", -2000),
    },
    "Lighting": {
        "Technology": ("token", 4),  # Future: real-time shadows from every light
        "ClockTime": ("float", 17.4),
        "GeographicLatitude": ("float", 61),
        "Brightness": ("float", 3),
        "GlobalShadows": ("bool", True),
        "ShadowSoftness": ("float", 0.18),
        "EnvironmentDiffuseScale": ("float", 1),
        "EnvironmentSpecularScale": ("float", 1),
        "ExposureCompensation": ("float", 0.15),
        "Ambient": rgb(28, 32, 40),
        "OutdoorAmbient": rgb(118, 128, 148),
    },
    "Players": {
        "CharacterAutoLoads": ("bool", False),
    },
    "StarterPlayer": {
        "EnableMouseLockOption": ("bool", False),  # Shift = sprint
        "CameraMaxZoomDistance": ("float", 60),
        "CharacterWalkSpeed": ("float", 16),
    },
}
SERVICE_ORDER = ["Workspace", "Lighting", "Players", "ReplicatedStorage", "ServerScriptService",
                 "ServerStorage", "StarterGui", "StarterPack", "StarterPlayer", "SoundService"]


class Node:
    def __init__(self, name, cls, path=None, props=None):
        self.name, self.cls, self.path = name, cls, path
        self.props = dict(props or {})
        self.children = []


def script_node(path, fname):
    for suffix, cls in ((".server.luau", "Script"), (".client.luau", "LocalScript"), (".luau", "ModuleScript")):
        if fname.endswith(suffix):
            return Node(fname[: -len(suffix)], cls, path)
    return None


def scan(dirpath, name, cls):
    node = Node(name, cls)
    for entry in sorted(os.listdir(dirpath)):
        full = os.path.join(dirpath, entry)
        if os.path.isdir(full):
            node.children.append(scan(full, entry, SPECIAL.get(entry, "Folder")))
        else:
            sn = script_node(full, entry)
            if sn:
                node.children.append(sn)
    return node


def tree():
    services = {}
    for entry in sorted(os.listdir(SRC)):
        full = os.path.join(SRC, entry)
        if os.path.isdir(full):
            services[entry] = scan(full, entry, entry)
    for s in SERVICE_ORDER:
        services.setdefault(s, Node(s, s))
    for s, props in SERVICE_PROPS.items():
        services[s].props.update(props)
    # Terrain with animated grass (not scriptable at runtime)
    ws = services["Workspace"]
    ws.children.insert(0, Node("Terrain", "Terrain", props={"Decoration": ("bool", True)}))
    # StarterPlayer needs both script containers; an empty "Health" script
    # replaces Roblox's automatic health regeneration (food/water/warmth heal you instead)
    sp = services["StarterPlayer"]
    names = {c.name for c in sp.children}
    for n in ("StarterPlayerScripts", "StarterCharacterScripts"):
        if n not in names:
            sp.children.append(Node(n, n))
    scs = next(c for c in sp.children if c.name == "StarterCharacterScripts")
    if not any(c.name == "Health" for c in scs.children):
        h = Node("Health", "Script")
        h.source = "-- Frostbound: disables the default health regeneration.\n"
        scs.children.append(h)
    order = {n: i for i, n in enumerate(SERVICE_ORDER)}
    return sorted(services.values(), key=lambda n: order.get(n.name, 99))


def cdata(text):
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def prop_xml(name, kind, value):
    if kind == "bool":
        return f'<bool name="{name}">{"true" if value else "false"}</bool>'
    if kind in ("int", "token"):
        return f'<{kind} name="{name}">{int(value)}</{kind}>'
    if kind == "float":
        return f'<float name="{name}">{float(value)}</float>'
    if kind == "Color3":
        r, g, b = value
        return f'<Color3 name="{name}"><R>{r:.6f}</R><G>{g:.6f}</G><B>{b:.6f}</B></Color3>'
    if kind == "string":
        return f'<string name="{name}">{escape(value)}</string>'
    raise ValueError(kind)


def item_xml(node, out, depth=1):
    ind = "\t" * depth
    out.append(f'{ind}<Item class="{node.cls}" referent="RBX{uuid.uuid4().hex.upper()}">')
    out.append(f"{ind}\t<Properties>")
    out.append(f'{ind}\t\t<string name="Name">{escape(node.name)}</string>')
    src = getattr(node, "source", None)
    if node.path:
        with open(node.path, encoding="utf-8") as f:
            src = f.read()
    if src is not None:
        out.append(f'{ind}\t\t<ProtectedString name="Source">{cdata(src)}</ProtectedString>')
    for k, (kind, v) in node.props.items():
        out.append(f"{ind}\t\t{prop_xml(k, kind, v)}")
    out.append(f"{ind}\t</Properties>")
    for c in node.children:
        item_xml(c, out, depth + 1)
    out.append(f"{ind}</Item>")


def sourcemap(node):
    d = {"name": node.name, "className": node.cls}
    if node.path:
        d["filePaths"] = [os.path.relpath(node.path, ROOT)]
    if node.children:
        d["children"] = [sourcemap(c) for c in node.children]
    return d


def main():
    services = tree()
    out = ['<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
           'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
           'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
           "\t<External>null</External>", "\t<External>nil</External>"]
    for s in services:
        item_xml(s, out)
    out.append("</roblox>")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out) + "\n")
    dm = {"name": "Frostbound", "className": "DataModel", "children": [sourcemap(s) for s in services]}
    with open(os.path.join(ROOT, "sourcemap.json"), "w") as f:
        json.dump(dm, f, indent=1)
    n_scripts = sum(1 for line in out if 'name="Source"' in line)
    print(f"wrote {os.path.relpath(OUT, os.path.dirname(ROOT))}  ({os.path.getsize(OUT) // 1024} KB, {n_scripts} scripts)")


if __name__ == "__main__":
    main()
