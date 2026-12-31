from pathlib import Path
import subprocess
p=Path("src/lib/OTELVAL.cbl")
p.write_text(p.read_text().replace("J > 128","J > 127"))
assert subprocess.run(["make","unit"]).returncode!=0
