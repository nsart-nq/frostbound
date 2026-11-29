#!/usr/bin/env python3
"""Generate the class/enum database for the Roblox simulator from luau-lsp's
globalTypes.d.luau and bundle the game sources as Luau strings."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "out")
DEFS = sys.argv[1] if len(sys.argv) > 1 else "/opt/luau/globalTypes.d.luau"
SRC = os.path.normpath(os.path.join(HERE, "..", "..", "src"))


def luastr(s):
    eq = "="
    while ("]" + eq + "]") in s:
        eq += "="
    return "[" + eq + "[" + s + "]" + eq + "]"


def gen_db():
    classes, enums = {}, {}
    cur = None
    head = re.compile(r"^declare extern type (\w+)(?: extends (\w+))? with(.*)$")
    for line in open(DEFS, encoding="utf-8"):
        line = line.rstrip("\n")
        m = head.match(line)
        if m:
            name, sup, rest = m.group(1), m.group(2), m.group(3).strip()
            if name.startswith("Enum") and name.endswith("_INTERNAL"):
                cur = ("enum", name[4:-9])
                enums[cur[1]] = []
            elif name.startswith("Enum") and sup == "EnumItem":
                cur = None
            else:
                cur = ("class", name)
                classes[name] = {"s": sup, "p": {}, "m": set(), "e": set()}
            if rest == "end":
                cur = None
            continue
        if cur is None:
            continue
        s = line.strip()
        if s == "end":
            cur = None
            continue
        if not s or s.startswith("@"):
            continue
        if cur[0] == "enum":
            mm = re.match(r"^(\w+): Enum\w+$", s)
            if mm:
                enums[cur[1]].append(mm.group(1))
            continue
        c = classes[cur[1]]
        mm = re.match(r"^function (\w+)\(", s)
        if mm:
            c["m"].add(mm.group(1))
            continue
        mm = re.match(r"^(?:read |write )?(\w+): (.+)$", s)
        if mm:
            pname, ptype = mm.group(1), mm.group(2).strip()
            if ptype.startswith("RBXScriptSignal"):
                c["e"].add(pname)
            else:
                c["p"][pname] = ptype
    out = ["return {", "classes = {"]
    for name, c in sorted(classes.items()):
        props = ", ".join(f"{k} = {luastr(v)}" for k, v in sorted(c["p"].items()))
        meth = ", ".join(f"{k} = true" for k in sorted(c["m"]))
        ev = ", ".join(f"{k} = true" for k in sorted(c["e"]))
        sup = f'"{c["s"]}"' if c["s"] else "nil"
        out.append(f"\t{name} = {{ s = {sup}, p = {{ {props} }}, m = {{ {meth} }}, e = {{ {ev} }} }},")
    out.append("},")
    out.append("enums = {")
    for name, items in sorted(enums.items()):
        out.append(f"\t{name} = {{ " + ", ".join(f'"{i}"' for i in items) + " },")
    out.append("},")
    out.append("}")
    with open(os.path.join(OUT, "classdb.luau"), "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    return len(classes), len(enums)


def gen_sources():
    out = ["return {"]
    n = 0
    for root, _, files in os.walk(SRC):
        for fn in sorted(files):
            if fn.endswith(".luau"):
                p = os.path.join(root, fn)
                rel = os.path.relpath(p, SRC).replace(os.sep, "/")
                out.append(f"\t[ {luastr(rel)} ] = {luastr(open(p, encoding='utf-8').read())},")
                n += 1
    out.append("}")
    with open(os.path.join(OUT, "sources.luau"), "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    return n


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    c, e = gen_db()
    n = gen_sources()
    print(f"classdb: {c} classes, {e} enums; sources: {n} files")
