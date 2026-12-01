#!/usr/bin/env python3
"""Waits until the iPhone and Mac builds of <build number> are processed, then writes the What to Test text.
Each device gets its OWN text: <text file> is the iPhone's, and a file beside it ending in .mac.txt
(0.6.1.txt -> 0.6.1.mac.txt) is the Mac's. Without a .mac.txt both get the same text. (1 Dec 2026: the owner
opened the Mac build and its note talked about the iPhone.)
Apple makes an EMPTY en-US note for each new build by itself, so the text is written with PATCH
on that note (a POST is refused with 409). Usage: what_to_test.py <build> <text file>"""
import json, subprocess, sys, time, os
ASC = os.environ["ASC_PY"]   # the path of the App Store Connect helper script; kept outside this repository
APP = "6840909448"
def asc(*a):
    out = subprocess.run(["python3", ASC, *a], capture_output=True, text=True).stdout
    i = out.find("{"); return (out.splitlines()[0] if out else "", json.loads(out[i:]) if i >= 0 else {})
build, path = sys.argv[1], sys.argv[2]
mac_path = path[:-4] + ".mac.txt" if path.endswith(".txt") else path + ".mac"
texts = {"IOS": open(path).read().strip()}
texts["MAC_OS"] = open(mac_path).read().strip() if os.path.exists(mac_path) else texts["IOS"]
done = set()
for _ in range(80):
    for platform, text in texts.items():
        _, d = asc("GET", f"/v1/builds?filter[app]={APP}&filter[version]={build}&filter[preReleaseVersion.platform]={platform}&fields[builds]=processingState")
        for b in d.get("data", []):
            if b["attributes"]["processingState"] != "VALID" or b["id"] in done: continue
            _, locs = asc("GET", f"/v1/builds/{b['id']}/betaBuildLocalizations")
            en = [l for l in locs.get("data", []) if l["attributes"]["locale"] == "en-US"]
            if en:
                code, _ = asc("PATCH", f"/v1/betaBuildLocalizations/{en[0]['id']}", json.dumps({"data": {"type": "betaBuildLocalizations", "id": en[0]["id"], "attributes": {"whatsNew": text}}}))
            else:
                code, _ = asc("POST", "/v1/betaBuildLocalizations", json.dumps({"data": {"type": "betaBuildLocalizations", "attributes": {"locale": "en-US", "whatsNew": text}, "relationships": {"build": {"data": {"type": "builds", "id": b["id"]}}}}}))
            _, check = asc("GET", f"/v1/builds/{b['id']}/betaBuildLocalizations")
            ok = any((l["attributes"]["whatsNew"] or "").strip() == text for l in check.get("data", []))
            print(platform, b["id"], code, "TEXT SET" if ok else "TEXT MISSING", flush=True)
            if ok: done.add(b["id"])
    if len(done) >= int(os.environ.get("BUILDS", "2")): print("DONE"); sys.exit(0)
    time.sleep(30)
print("TIMEOUT", done); sys.exit(1)
