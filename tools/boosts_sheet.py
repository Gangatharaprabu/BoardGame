#!/usr/bin/env python3
"""Edit the pick-one boosts in a spreadsheet.

  python3 tools/boosts_sheet.py export boosts.csv    # data/boosts.json -> boosts.csv (open in Excel or Google Sheets)
  python3 tools/boosts_sheet.py import boosts.csv    # boosts.csv -> data/boosts.json (keeps the settings at the top of the file)

Columns: id, name, text, category, rarity, weight (blank = from rarity), duration (instant, level, rolls:3, uses:1, shots:1),
when (conditions separated by ;), effect (JSON; change only the numbers unless you know the effect).
The words allowed in 'when' and the effect kinds are listed under "_help" in data/boosts.json.
"""
import csv, json, sys, os

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "boosts.json")
COLS = ["id", "name", "text", "category", "rarity", "weight", "duration", "when", "effect"]


def dur_text(d):
    return d["kind"] if d["kind"] in ("instant", "level") else "%s:%d" % (d["kind"], d.get("n", 1))


def dur_parse(t):
    t = t.strip()
    if t in ("instant", "level"):
        return {"kind": t}
    k, n = t.split(":")
    assert k in ("rolls", "uses", "shots"), "bad duration " + t
    return {"kind": k, "n": int(n)}


def export(out):
    d = json.load(open(PATH))
    with open(out, "w", newline="", encoding="utf-8-sig") as f:
        w = csv.writer(f)
        w.writerow(COLS)
        for b in d["boosts"]:
            w.writerow([b["id"], b["name"], b["text"], b["category"], b["rarity"], b.get("weight", ""),
                        dur_text(b["duration"]), ";".join(b.get("when", [])), json.dumps(b["effect"])])
    print("wrote", out, len(d["boosts"]), "boosts")


def import_(src):
    d = json.load(open(PATH))
    rows = []
    seen = set()
    with open(src, newline="", encoding="utf-8-sig") as f:
        for r in csv.DictReader(f):
            if not r["id"].strip():
                continue
            assert r["id"] not in seen, "duplicate id " + r["id"]
            seen.add(r["id"])
            assert r["category"] in d["categories"], "unknown category in " + r["id"]
            assert r["rarity"] in d["rarityWeights"], "unknown rarity in " + r["id"]
            b = {"id": r["id"].strip(), "name": r["name"], "text": r["text"], "category": r["category"], "rarity": r["rarity"]}
            if r["weight"].strip():
                b["weight"] = float(r["weight"])
            b["duration"] = dur_parse(r["duration"])
            b["when"] = [x.strip() for x in r["when"].split(";") if x.strip()]
            b["effect"] = json.loads(r["effect"])
            rows.append(b)
    d["boosts"] = rows
    json.dump(d, open(PATH, "w"), indent=1)
    print("wrote", PATH, len(rows), "boosts")


if __name__ == "__main__" and len(sys.argv) == 3 and sys.argv[1] in ("export", "import"):
    (export if sys.argv[1] == "export" else import_)(sys.argv[2])
else:
    print(__doc__)
