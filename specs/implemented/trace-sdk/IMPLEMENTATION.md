# Implementation record

The public record lives in src/copy/OTELREC.cpy. COBOTEL in src/sdk uses caller-owned fixed storage. Its BEGIN-SPAN and FINISH-SPAN paragraphs manage nesting, ENCODE-REQUEST builds a single OTLP document and SEND-REQUEST applies the total deadline, retry limits and response grammar. OTELPORT dispatches to Linux primitives in adapters/linux/io.c. OTELVAL validates the label and W3C header. The statically linked demo issues the entire lifecycle.

## Evidence

* tests/unit/OTELVAL.cut covers label and context boundaries. Cutlass passed nine cases. cobcov observed 28/30 source lines and 18/18 branches. Mutation killed 79 of 82 compiling mutants, or 96.3%, with three survivors and ten stillborn. Both metrics cover src/lib/OTELVAL.cbl only.
* tests/golden/sessions.py exercises cases 001–023 and 025 with a two-session host, test-only linker wrappers and a private loopback receiver. tests/property/model.py compared 5,000 operations at seed 2019 with an independent model.
* tests/integration/backend.py matched a direct native request and all six synthetic sampled fixtures against Jaeger 2.23.0, including timestamp precision and hierarchy. Java-generated parents, GnuCOBOL child spans and Python OpenTelemetry descendants were checked for sampled and unsampled traces. The Java fixture generates W3C headers directly.
* tests/integration/package.sh verified an empty cobpkg cache, exact revision lock, qualified COPY and native static link. See [testing](../../../docs/TESTING.md) for prerequisites and reproduction.

## Scope and remaining verification

The implementation uses 232-byte records for both tables and GnuCOBOL decimal arithmetic for 19-digit timestamps. Session and acknowledgement logic lives in the coordinator. The mutation and cobcov gates cover only the validator. Testing of coordinator behavior currently depends on the linked host. The shared transient buffers require single-threaded execution. The acknowledgement parser accepts the documented fields and rejects unknown fields. Full JSON Unicode validation and full OpenTelemetry SDK conformance have not been established.

The golden run exercises a maximum legal batch, ordinary overflow, unsafe file modes, transport errors and several clock and entropy faults. Forced encoder exhaustion, near-saturation counters, wall-clock rollback during a span, untrusted TLS certificates and precise statistical jitter bounds have not all been injected. No separate upstream Collector distribution, controlled throughput or overhead measurement is claimed.
