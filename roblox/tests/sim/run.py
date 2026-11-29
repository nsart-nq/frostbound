#!/usr/bin/env python3
"""Regenerate the simulator inputs and play through Frostbound - Roblox Edition headless."""
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
LUAU = os.environ.get("LUAU", "/opt/luau/luau")
subprocess.run([sys.executable, os.path.join(HERE, "gen_db.py")], check=True)
p = subprocess.run([LUAU, os.path.join(HERE, "scenario.luau")], cwd=HERE, capture_output=True, text=True)
sys.stdout.write(p.stdout)
sys.stderr.write(p.stderr)
m = re.search(r"RESULT: (\d+) passed, (\d+) failed, (\d+) script errors", p.stdout)
if not m:
    print("simulator crashed", file=sys.stderr)
    sys.exit(2)
sys.exit(0 if m.group(2) == "0" and m.group(3) == "0" else 1)
