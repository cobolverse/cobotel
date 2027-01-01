# SPDX-License-Identifier: MIT
"""Exercise the static archive through an independent COBOL host."""
import os
import subprocess


def command(verb, name="JOB", parent="", result=0, session=1):
    assert len(parent) in (0, 55)
    return f"{session}{verb:<8}{result}{parent:<55}{name:<128}\n"


def environment(**options):
    env = {k: v for k, v in os.environ.items() if not k.startswith(("OTEL_", "COBOTEL_"))}
    env["OTEL_TRACES_EXPORTER"] = "console"
    env.update(options)
    return env


def invoke(commands, binary="build/sdkdrive", **opts):
    p = subprocess.run([binary], text=True, input="".join(commands),
                       capture_output=True, env=environment(**opts), timeout=10)
    assert not p.returncode, (p.returncode, p.stderr[-400:])
    states = []
    for line in p.stdout.splitlines():
        code, depth, queue, drops, context = line.split(" ", 4)
        states.append((int(code), int(depth), int(queue), int(drops), context.strip()))
    assert len(states) == len(commands)
    return states, p.stderr
