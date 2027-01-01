# Glossary

**Traceparent** is a W3C header containing version, trace ID, parent span ID and trace flags. The low bit indicates sampling.

**Span** means a timed operation. A nested operation shares its trace ID and receives a new span ID.

**FIFO** is the completion-order queue drained by FLUSH. A child normally finishes before its parent.

**OTLP** is the OpenTelemetry Protocol. This SDK sends JSON requests using HTTP.

**Copybook** means a COBOL source fragment included by COPY. OTELREC defines the caller's inputs, outputs and private storage. An 88 level such as OTEL-OK names a condition on another field.

**Unconfirmed** means that delivery could not be established. The receiver may already have accepted the batch.
