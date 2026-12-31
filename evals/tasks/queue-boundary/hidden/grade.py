from pathlib import Path
import sys
sys.path.insert(0,"tests/integration")
from host import invoke, command
for size in [1,4,127]:
    rows,_=invoke([command("INIT")]+[command("START"),command("END")]*(size+1),OTEL_BSP_MAX_QUEUE_SIZE=str(size))
    assert rows[-3][2:4]==(size,0) and rows[-1][0]==7
