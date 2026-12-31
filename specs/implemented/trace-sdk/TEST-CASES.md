# Trace SDK acceptance cases

Every case below is proposed. The implementation must link the case ID in its test.

| ID | Stimulus | Observable result |
|---|---|---|
| TC-SDK-001 | Fresh initialized record, START before INIT, then unknown verb | 03 then 02, outputs clear |
| TC-SDK-002 | Disable via mixed-case true with invalid URLs, also try default environment | 01, no clock, random, file, DNS or socket operations, zero output, STOP 00 |
| TC-SDK-003 | INIT twice, STOP twice, reinitialize | 00, 03, 00, 00 then new empty state |
| TC-SDK-004 | Open 32 contexts then one more, END all and END again | 05 leaves top unchanged, reverse parent restoration, final 03 |
| TC-SDK-005 | Alternate two records, one sampled and one unsampled | Distinct active IDs, no queue or counter cross-talk |
| TC-SDK-006 | Blank, one, 128 bytes, control or quoted label | 04 for blank or unsafe, legal labels round trip exactly |
| TC-SDK-007 | Valid W3C 00 parent with flags 03 and an unsampled parent with flags 02 | Preserve trace and parent IDs and emit flags 01 or 00, override root policy |
| TC-SDK-008 | Caller replaces wrong width with spaces before MOVE, version, uppercase, bad separator, zero ID or nonhex | New trace, no invalid bytes reach output |
| TC-SDK-009 | Inject zero random bytes then valid, parent collision, repeated zero, failed OS read | Recover once, else 06 without push |
| TC-SDK-010 | Inject start clock failure, wall clock rollback during span, reverse monotonic reading, end overflow | 06 without push, correct positive duration, then 06 with pop and drop on each bad end |
| TC-SDK-011 | END results 0 through 3 | Numeric codes 0..2, invalid 3 gives 04 and keeps top |
| TC-SDK-012 | Queue size 1, end a child then root, drops near saturation | Preserve child, 07 on root, no wrap |
| TC-SDK-013 | Flush live parent, empty flush, end parent then stop | Each completed span emitted once in order, parent active across first flush |
| TC-SDK-014 | STOP with open sampled and unsampled contexts | 03, count only sampled drops, state cleared |
| TC-SDK-015 | Label defaults and exporter, sampler, protocol, queue 0/1/128/129, timeout 0/1/10000/10001 and oversized configuration | 08 for invalid active values, exact bounds accepted |
| TC-SDK-016 | Console, private regular file, symlink, wrong permissions, partial write | stderr only or one LF-delimited record, 09 on unsafe or incomplete I/O, no fallback |
| TC-SDK-017 | Base path with and without slash and signal-specific overrides | Correct URL, signal timeout and protocol win, no double suffix |
| TC-SDK-018 | Unverified TLS, redirect, proxy environment, userinfo, bad token, non-loopback HTTP | Reject invalid config with 08 or transport with 09, no credential leakage |
| TC-SDK-019 | Full 128-span batch and forced cursor overflow | All spans parse via official tooling or 09 before write, no truncation |
| TC-SDK-020 | HTTP 200 empty JSON success, partial warning, two rejected of three | 00 or 10 with exact counters and no retry |
| TC-SDK-021 | 200 invalid JSON, rejected count above batch, body lengths 16384/16385, 400, 401, 500 | Only valid bounded success accepted, remaining failures 09 on first attempt |
| TC-SDK-022 | 408, 429, 502, 503 HTML followed by success, 504, disconnect and Retry-After past deadline | Jitter within bounds, at most three sends and one total deadline, no busy loop |
| TC-SDK-023 | Stopped collector, short timeout and host sentinel | Host reaches following statement, no forced exit, 09, count uncertain deliveries |
| TC-SDK-024 | Golden nested trace above 2^53 sent directly to Jaeger and official collector | Match IDs, parent, labels, ns at OTLP capture, verify backend hierarchy within backend time precision |
| TC-SDK-025 | COBOTELDEMO disabled, active, invalid arguments, export refused | Exit codes 0, 0, 2, 1 respectively, no extra output |
| TC-SDK-026 | Clean cobpkg install and static native link | Qualified COPY builds, emitted trace decodes independently |
| TC-SDK-027 | Seeded sequences of at least 5000 operations, two independent records | Reference stack agrees after every step, depth <=32, queued <=capacity, no reuse of stale output |
| TC-SDK-028 | Java producer to COBOL to Python via traceparent | One trace, two parent edges, fresh IDs, unsampled chain emits no spans |

Record seeds, compiler, workload, resident memory, CPU and host. Benchmark disabled overhead against the same uninstrumented job. Measure START, END, serialization and synchronous transport separately. The proposed targets of under 1% disabled overhead and under 5 microseconds for sampled in-memory processing are unverified.
