#!/usr/bin/env python3
"""Run Godot headless, and for 'Cannot infer the type' errors replace ':=' with '=' on that line. Repeat."""
import re, subprocess, sys
for it in range(30):
    out = subprocess.run(["timeout", "120", "godot", "--headless", "--quit-after", "5"], capture_output=True, text=True); out = out.stdout + out.stderr

    lines = out.splitlines()
    fixed = 0
    other = []
    for i, l in enumerate(lines):
        if "SCRIPT ERROR" in l and i + 1 < len(lines):
            m = re.search(r"\(res://(.+?):(\d+)\)", lines[i + 1])
            if not m: continue
            path, ln = m.group(1), int(m.group(2))
            if "Cannot infer the type" in l:
                src = open(path).read().split("\n")
                if ":=" in src[ln - 1]:
                    src[ln - 1] = src[ln - 1].replace(":=", "=", 1)
                    open(path, "w").write("\n".join(src)); fixed += 1
                    continue
            other.append(f"{l.strip()}  @ {path}:{ln}")
    if fixed == 0:
        print("\n".join(dict.fromkeys(other)) or "no script errors")
        break
    print(f"pass {it}: fixed {fixed}")
