# Architecture

[Generated dependency graph](architecture.mmd) · [Manifest](../project.yaml)

The application calls COBOTEL with OTEL-REC. Its last 65,536 bytes store configuration, active spans, completed spans and counters. The SDK uses a 232-byte span layout. The 32 active and 128 queued records share no pointers across calls. Transient request and response scratch space belongs to the single-threaded runtime.

OTELVAL validates labels and parent context without I/O. COBOTEL owns the session transitions, monotonic duration arithmetic, bounded encoder and acknowledgement parser. OTELPORT is the only production caller of the Linux ABI. Its seven external routines handle the environment, randomness, clocks, writes, endpoint validation, a single HTTP attempt and retry delay. The checker compares their source declarations and linked symbols to the supported ABI.

The Pages client replays verified fixture files. Its MACHINE program computes sampling and display counters through cobgl. The cob3d camera and picking run on the CPU and the vendored material programs run through WebGL 2. A text inspector remains available if the GPU is unavailable.
