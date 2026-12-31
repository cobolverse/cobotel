# Testing

Run make validate for formatting, compiler lint, architecture, spec coverage, repository standards, checker tests, build, unit, property, golden and Pages verification. FULL=1 also runs mutation and five independent evaluation scenarios.

* make unit runs Cutlass against the pure OTELVAL subprogram. make coverage needs [cobcov](https://github.com/cobolverse/cobcov) and [cobol2rust](https://github.com/cobolverse/cobol2rust) as sibling checkouts and Rust. Coverage and mutation scores apply to src/lib only.
* PROP_SEED=2019 PROP_CASES=5000 make property drives two records through a seeded reference model. Each command checks status, counters, restored parents and sampling.
* make golden runs tests/golden/sessions.py. The host uses a real linked archive. A second binary wraps selected platform symbols to return controlled failures. The receiver binds an ephemeral loopback port.
* make site-check recompiles both variants of every downloadable program and compares native counters with cobgl over 242,400 transitions. For the Chrome suite install playwright-core in a separate tool directory, set NODE_PATH to its node_modules and run node tests/browser/site.cjs from the repository after make build.
* [Package verification](DEVELOPMENT.md) uses an empty cobpkg home. For backend verification, start an isolated Jaeger instance with OTLP HTTP on 127.0.0.1:4318 and query on 127.0.0.1:16686. Build sdkdrive and compile the Java parent, then run the Python client in an environment containing opentelemetry-sdk.

~~~sh
make build/sdkdrive
javac -d build tests/integration/Parent.java
python3 tests/integration/backend.py
~~~

The backend test sends only its synthetic traces. Never run it against a production collector.
