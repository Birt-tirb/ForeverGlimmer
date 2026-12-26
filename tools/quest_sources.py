"""Build the Glimmer lookup from Polestar forever-db 2026.12.1."""
from pathlib import Path
from collections import defaultdict
import json
import sys

db = Path(sys.argv[1])
dest = Path(__file__).resolve().parents[1] / "ForeverGlimmer"

def rows(name):
    with (db / "data" / (name + ".jsonl")).open(encoding="utf8") as stream:
        for line in stream:
            yield json.loads(line)

items = {r["id"] for r in rows("item") if r.get("quest_item")}
sources = defaultdict(set)
for r in rows("item_source"):
    if r["kind"] == "object" and r["item"] in items and r.get("chance") == 100:
        sources[r["item"]].add(r["id"])

lookup = defaultdict(dict)
for r in rows("quest_objective"):
    kind, target = r["kind"], r.get("target")
    ids = {target} if kind == "object" else sources.get(target) if kind == "item" else None
    if ids:
        assert r["n"] not in lookup[r["quest"]]
        lookup[r["quest"]][r["n"]] = (kind, r.get("count"), sorted(ids))

if len(lookup) != 329 or sum(len(v[2]) for t in lookup.values() for v in t.values()) != 512:
    raise ValueError("Unexpected input coverage. Review the new database before updating.")
lines = ["-- GPL-3.0 | Polestar Guides forever-db 2026.12.1, see QuestData-NOTICE.md",
         "-- Quest ID -> objective slot -> kind, required count (0 if unknown), object IDs",
         "local _, ns = ...", "ns.QuestSources = {"]
for quest, slots in sorted(lookup.items()):
    lines.append(f"    [{quest}] = {{")
    for slot, (kind, count, ids) in sorted(slots.items()):
        values = ", ".join(map(str, ids))
        lines.append(f'        [{slot}] = {{"{kind}", {count or 0}, {values}}},')
    lines.append("    },")
lines.append("}")
(dest / "QuestSources.lua").write_bytes(("\n".join(lines)+"\n").encode())
(dest / "QuestData-GPL.txt").write_bytes((db / "LICENSE").read_bytes())
notice = """# Forever Glimmer quest data

QuestSources.lua is derived from Polestar Guides forever-db 2026.12.1 (GPL-3.0).
https://github.com/Polestar-Guides/polestar/tree/9f56f01aac0498f838c356a80ffac883a151de69/forever-db

Modified 26 December 2026. We joined quest_objective, item and item_source by ID,
selected direct objects and guaranteed sources of quest items and grouped by quest
and objective slot. See QuestData-GPL.txt for the licence. Original credits follow.

"""
(dest / "QuestData-NOTICE.md").write_bytes(notice.encode() + (db / "NOTICE.md").read_bytes())
