       *> SPDX-License-Identifier: MIT
       *> OTELREC -- trace-sdk public session. Pass by reference.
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
