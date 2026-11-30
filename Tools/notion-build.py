#!/usr/bin/env python3
"""Builds notion-export.json (format in Docs/NOTION-EXPORT-FORMAT.md) from the rows copied out of Notion.

Usage: notion-build.py <export folder>
The folder holds raw/visits.json, raw/conditions.json, raw/medicines.json, raw/owncare.json (rows as arrays,
column order below), optionally raw/people.json ({"P1": "name", ...}), raw/files*.jsonl (one line per downloaded
file: {"owner": notionID, "kind": "file"|"receipt", "path": "files/<id>/<name>"}), bodies/<notionID>.md (page
text) and raw/pages.json ([{"notionID","url","title","path","body"}]). Real data stays in that folder, never here.
"""
import json, os, sys, datetime

root = sys.argv[1]
raw = lambda n: json.load(open(os.path.join(root, "raw", n), encoding="utf-8"))
s = lambda x: x or ""
url = lambda i: "https://www.notion.so/" + i

files = {}
import glob
for fl in sorted(glob.glob(os.path.join(root, "raw", "files*.jsonl"))):
    for line in open(fl, encoding="utf-8"):
        line = line.strip()
        if not line:
            continue
        f = json.loads(line)
        if not os.path.exists(os.path.join(root, f["path"])):
            sys.exit("missing file on disk: " + f["path"])
        files.setdefault(f["owner"], []).append({"name": os.path.basename(f["path"]), "path": f["path"], "kind": f["kind"]})

def body(i):
    p = os.path.join(root, "bodies", i + ".md")
    return open(p, encoding="utf-8").read().strip() if os.path.exists(p) else ""

visits = [{
    "notionID": r[0], "url": url(r[0]), "title": s(r[1]), "user": s(r[2]), "date": s(r[3]), "endDate": "",
    "types": r[4], "status": s(r[5]), "description": s(r[6]), "contact": s(r[7]), "sek": r[8],
    "body": body(r[0]), "conditionIDs": r[9], "medicineIDs": r[10], "files": files.get(r[0], []),
} for r in raw("visits.json")]

conditions = [{
    "notionID": r[0], "url": url(r[0]), "name": s(r[1]), "user": s(r[2]), "start": s(r[3]), "end": s(r[4]),
    "types": r[5], "status": s(r[6]), "description": s(r[7]), "consequences": s(r[8]), "body": body(r[0]),
    "files": files.get(r[0], []),
} for r in raw("conditions.json")]

medicines = [{
    "notionID": r[0], "url": url(r[0]), "name": s(r[1]), "user": s(r[2]), "substance": s(r[3]), "tradeName": s(r[4]),
    "format": s(r[5]), "package": s(r[6]), "dosage": s(r[7]), "instructions": s(r[8]), "area": s(r[9]), "inUse": r[10],
    "start": s(r[11]), "end": s(r[12]), "efficiency": s(r[13]), "body": body(r[0]), "conditionIDs": r[14],
    "visitIDs": r[15], "files": files.get(r[0], []),
} for r in raw("medicines.json")]

# Own care has no person column in Notion: the day is its own date, else the day the line was written.
ownCare = [{
    "notionID": r[0], "title": s(r[1]), "user": "", "date": s(r[2]) or s(r[3]), "types": r[4], "dosage": r[5],
    "conditionIDs": r[6],
} for r in raw("owncare.json")]

pages = []
pp = os.path.join(root, "raw", "pages.json")
if os.path.exists(pp):
    for p in json.load(open(pp, encoding="utf-8")):
        p.setdefault("user", "")
        p["files"] = files.get(p["notionID"], [])
        pages.append(p)

people = {}
pe = os.path.join(root, "raw", "people.json")
if os.path.exists(pe):
    people = json.load(open(pe, encoding="utf-8"))

out = {
    "format": 1,
    "exportedAt": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    "people": people, "aliases": {},
    "visits": visits, "conditions": conditions, "medicines": medicines, "ownCare": ownCare, "pages": pages,
}
tmp = os.path.join(root, "notion-export.json.tmp")
json.dump(out, open(tmp, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
os.replace(tmp, os.path.join(root, "notion-export.json"))
nf = sum(len(v) for v in files.values())
print(f"visits {len(visits)} · conditions {len(conditions)} · medicines {len(medicines)} · own care {len(ownCare)} · pages {len(pages)} · files {nf} · bodies {sum(1 for x in visits+conditions+medicines if x['body'])}")
