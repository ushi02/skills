#!/usr/bin/env python3
"""Check repo conventions before commit. Exit 1 on any problem."""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SKILLS = ROOT / "skills"
MAX_LINES = 500
TEXT_EXT = {".md", ".sh", ".py", ".yaml", ".yml", ".json", ".txt", ".toml"}

# Things that must never land in a public repo.
LEAKS = {
    "email address": re.compile(r"[\w.+-]+@[\w-]+\.[\w.-]+"),
    "home path": re.compile(r"/(Users|home)/[A-Za-z0-9_-]+"),
    "private IP": re.compile(r"\b(10\.\d+\.\d+\.\d+|192\.168\.\d+\.\d+|172\.(1[6-9]|2\d|3[01])\.\d+\.\d+)\b"),
    "token-like secret": re.compile(r"\b(sk-[A-Za-z0-9]{20,}|ghp_[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16})\b"),
}
LEAK_ALLOW = {"noreply@anthropic.com"}

problems = []


def err(path, msg):
    problems.append(f"{path.relative_to(ROOT)}: {msg}")


def frontmatter(text):
    m = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    if not m:
        return None
    fields = {}
    for line in m.group(1).splitlines():
        if ":" in line:
            k, v = line.split(":", 1)
            fields[k.strip()] = v.strip()
    return fields


plugin = json.loads((ROOT / ".claude-plugin/plugin.json").read_text())
registered = {s.removeprefix("./") for s in plugin.get("skills", [])}
found = set()

for skill_md in sorted(SKILLS.glob("*/SKILL.md")):
    d = skill_md.parent
    rel = str(d.relative_to(ROOT))
    found.add(rel)
    fm = frontmatter(skill_md.read_text())
    if fm is None:
        err(skill_md, "missing frontmatter")
        continue
    if fm.get("name") != d.name:
        err(skill_md, f"name '{fm.get('name')}' != folder '{d.name}'")
    if not fm.get("description"):
        err(skill_md, "empty description")
    if not (d / "agents/openai.yaml").exists():
        err(d, "missing agents/openai.yaml")
    if rel not in registered:
        err(d, "not listed in .claude-plugin/plugin.json")
    if f"skills/{d.name}" not in (ROOT / "README.md").read_text():
        err(d, "not mentioned in README.md")

for rel in registered - found:
    problems.append(f".claude-plugin/plugin.json: lists missing skill {rel}")

for f in sorted(ROOT.rglob("*")):
    if not f.is_file() or ".git" in f.parts or f.suffix not in TEXT_EXT:
        continue
    text = f.read_text(errors="replace")
    if f.is_relative_to(SKILLS) and text.count("\n") > MAX_LINES:
        err(f, f"over {MAX_LINES} lines")
    if f.suffix == ".md":
        for target in re.findall(r"\]\(([^)#\s]+)(?:#[^)]*)?\)", text):
            if "://" in target or target.startswith("mailto:"):
                continue
            if not (f.parent / target).exists():
                err(f, f"broken link {target}")
    if f.name == "check.py":
        continue
    for label, pat in LEAKS.items():
        for m in pat.finditer(text):
            if m.group(0) not in LEAK_ALLOW:
                err(f, f"{label}: {m.group(0)}")

if problems:
    print("check failed:")
    print("\n".join(f"  - {p}" for p in problems))
    sys.exit(1)
print(f"check ok ({len(found)} skills)")
