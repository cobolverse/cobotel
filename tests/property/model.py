# SPDX-License-Identifier: MIT
"""TC-SDK-027 compare every transition of two independent sessions."""
import os
import random
import re
from host import command, invoke

seed = int(os.environ.get("PROP_SEED", "2019"))
count = int(os.environ.get("PROP_CASES", "5000"))
rng = random.Random(seed)
print(f"TC-SDK-027 seed={seed} steps={count}")
work = []
for _ in range(count):
    op = rng.choices(["INIT", "START", "END", "FLUSH", "STOP", "UNKNOWN"],
                     [12, 43, 32, 7, 4, 2])[0]
    label = rng.choice(("X", "A-Z_9:d/0", "b"*128, ".a", "aa", "a@", "", "X "))
    parent = "00-" + "f"*32 + "-" + "1"*16 + "-0" + str(rng.randrange(4))
    result = rng.randrange(4)
    work.append((op, label, parent, result, rng.randint(1, 2)))

commands = [command(*step) for step in work]
observed, _ = invoke(commands, OTEL_BSP_MAX_QUEUE_SIZE="3")
stacks = [[], [], []]
live = [False]*3
queued = [0]*3
drops = [0]*3
ids = set()
for index, (step, state) in enumerate(zip(work, observed)):
    op, label, parent, result, i = step
    active = stacks[i]
    code = 0
    if op == "INIT":
        if live[i]:
            code = 3
        else:
            live[i] = True
            drops[i] = 0
    elif op == "UNKNOWN":
        code = 2
    elif op == "STOP":
        if active:
            code = 3
            drops[i] += sum(p.endswith("01") for p in active)
        active.clear()
        queued[i] = 0
        live[i] = False
    elif not live[i]:
        code = 3
    elif op == "FLUSH":
        queued[i] = 0
    elif op == "START":
        if len(active) == 32:
            code = 5
        elif not re.fullmatch("[A-Za-z0-9_.:/-]{1,128}", label.rstrip()):
            code = 4
        else:
            p = active[-1] if active else parent
            ctx = state[4]
            assert re.fullmatch(p[:36] + "[0-9a-f]{16}-0" + str(int(p[-1]) % 2), ctx), (index, state)
            assert ctx[36:52] not in ids | {p[36:52], "0"*16}, (index, state)
            ids.add(ctx[36:52])
            active.append(ctx)
    elif not active:
        code = 3
    elif result == 3:
        code = 4
    elif active.pop().endswith("01"):
        if queued[i] == 3:
            code = 7
            drops[i] += 1
        else:
            queued[i] += 1
    expected = (code, len(active), queued[i], drops[i], active[-1] if active else "")
    assert state == expected, (index, step, state, expected)
