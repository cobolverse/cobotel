from pathlib import Path
import sys
sys.path.insert(0,"tests/integration")
from host import invoke, command
rows,_=invoke([command("INIT")],OTEL_TRACES_EXPORTER="otlp",OTEL_EXPORTER_OTLP_TRACES_ENDPOINT="https://example.org/v1/traces#x")
assert rows[0][0]==8
