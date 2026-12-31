# Trace SDK design

## Public contract

One copybook, src/copy/OTELREC.cpy. Put the SPDX comment and all comments at column 8 with *> so the same record compiles under both fixed and free COPY. The last field is private session storage, not an on-disk ABI. Pass by reference and never copy an active session. Keep input values intact across calls. The initial host must explicitly supply literal span names.

```cobol
       01  OTEL-REC.
           05 OTEL-OP              PIC X(8).
           05 OTEL-NAME            PIC X(128).
           05 OTEL-INBOUND         PIC X(55).
           05 OTEL-RESULT          PIC 9.
           05 OTEL-STATUS          PIC X(2).
              88 OTEL-OK           VALUE "00".
              88 OTEL-DISABLED     VALUE "01".
              88 OTEL-BAD-OP       VALUE "02".
              88 OTEL-BAD-STATE    VALUE "03".
              88 OTEL-BAD-INPUT    VALUE "04".
              88 OTEL-DEPTH-LIMIT  VALUE "05".
              88 OTEL-SYSTEM-ERROR VALUE "06".
              88 OTEL-QUEUE-FULL   VALUE "07".
              88 OTEL-BAD-CONFIG   VALUE "08".
              88 OTEL-EXPORT-ERROR VALUE "09".
              88 OTEL-PARTIAL      VALUE "10".
           05 OTEL-TRACEPARENT     PIC X(55).
           05 OTEL-DEPTH           PIC 99.
           05 OTEL-QUEUED          PIC 999.
           05 OTEL-DROPPED         PIC 9(9).
           05 OTEL-PRIVATE         PIC X(65536).
```

OTEL-INBOUND is already length-checked by the caller. Supply spaces if the original length differs, never MOVE an overlong value into a shorter PIC. An extracted header remains an input until explicitly cleared. Child spans inherit the active top independently of this field. Reserve 32 × 288 bytes for active contexts and 128 × 256 for completed spans, leaving 23552 bytes for configuration and counters. Use a compile-time size check and boundary sentinels in tests. One transient encoder buffer and response buffer per flush, no global mutable context. Keep wire timestamps as decimal digits throughout. Use two decimal limbs (seconds and nine digits of fraction) to avoid loss of precision in coverage builds.

## Manifest changes requiring human review

Replace the sample CLI with entry point COBOTELDEMO, component app, binary build/cobotel-example. Register COBOTEL (call, record src/copy/OTELREC.cpy) and cobotel-example (cli), both experimental with spec specs/implemented/trace-sdk/SPEC.md. The example takes no arguments and issues INIT, START for ARITH, START for arith.loop, END twice, FLUSH and STOP. It exits 0 on success or disabled, 2 on unexpected arguments, 1 on any other status, without additional text. Stop on first error after best effort cleanup.

| Component | Path | Dependencies and ownership |
|---|---|---|
| copybooks | src/copy | None. Public and internal records. |
| lib | src/lib | copybooks. Validate context, stack, sampler, queue, response, JSON and retry decisions. Keep all portable logic in the mutation target. |
| platform | src/platform | copybooks, native. COBOL wrappers for environment, file, random bytes, clocks, sleep and HTTP. |
| native | adapters/linux | None. Tool component with explicit C bindings to OS and libcurl only. |
| sdk | src/sdk | copybooks, lib, platform. COBOTEL coordinates the calls. |
| app | src/app | copybooks, sdk. Example and installation smoke check. |
| tests | tests | All above. Never a production dependency. |

Extend no_go_to to platform and sdk, retain no_cycles, no I/O in lib and leaf copybooks. Preserve 5000 property cases, 95% mutation and 90% line coverage. Request a protected checker extension to verify exact external symbols, linked objects and caller edges with negative tests. Do not hide calls behind dynamic names. Replace the sample evals, release payload and devcontainer toolchain only with owner review and required label.

## Adapter decisions

Use getrandom, clock_gettime and POSIX I/O with bounded buffers, short-write handling and close-on-exec. Require asynchronous DNS and an enforced total deadline from libcurl. Require its normal trust store and hostname checks. Disable redirects, proxy inheritance and protocol switching. No custom TLS. Present dependency versions, licenses, container digest and copybook ABI revision for review before adding them. No change to dependencies is part of this proposal.

The [cobstd](https://github.com/cobolverse/cobstd) JSON builder has a 32000-byte text ceiling, smaller than one legal flush. Use a checked COBOL STRING cursor over known punctuation and a restricted label alphabet. Reassess cobstd for the response decoder after checking portability, duplicate keys and exact counters. An unbounded DOM or slicing input into separate JSON documents would compromise the limits. Ship the copybook and fixed-format core via [cobpkg](https://github.com/cobolverse/cobpkg) with an exact revision lock and test a clean consumer using qualified COPY. Supply a separate documented native link step until the package manager can reproduce the whole link. The SDK has no dependency on the three downstream products.

## Review questions

Is explicit synchronous flush suitable for the first jobs? Should an unconfigured exporter stay silent? Can the owner approve the major removal of the two template interfaces, the proposed system dependencies and the protected changes above in the implementation PR?
