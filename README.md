# cobotel

Add nested spans to a GnuCOBOL batch program and propagate W3C trace context. The experimental SDK exports OTLP HTTP JSON to a loopback or verified HTTPS endpoint, a pre-provisioned file, or stderr. Export is disabled by default.

[Try the Telemetry Machine](https://cobolverse.github.io/cobotel/) · [API and configuration](specs/implemented/trace-sdk/SPEC.md) · [Source example](src/app/COBOTELDEMO.cbl) · [Tests](docs/TESTING.md)

## Run a job on Linux

Use GnuCOBOL 3.2, a C compiler, binutils, libcurl development headers (7.85+ with asynchronous DNS), Python 3.10+ with PyYAML and jsonschema, Node 18+, ShellCheck, Git, Bash and Make. On Ubuntu run the following from the checkout.

~~~sh
make setup
make build
OTEL_SERVICE_NAME=ledger OTEL_TRACES_EXPORTER=console build/cobotel-example 2> trace.json
python3 -m json.tool trace.json
~~~

The demo starts ARITH, then arith.loop. Its single batch lists the child first because it finished first. Both spans share a traceId. The child's parentSpanId equals the root's spanId.

For Jaeger with the OTLP HTTP receiver enabled at its standard loopback port, run the following.

~~~sh
OTEL_TRACES_EXPORTER=otlp \
OTEL_SERVICE_NAME=ledger \
OTEL_EXPORTER_OTLP_ENDPOINT=http://127.0.0.1:4318 \
build/cobotel-example
~~~

For [cobcollect](https://github.com/cobolverse/cobcollect), also set COBOTEL_TOKEN_FILE to an absolute private 0600 file containing the collector's 64 lowercase hexadecimal characters and optional LF. Supply an explicit OTEL_EXPORTER_OTLP_TRACES_ENDPOINT for a nonstandard path. Never put customer data, arguments or credentials in span names.

## Link an application

~~~sh
export COB_CFLAGS='-pipe -std=gnu17'
cobc -x -static -K COBOTEL -Wall -Werror -I src/copy \
  -o job src/app/COBOTELDEMO.cbl build/libcobotel.a -lcurl
~~~

COPY OTELREC into working storage. INITIALIZE OTEL-REC once per session and CALL "COBOTEL" USING OTEL-REC after setting OTEL-OP to INIT, START, END, FLUSH or STOP. Check OTEL-STATUS after each call. Save and restore the host's RETURN-CODE if it matters. A literal START label may contain letters, digits and the characters underscore, dot, colon, slash and hyphen. Pass an inbound version 00 traceparent only after checking its original byte length is exactly 55. For nested calls the active parent takes precedence.

One record occupies 65,799 bytes. Keep sessions on a single GnuCOBOL execution thread. Up to 32 spans can be open. The default queue holds 64 completed spans and the maximum is 128. Export happens synchronously on FLUSH or STOP. An exporter failure discards that batch and increments the unconfirmed count. A retry may cause duplicate delivery. No background worker, persistent buffer, log, metric or gRPC support is included.

## Develop and verify

~~~sh
make validate
JOBS=4 FULL=1 make validate
make coverage
make site
python3 -m http.server --directory build/pages 8000 --bind 127.0.0.1
~~~

For cobpkg, lock this repository by revision and use COPY OTELREC OF COBOTEL. Link the archive from that revision separately. See [development](docs/DEVELOPMENT.md), [SDK results and limitations](specs/implemented/trace-sdk/IMPLEMENTATION.md) and [Pages verification](specs/implemented/interactive-pages/IMPLEMENTATION.md).

[cobinstrument](https://github.com/cobolverse/cobinstrument) can add the calls. [cobcollect](https://github.com/cobolverse/cobcollect) receives batches and [cobserve](https://github.com/cobolverse/cobserve) stores and displays them.

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [MIT license](LICENSE)
