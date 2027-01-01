# SPDX-License-Identifier: MIT
"""Capture synthetic GnuCOBOL sessions and compile the exact downloadable programs."""
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
sys.path.insert(0, "tests/integration")
from host import environment

root = Path("site")
revision = "e7895b751b99b1f21bb758a1572882bdb6631e7b"


def program(n, error):
    ops = []
    code = ["      *> SPDX-License-Identifier: MIT",
            "       IDENTIFICATION DIVISION.", "       PROGRAM-ID. MACHINEJOB.",
            "       DATA DIVISION.", "       WORKING-STORAGE SECTION.",
            "       COPY OTELREC.", "       PROCEDURE DIVISION.", "           INITIALIZE OTEL-REC"]

    def call(verb, label="", final=False):
        ops.append(verb + (" " + label if label else ""))
        code.append(f'           MOVE "{verb}" TO OTEL-OP')
        if verb == "START":
            code.append(f'           MOVE "{label}" TO OTEL-NAME')
        if verb == "END":
            code.append(f'           MOVE {2 if final and error else 1} TO OTEL-RESULT')
        code.extend(['           CALL "COBOTEL" USING OTEL-REC',
                     '           IF NOT OTEL-OK MOVE 1 TO RETURN-CODE GOBACK END-IF',
                     '           DISPLAY OTEL-DEPTH " " OTEL-QUEUED " "',
                     '               OTEL-TRACEPARENT'])

    call("INIT")
    call("START", "BATCH")
    for i, label in enumerate(["READ", "POST"][:n]):
        call("START", label)
        call("END", label, i == n-1)
    call("END", "BATCH", not n)
    call("FLUSH")
    call("STOP")
    code.append("           GOBACK.")
    return "\n".join(code)+"\n", ops


def capture(n, err):
    name = f"job-{n}-{err}.cbl"
    source, ops = program(n, err)
    path = Path("build")/name
    path.write_text(source)
    subprocess.run(["cobc", "-x", "-static", "-Wall", "-Werror", "-I", "src/copy",
                    "-o", "build/job", str(path), "build/libcobotel.a", "-lcurl"], check=True)
    for sampled in (0, 1):
        env = environment(OTEL_SERVICE_NAME="ledger", OTEL_TRACES_SAMPLER=
                          "parentbased_always_" + ("on" if sampled else "off"))
        p = subprocess.run(["build/job"], capture_output=True, text=True, env=env, check=True)
        log = []
        for op, line in zip(ops, p.stdout.splitlines(), strict=True):
            depth, queue, active = line.split(" ", 2)
            log.append(dict(op=op, depth=int(depth), queue=int(queue), context=active.strip()))
        yield name, source, f"{n}{err}{sampled}", dict(program=name, steps=log, raw=p.stderr)


def package():
    fixtures = {}
    for n in range(3):
        for err in range(2):
            for name, source, key, item in capture(n, err):
                (root/(name+".txt")).write_text(source)
                fixtures[key] = item
    (root/"sessions.json").write_text(json.dumps(fixtures, separators=(",", ":"))+"\n")
    assets = []
    for path in [root/"sessions.json", *sorted(root.glob("job-*.cbl.txt"))]:
        data = path.read_bytes()
        assets.append(dict(path=path.name, bytes=len(data), sha256=hashlib.sha256(data).hexdigest()))
    manifest = dict(schema=1, project="cobotel", producer=revision, synthetic=True, assets=assets)
    (root/"manifest.json").write_text(json.dumps(manifest, indent=2)+"\n")


if __name__ == "__main__":
    package()
