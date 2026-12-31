---
id: trace-sdk
title: Emit bounded nested spans over OTLP HTTP JSON from COBOL
status: implemented
owner: "@iladin"
approved_by: "@iladin"
interfaces: [COBOTEL, cobotel-example]
---

# A trace from a COBOL job

A batch program needs to produce correlated spans even when its caller and its trace backend use other languages. One caller-owned record holds one independent session. Missing configuration must leave existing jobs silent. This is a proposal for GnuCOBOL 3.2 on Linux, with a portable core and explicit I/O. The [design](DESIGN.md) defines the layout.

## Session protocol

Initialize OTEL-REC once, then set OTEL-OP before each CALL. Space pad character fields on the right. Each call overwrites status, active traceparent (spaces if empty), depth, queued count and cumulative dropped count. A failed operation leaves state unchanged unless specified. Never STOP RUN, print a diagnostic, modify host files other than the specified sink, or inspect unrelated memory. A caller that depends on RETURN-CODE must save and restore it around calls. The subprogram always returns zero through RETURN-CODE. Interpret telemetry status via its 88 levels.

* INIT on fresh or stopped storage reads configuration once. Reset counters. A disabled session returns 01 for all recognized operations except STOP (00 and resets). Repeat INIT while live or disabled is 03. After a failed configuration the record is fresh. Unknown operation always gives 02. Other operations before INIT or after STOP give 03, except idempotent STOP (00).
* START takes a static OTEL-NAME, 1..128 characters from ASCII letters, digits, underscore, dot, colon, slash or hyphen. Omit any variable data. Bad name gives 04. Maximum 32 open spans, then 05 with no push. OTEL-INBOUND is an optional [W3C traceparent](https://www.w3.org/TR/trace-context/) only at depth zero. Support precisely version 00, 55 bytes with lowercase hex and literal hyphens, nonzero 16-byte trace and 8-byte parent IDs. Ignore malformed input and start a fresh root. A nested START always inherits the stack top. Generate a fresh nonzero span ID, and a fresh trace ID for an unparented root, using OS randomness. On a zero output or a span ID matching its parent retry once. Treat a repeated collision as an entropy failure. Entropy failure gives 06, never a deterministic fallback. Do not log the received header.
* Outbound traceparent describes the current span, flags 01 if sampled and 00 otherwise. Inherit parent bit 0, ignoring other bits. Root decision uses configured sampler. Unsampled START still succeeds with propagatable context but no timestamps, queue entry or drop. Capture sampled start using realtime epoch nanoseconds and monotonic nanoseconds. A clock failure gives 06 without push.
* END pops the top. Empty stack gives 03. OTEL-RESULT 0, 1, 2 means unset, OK, error. Invalid result gives 04 without pop. For sampled spans add elapsed monotonic time to the saved realtime start. Reject a failed clock read, negative elapsed or timestamps outside 1..9223372036854775807 with 06, pop and count one drop. Append completed spans in END order. Overflow drops the newest completed span, increments drops, returns 07 and restores parent. Never perform network or file I/O during START or END.
* FLUSH drains completed spans only, including while parents remain open. Empty flush succeeds. Export the FIFO as one request. Apply the acknowledgement table below. Discard the batch from memory after this attempt sequence. Count all spans with unconfirmed delivery as drops (actual remote delivery may differ). Counters saturate at 999999999. No automatic or background flush in this version.
* STOP discards unended sampled spans as drops, flushes completed spans once, wipes private state, returns flush failure in preference to 03 for unclosed spans, otherwise 00. Preserve final drop count until next INIT. Never export an invented END.

## Configuration

Empty optional variables act as unset. Reject malformed active settings with 08. Reject overlong values before copying them into fields. Do not parse arbitrary OTEL headers, resource attributes, baggage or payloads.

| Variable | Meaning |
|---|---|
| OTEL_SDK_DISABLED | Case-insensitive true disables before any other work. Other values act as false. |
| OTEL_TRACES_EXPORTER | none (default), console, file, otlp. One exact choice. none short-circuits. |
| OTEL_SERVICE_NAME | Same label rule as START. Default unknown_service:cobol. |
| OTEL_TRACES_SAMPLER | parentbased_always_on (default) or parentbased_always_off. No probability sampler yet. |
| OTEL_BSP_MAX_QUEUE_SIZE | Decimal 1..128, default 64. Memory remains fixed. |
| COBOTEL_FILE | For file only, required absolute path up to 1024 bytes. Append to a pre-provisioned regular file owned by the process user with mode 0600 in a trusted directory. Reject symlinks. One writer. |
| OTEL_EXPORTER_OTLP_TRACES_PROTOCOL, OTEL_EXPORTER_OTLP_PROTOCOL | Traces setting wins, default http/json. Reject other active protocols. |
| OTEL_EXPORTER_OTLP_TRACES_ENDPOINT, OTEL_EXPORTER_OTLP_ENDPOINT | Use the signal URL exactly, else append v1/traces after ensuring a trailing slash on the base. Require explicit endpoint for otlp. Max 2048 bytes including suffix. Verified HTTPS or literal http://127.0.0.1 only. Reject userinfo, query, fragment, redirects and ambient proxies. |
| COBOTEL_TOKEN_FILE | Optional absolute private file as above with 64 lowercase hex characters and optional LF. Send as Authorization Bearer only to the configured endpoint. Read on flush and erase after use. Required by cobcollect. |
| OTEL_EXPORTER_OTLP_TRACES_TIMEOUT, OTEL_EXPORTER_OTLP_TIMEOUT | Traces setting wins, total monotonic budget per HTTP flush including retries, 1..10000 ms decimal, default 1000. |

## Wire contract and acknowledgement

One [ExportTraceServiceRequest](https://github.com/open-telemetry/opentelemetry-proto/blob/main/opentelemetry/proto/collector/trace/v1/trace_service.proto) JSON object, one resourceSpans group with service.name as a stringValue attribute and one scopeSpans group with scope.name cobotel. No user attributes. Emit [span fields](https://github.com/open-telemetry/opentelemetry-proto/blob/main/opentelemetry/proto/trace/v1/trace.proto) in lowerCamelCase with lowercase hexadecimal traceId and spanId, optional parentSpanId (omit on local roots), name, numeric kind 1, numeric flags 1, status.code as a number and startTimeUnixNano and endTimeUnixNano as quoted canonical decimal integers. Limit output to 131072 bytes. On encoder overflow return 09 and drop batch without writing. Console writes stderr, file appends, both one compact JSON object plus LF. On short write report 09 and count batch as unconfirmed. A file may then end in a partial line.

POST application/json with no compression, following the [OTLP HTTP response rules](https://opentelemetry.io/docs/specs/otlp/#otlphttp-response). Only decode a 200 body, capped at 16384 bytes. For other statuses classify by HTTP code first, close without retaining the body, even for an HTML proxy response.

| Response | Action |
|---|---|
| 200 JSON, valid empty success or empty partialSuccess | 00 |
| 200 JSON with nonempty partialSuccess | 10, count reported rejects only (0..batch size), never retry a warning or partial acceptance |
| 408, 429, 502, 503, 504, transient connect, timeout or disconnect | At most two retries with independent uniform jitter 0..50 then 0..100 ms. Respect a longer valid Retry-After delay. If delay exceeds remaining budget, stop. Exhaustion gives 09. Duplicate delivery is possible. |
| Any other status, bad 200 content type, invalid response including impossible counts, oversize, credential or TLS failure | 09, no retry |

## Compatibility and limits

The implementation PR retires stable template-only LUHNCHK and cardchk with owner approval at a major boundary (proposed 1.0.0). No existing consumer should link a design branch. The new interfaces begin experimental. Statically link the adapter, one thread per session, no shared records or use across fork. A child must initialize fresh storage and abandon inherited records without flushing. Blocking file and console writes are for controlled jobs only. This subset excludes automatic lifecycle, tracestate, baggage, arbitrary attributes, events, links, metrics, logs, durable spooling, protobuf and gRPC. No general OpenTelemetry conformance claim.
