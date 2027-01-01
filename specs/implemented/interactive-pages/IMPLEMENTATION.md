# Implementation record

The Telemetry Machine replays synthetic jobs captured by tests/browser/record.py from the native archive at e7895b751b99b1f21bb758a1572882bdb6631e7b. The six fixed-format programs each run with both sampler choices. Captured OTLP bytes, including the trailing newline, stay separate from the displayed call trace. The browser verifies release-relative asset names, sizes, hashes, operation order, status and parent relationships before enabling playback. It compiles the reviewed MACHINE source, never fixture data.

The proprietor authorized MIT redistribution of the pinned engines. See [notice](../../../site/engine/NOTICE.txt) and [digests](../../../tests/browser/engine.sha256). The Pages build publishes only the allowlisted files.

## Verification

* make site-check recompiles the six programs and compares normalized native exports. It also compares all four machine counters from GnuCOBOL and cobgl over 242,400 transitions across 30,300 jobs, including all 101 sampling thresholds.
* tests/browser/site.cjs and scenario.cjs passed in Chrome with SwiftShader at widths 1440 and 390 and with WebGL disabled at width 390. The checks use the project prefix and reduced motion. They exercise reset, stepping, inspector selection, native packet bytes, pin-to-pick identity, context loss, unsampled replay and recovery from corrupted fixture data.
* The independent backend test verified all six sampled exports against the Jaeger OTLP receiver. There is no live backend connection in the static site.
* Mutation and coverage figures from the SDK apply to its validator only. The site uses cross-runtime and browser checks.

Manual screen-reader and physical touch testing, 200% zoom, pixel-level projection and color tolerances against reviewed reference images, and GPU restoration remain unverified. The text fallback stays active after context loss. Refresh to request a new GPU context. No desktop or mobile hardware performance claim is made.
