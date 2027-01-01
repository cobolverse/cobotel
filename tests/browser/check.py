# SPDX-License-Identifier: MIT
"""TC-PAGE-001 TC-PAGE-002 TC-PAGE-004 TC-PAGE-011. Clean, hash-checked static release."""
import hashlib
import json
from pathlib import Path
import shutil
import sys
from record import capture, root, revision

out = Path("build/pages")
manifest = json.loads((root/"manifest.json").read_text())
assert (manifest["schema"],manifest["synthetic"],manifest["producer"],manifest["project"]) == (
    1,True,revision,"cobotel")
wanted = {"manifest.json","index.html","style.css","app.js","scene.js","MACHINE.cob"}
names = {"sessions.json"} | {f"job-{n}-{e}.cbl.txt" for n in range(3) for e in range(2)}
assert len(manifest["assets"]) == len(names)
assert sum(item["bytes"] for item in manifest["assets"]) <= 4194304
for item in manifest["assets"]:
    path = item["path"]
    names.remove(path)
    raw = (root/path).read_bytes()
    assert len(raw) == item["bytes"] and hashlib.sha256(raw).hexdigest() == item["sha256"]
    wanted.add(path)
for line in Path("tests/browser/engine.sha256").read_text().splitlines():
    expected,path = line.split("  ",1)
    assert path.startswith("engine/") and ".." not in path
    assert hashlib.sha256((root/path).read_bytes()).hexdigest() == expected
    wanted.add(path)
assert wanted == {p.relative_to(root).as_posix() for p in root.rglob("*") if p.is_file()}
data = json.loads((root/"sessions.json").read_text())
assert set(data)=={f"{n}{e}{s}" for n in range(3) for e in range(2) for s in range(2)}


def normalize(item):
    result = []
    if item["raw"]:
        resource, = json.loads(item["raw"])["resourceSpans"]
        assert resource["resource"]["attributes"] == [{"key":"service.name","value":{"stringValue":"ledger"}}]
        scope, = resource["scopeSpans"]
        assert scope["scope"] == {"name":"cobotel"}
        result = scope["spans"]
        root_id = result[-1]["spanId"]
        assert len({s["spanId"] for s in result}) == len(result)
        assert len({s["traceId"] for s in result}) == 1
        for i,s in enumerate(result):
            assert s.pop("parentSpanId",None) == (root_id if i+1<len(result) else None)
            assert int(s.pop("endTimeUnixNano")) >= int(s.pop("startTimeUnixNano")) > 2**53
            del s["traceId"],s["spanId"]
    return result, [(s["op"],s["depth"],s["queue"],s["context"][-2:]) for s in item["steps"]]


if "--verify" in sys.argv:
    for n in range(3):
        for e in range(2):
            for file,text,key,actual in capture(n,e):
                assert (root/(file+".txt")).read_text()==text
                assert normalize(actual)==normalize(data[key])
    assert [s["queue"] for s in data["211"]["steps"][-6:]] == [1,1,2,3,0,0]
    assert [s["status"]["code"] for s in normalize(data["211"])[0]] == [1,2,1]
if out.exists():
    shutil.rmtree(out)
for relative in wanted:
    path = root/relative
    assert path.resolve().is_relative_to(root.resolve()) and not path.is_symlink()
    (out/relative).parent.mkdir(exist_ok=True,parents=True)
    shutil.copyfile(path,out/relative)
print(f"Packaged {len(wanted)} reviewed files")
