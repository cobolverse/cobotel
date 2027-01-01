from pathlib import Path
import sys
sys.path.insert(0,"tests/integration")
from host import invoke, command
for k in range(16):
    header="00-"+"a"*32+"-"+"b"*16+f"-f{k:x}"
    rows,_=invoke([command("INIT"),command("START",parent=header)])
    assert rows[1][-1][-1]==str(k%2)
