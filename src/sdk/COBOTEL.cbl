      *> SPDX-License-Identifier: MIT
      *> sdk. trace-sdk. Session is in caller memory. IO scratch
      *> belongs to this single-threaded GnuCOBOL runtime only.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. COBOTEL.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY OTELIO.
       COPY VALREC.
       01 ATTEMPT PIC 9.
       01 D PIC 99.
       01 Q PIC 999.
       01 J PIC 9(5).
       01 P PIC 9(6).
       01 GAP-COUNT PIC 999.
       01 SEEN-COUNT PIC 9.
       01 SEEN-TEXT PIC 9.
       01 SYM PIC X.
       01 ACK-FIELDS PIC 9.
       01 FIELD-OK PIC 9.
       01 SCALAR-OK PIC 9.
       01 UNIT-PREFIX PIC XX.
       01 TAIL-SIZE PIC 9.
       01 LOW-BYTE PIC X.
       01 HIGH-BYTE PIC X.
       01 ELAPSED PIC S9(20).
       01 DEADLINE PIC 9(21).
       01 MS-LEFT PIC S9(18).
       01 SPAN-DATA.
          02 TRACE-HEX PIC X(32).
          02 SPAN-HEX PIC X(16).
          02 PARENT-HEX PIC X(16).
          02 SAMPLE-BIT PIC X.
          02 SPAN-LABEL PIC X(128).
          02 UNIX-START PIC 9(19).
          02 INTERNAL-TICK PIC 9(19).
          02 USER-RESULT PIC 9.
       01 EDITED-START PIC Z(18)9.
       01 EDITED-END PIC Z(18)9.
       LINKAGE SECTION.
       COPY OTELREC.
       01 SESSION-AREA.
          02 SDK-STATE PIC X.
             88 LIVE-SESSION VALUE "A".
             88 DISABLED-SESSION VALUE "D".
          02 EXPORT-MODE PIC X(7).
          02 ROOT-BIT PIC X.
          02 SERVICE-LABEL PIC X(128).
          02 MAX-SPANS PIC 999.
          02 TIME-BUDGET PIC 9(5).
          02 DEST-URL PIC X(2048).
          02 FILE-NAME-OPT PIC X(1024).
          02 STACK-SIZE PIC 99.
          02 QUEUE-SIZE PIC 999.
          02 DROPS PIC 9(9).
          02 ACTIVE-SPAN PIC X(232) OCCURS 32.
          02 CLOSED-SPAN PIC X(232) OCCURS 128.
       PROCEDURE DIVISION USING OTEL-REC.
       RUN-COMMAND.
           SET ADDRESS OF SESSION-AREA TO ADDRESS OF OTEL-PRIVATE
           SET OTEL-OK TO TRUE
           MOVE SPACES TO OTEL-TRACEPARENT
           MOVE ZERO TO OTEL-DEPTH OTEL-QUEUED
           EVALUATE TRUE
             WHEN OTEL-OP NOT = "START" AND "END" AND "INIT"
                  AND "FLUSH" AND "STOP"
               SET OTEL-BAD-OP TO TRUE
             WHEN OTEL-OP = "INIT"
               IF LIVE-SESSION OR DISABLED-SESSION
                   SET OTEL-BAD-STATE TO TRUE
               ELSE
                   MOVE ZERO TO OTEL-DROPPED
                   INITIALIZE SESSION-AREA
                   PERFORM CONFIGURE-SESSION
               END-IF
             WHEN OTEL-OP = "STOP"
               IF LIVE-SESSION PERFORM STOP-SESSION END-IF
               MOVE SPACES TO OTEL-PRIVATE
             WHEN DISABLED-SESSION
               SET OTEL-DISABLED TO TRUE
             WHEN NOT LIVE-SESSION
               SET OTEL-BAD-STATE TO TRUE
             WHEN OTEL-OP = "START"
               PERFORM BEGIN-SPAN
             WHEN OTEL-OP = "END"
               PERFORM FINISH-SPAN
             WHEN OTEL-OP = "FLUSH"
               PERFORM FLUSH-QUEUE
           END-EVALUATE
           IF LIVE-SESSION
               MOVE STACK-SIZE TO OTEL-DEPTH
               MOVE QUEUE-SIZE TO OTEL-QUEUED
               MOVE DROPS TO OTEL-DROPPED
               IF STACK-SIZE > 0
                   MOVE ACTIVE-SPAN(STACK-SIZE) TO SPAN-DATA
                   STRING "00-" TRACE-HEX "-" SPAN-HEX "-0"
                     SAMPLE-BIT INTO OTEL-TRACEPARENT
               END-IF
           END-IF
           MOVE ZERO TO RETURN-CODE
           GOBACK.
       READ-SETTING.
           MOVE "ENV" TO IO-ACTION
           CALL "OTELPORT" USING IO-REC
           IF NOT IO-OK SET OTEL-BAD-CONFIG TO TRUE END-IF.
       CONFIGURE-SESSION.
           MOVE "OTEL_SDK_DISABLED" TO IO-ENV
           PERFORM READ-SETTING
           SET OTEL-OK TO TRUE
           IF FUNCTION LOWER-CASE(IO-ARG) = "true"
               PERFORM DISABLE-SESSION
               EXIT PARAGRAPH
           END-IF
           MOVE "OTEL_TRACES_EXPORTER" TO IO-ENV
           PERFORM READ-SETTING
           IF NOT OTEL-OK EXIT PARAGRAPH END-IF
           EVALUATE IO-ARG
             WHEN "none" WHEN SPACES
               PERFORM DISABLE-SESSION
               EXIT PARAGRAPH
             WHEN "console" WHEN "file" WHEN "otlp"
               MOVE IO-ARG TO EXPORT-MODE
             WHEN OTHER
               SET OTEL-BAD-CONFIG TO TRUE
               EXIT PARAGRAPH
           END-EVALUATE
           MOVE "OTEL_SERVICE_NAME" TO IO-ENV
           PERFORM READ-SETTING
           IF IO-ARG = SPACES
               MOVE "unknown_service:cobol" TO IO-ARG
           END-IF
           MOVE IO-ARG TO SERVICE-LABEL VAL-NAME
           MOVE SPACES TO VAL-INBOUND
           CALL "OTELVAL" USING VAL-REC
           IF VAL-BAD OR IO-ARG NOT = SERVICE-LABEL
               SET OTEL-BAD-CONFIG TO TRUE
           END-IF
           MOVE "OTEL_TRACES_SAMPLER" TO IO-ENV
           PERFORM READ-SETTING
           EVALUATE IO-ARG
             WHEN SPACES WHEN "parentbased_always_on"
               MOVE "1" TO ROOT-BIT
             WHEN "parentbased_always_off"
               MOVE "0" TO ROOT-BIT
             WHEN OTHER
               SET OTEL-BAD-CONFIG TO TRUE
           END-EVALUATE
           MOVE "OTEL_BSP_MAX_QUEUE_SIZE" TO IO-ENV
           PERFORM READ-SETTING
           MOVE 64 TO MAX-SPANS
           IF IO-ARG NOT = SPACE
               PERFORM READ-DECIMAL
               IF J > 128 SET OTEL-BAD-CONFIG TO TRUE END-IF
               MOVE J TO MAX-SPANS
           END-IF
           IF EXPORT-MODE = "file"
               MOVE "COBOTEL_FILE" TO IO-ENV
               PERFORM SET-PATH
           END-IF
           IF EXPORT-MODE = "otlp" PERFORM SET-HTTP END-IF
           IF OTEL-OK SET LIVE-SESSION TO TRUE END-IF.
       SET-PATH.
           PERFORM READ-SETTING
           MOVE IO-ARG TO FILE-NAME-OPT
           IF IO-ARG = SPACE AND EXPORT-MODE = "otlp"
               EXIT PARAGRAPH
           END-IF
           IF IO-ARG(1:1) NOT = "/" OR IO-ARG NOT = FILE-NAME-OPT
               SET OTEL-BAD-CONFIG TO TRUE
           END-IF.
       READ-DECIMAL.
           MOVE ZERO TO J
           MOVE FUNCTION LENGTH(FUNCTION TRIM(IO-ARG TRAILING))
             TO P
           IF P > 5 OR P = 0
               SET OTEL-BAD-CONFIG TO TRUE
               EXIT PARAGRAPH
           END-IF
           IF IO-ARG(1:P) IS NUMERIC
               COMPUTE J = FUNCTION NUMVAL(IO-ARG(1:P))
           END-IF
           IF J = 0 SET OTEL-BAD-CONFIG TO TRUE END-IF.
       SET-HTTP.
           MOVE "COBOTEL_TOKEN_FILE" TO IO-ENV
           PERFORM SET-PATH
           MOVE "OTEL_EXPORTER_OTLP_TRACES_PROTOCOL" TO IO-ENV
           PERFORM READ-SETTING
           IF IO-ARG = SPACE
               MOVE "OTEL_EXPORTER_OTLP_PROTOCOL" TO IO-ENV
               PERFORM READ-SETTING
           END-IF
           IF IO-ARG NOT = SPACE AND "http/json"
               SET OTEL-BAD-CONFIG TO TRUE
           END-IF
           MOVE 1000 TO TIME-BUDGET
           MOVE "OTEL_EXPORTER_OTLP_TRACES_TIMEOUT" TO IO-ENV
           PERFORM READ-SETTING
           IF IO-ARG = SPACE
               MOVE "OTEL_EXPORTER_OTLP_TIMEOUT" TO IO-ENV
               PERFORM READ-SETTING
           END-IF
           IF IO-ARG NOT = SPACE
               PERFORM READ-DECIMAL
               IF J > 10000 SET OTEL-BAD-CONFIG TO TRUE END-IF
               MOVE J TO TIME-BUDGET
           END-IF
           MOVE "OTEL_EXPORTER_OTLP_TRACES_ENDPOINT" TO IO-ENV
           PERFORM READ-SETTING
           IF IO-ARG NOT = SPACE
               MOVE IO-ARG TO DEST-URL
           ELSE
               MOVE "OTEL_EXPORTER_OTLP_ENDPOINT" TO IO-ENV
               PERFORM READ-SETTING
               MOVE IO-ARG TO DEST-URL
               MOVE FUNCTION LENGTH(FUNCTION TRIM(IO-ARG
                 TRAILING)) TO P
               IF P = 0
                   SET OTEL-BAD-CONFIG TO TRUE
                   EXIT PARAGRAPH
               END-IF
               IF DEST-URL(P:1) NOT = "/" ADD 1 TO P END-IF
               STRING "/v1/traces" INTO DEST-URL POINTER P
                 ON OVERFLOW SET OTEL-BAD-CONFIG TO TRUE
               END-STRING
           END-IF
           MOVE DEST-URL TO IO-URL
           MOVE "URL" TO IO-ACTION
           CALL "OTELPORT" USING IO-REC
           IF NOT IO-OK SET OTEL-BAD-CONFIG TO TRUE END-IF.
       DISABLE-SESSION.
           SET DISABLED-SESSION TO TRUE
           SET OTEL-DISABLED TO TRUE.
       BEGIN-SPAN.
           IF STACK-SIZE >= 32
               SET OTEL-DEPTH-LIMIT TO TRUE
               EXIT PARAGRAPH
           END-IF
           MOVE OTEL-NAME TO VAL-NAME
           MOVE OTEL-INBOUND TO VAL-INBOUND
           CALL "OTELVAL" USING VAL-REC
           IF VAL-BAD SET OTEL-BAD-INPUT TO TRUE
               EXIT PARAGRAPH
           END-IF
           INITIALIZE SPAN-DATA
           EVALUATE TRUE
             WHEN STACK-SIZE > 0
               MOVE ACTIVE-SPAN(STACK-SIZE) TO SPAN-DATA
               MOVE SPAN-HEX TO PARENT-HEX
             WHEN VAL-REMOTE = "Y"
               MOVE OTEL-INBOUND(4:32) TO TRACE-HEX
               MOVE OTEL-INBOUND(37:16) TO PARENT-HEX
               MOVE VAL-SAMPLE TO SAMPLE-BIT
             WHEN OTHER
               MOVE ROOT-BIT TO SAMPLE-BIT
               PERFORM 2 TIMES
                   PERFORM REQUEST-ID
                   IF NOT OTEL-OK EXIT PARAGRAPH END-IF
                   MOVE IO-RANDOM TO TRACE-HEX
                   IF TRACE-HEX NOT = ALL "0" EXIT PERFORM END-IF
               END-PERFORM
               IF TRACE-HEX = ALL "0"
                   SET OTEL-SYSTEM-ERROR TO TRUE EXIT PARAGRAPH
               END-IF
           END-EVALUATE
           PERFORM 2 TIMES
               PERFORM REQUEST-ID
               IF NOT OTEL-OK EXIT PARAGRAPH END-IF
               MOVE IO-RANDOM(1:16) TO SPAN-HEX
               IF SPAN-HEX NOT = ALL "0" AND NOT = PARENT-HEX
                   EXIT PERFORM
               END-IF
           END-PERFORM
           IF SPAN-HEX = ALL "0" OR SPAN-HEX = PARENT-HEX
               SET OTEL-SYSTEM-ERROR TO TRUE EXIT PARAGRAPH
           END-IF
           MOVE OTEL-NAME TO SPAN-LABEL
           IF SAMPLE-BIT = "1"
               MOVE "REAL" TO IO-ACTION
               CALL "OTELPORT" USING IO-REC
               IF NOT IO-OK OR IO-CLOCK = ALL "0"
                   SET OTEL-SYSTEM-ERROR TO TRUE EXIT PARAGRAPH
               END-IF
               MOVE IO-CLOCK TO UNIX-START
               MOVE "MONO" TO IO-ACTION
               CALL "OTELPORT" USING IO-REC
               IF NOT IO-OK
                   SET OTEL-SYSTEM-ERROR TO TRUE EXIT PARAGRAPH
               END-IF
               MOVE IO-CLOCK TO INTERNAL-TICK
           END-IF
           ADD 1 TO STACK-SIZE
           MOVE SPAN-DATA TO ACTIVE-SPAN(STACK-SIZE).
       REQUEST-ID.
           MOVE "RANDOM" TO IO-ACTION
           CALL "OTELPORT" USING IO-REC
           IF NOT IO-OK SET OTEL-SYSTEM-ERROR TO TRUE END-IF.
       FINISH-SPAN.
           IF STACK-SIZE = ZERO
               SET OTEL-BAD-STATE TO TRUE EXIT PARAGRAPH
           END-IF
           IF OTEL-RESULT NOT NUMERIC OR OTEL-RESULT > 2
               SET OTEL-BAD-INPUT TO TRUE EXIT PARAGRAPH
           END-IF
           MOVE ACTIVE-SPAN(STACK-SIZE) TO SPAN-DATA
           SUBTRACT 1 FROM STACK-SIZE
           IF SAMPLE-BIT = "0" EXIT PARAGRAPH END-IF
           MOVE "MONO" TO IO-ACTION
           CALL "OTELPORT" USING IO-REC
           IF NOT IO-OK
               SET OTEL-SYSTEM-ERROR TO TRUE PERFORM COUNT-DROP
               EXIT PARAGRAPH
           END-IF
           COMPUTE ELAPSED = FUNCTION NUMVAL(IO-CLOCK)
             - INTERNAL-TICK
           IF ELAPSED < 0 OR
             UNIX-START + ELAPSED > 9223372036854775807
               SET OTEL-SYSTEM-ERROR TO TRUE PERFORM COUNT-DROP
               EXIT PARAGRAPH
           END-IF
           IF QUEUE-SIZE >= MAX-SPANS
               SET OTEL-QUEUE-FULL TO TRUE PERFORM COUNT-DROP
               EXIT PARAGRAPH
           END-IF
           COMPUTE INTERNAL-TICK = UNIX-START + ELAPSED
           MOVE OTEL-RESULT TO USER-RESULT
           ADD 1 TO QUEUE-SIZE
           MOVE SPAN-DATA TO CLOSED-SPAN(QUEUE-SIZE).
       COUNT-DROP.
           IF DROPS < 999999999 ADD 1 TO DROPS END-IF.
       STOP-SESSION.
           IF STACK-SIZE > 0
               PERFORM VARYING D FROM 1 BY 1 UNTIL D > STACK-SIZE
                   MOVE ACTIVE-SPAN(D) TO SPAN-DATA
                   IF SAMPLE-BIT = "1" PERFORM COUNT-DROP END-IF
               END-PERFORM
           END-IF
           PERFORM FLUSH-QUEUE
           IF OTEL-OK AND STACK-SIZE > 0
               SET OTEL-BAD-STATE TO TRUE
           END-IF
           MOVE DROPS TO OTEL-DROPPED.
       FLUSH-QUEUE.
           IF QUEUE-SIZE = ZERO EXIT PARAGRAPH END-IF
           MOVE ZERO TO GAP-COUNT
           PERFORM ENCODE-REQUEST
           IF OTEL-OK
               MOVE FILE-NAME-OPT TO IO-PATH
               IF EXPORT-MODE = "otlp"
                   PERFORM SEND-REQUEST
                   MOVE LOW-VALUES TO IO-REPLY SYM UNIT-PREFIX
               ELSE
                   MOVE X"0A" TO IO-BODY(P:1)
                   MOVE P TO IO-SIZE
                   MOVE "WRITE" TO IO-ACTION
                   CALL "OTELPORT" USING IO-REC
                   IF NOT IO-OK SET OTEL-EXPORT-ERROR TO TRUE
                   END-IF
               END-IF
           END-IF
           IF OTEL-EXPORT-ERROR MOVE QUEUE-SIZE TO GAP-COUNT
           END-IF
           PERFORM GAP-COUNT TIMES PERFORM COUNT-DROP END-PERFORM
           MOVE ZERO TO QUEUE-SIZE.
       ENCODE-REQUEST.
           MOVE 1 TO P
           STRING '{"resourceSpans":[{"resource":{"attributes":['
               '{"key":"service.name","value":{"stringValue":"'
               FUNCTION TRIM(SERVICE-LABEL)
               '"}}]},"scopeSpans":[{"scope":{"name":"cobotel"},'
               '"spans":[' INTO IO-BODY POINTER P
               ON OVERFLOW SET OTEL-EXPORT-ERROR TO TRUE
           END-STRING
           PERFORM VARYING Q FROM 1 BY 1 UNTIL Q > QUEUE-SIZE
               MOVE CLOSED-SPAN(Q) TO SPAN-DATA
               MOVE UNIX-START TO EDITED-START
               MOVE INTERNAL-TICK TO EDITED-END
               IF Q > 1
                   STRING "," INTO IO-BODY POINTER P
                     ON OVERFLOW SET OTEL-EXPORT-ERROR TO TRUE
                   END-STRING
               END-IF
               STRING '{"traceId":"' TRACE-HEX '","spanId":"'
                   SPAN-HEX '"' INTO IO-BODY POINTER P
                   ON OVERFLOW SET OTEL-EXPORT-ERROR TO TRUE
               END-STRING
               IF PARENT-HEX NOT = SPACE
                   STRING ',"parentSpanId":"' PARENT-HEX '"'
                     INTO IO-BODY POINTER P
                     ON OVERFLOW SET OTEL-EXPORT-ERROR TO TRUE
                   END-STRING
               END-IF
               STRING ',"name":"' FUNCTION TRIM(SPAN-LABEL)
                   '","kind":1,"flags":1,"status":{"code":'
                   USER-RESULT '},"startTimeUnixNano":"'
                   FUNCTION TRIM(EDITED-START)
                   '","endTimeUnixNano":"' FUNCTION TRIM(EDITED-END)
                   '"}' INTO IO-BODY POINTER P
                   ON OVERFLOW SET OTEL-EXPORT-ERROR TO TRUE
               END-STRING
           END-PERFORM
           STRING "]}]}]}" INTO IO-BODY POINTER P
             ON OVERFLOW SET OTEL-EXPORT-ERROR TO TRUE
           END-STRING
           IF P > LENGTH OF IO-BODY SET OTEL-EXPORT-ERROR TO TRUE
           END-IF.
       SEND-REQUEST.
           SET OTEL-EXPORT-ERROR TO TRUE
           MOVE DEST-URL TO IO-URL
           COMPUTE IO-SIZE = P - 1
           MOVE "MONO" TO IO-ACTION
           CALL "OTELPORT" USING IO-REC
           IF NOT IO-OK EXIT PARAGRAPH END-IF
           COMPUTE DEADLINE = FUNCTION NUMVAL(IO-CLOCK)
             + TIME-BUDGET * 1000000
           PERFORM VARYING ATTEMPT FROM 1 BY 1 UNTIL ATTEMPT > 3
               PERFORM TIME-LEFT
               IF MS-LEFT < 1 EXIT PARAGRAPH END-IF
               MOVE MS-LEFT TO IO-WAIT
               MOVE "POST" TO IO-ACTION
               CALL "OTELPORT" USING IO-REC
               EVALUATE IO-RC
                 WHEN 200
                   PERFORM READ-ACK EXIT PARAGRAPH
                 WHEN 0 WHEN 408 WHEN 429 WHEN 502 WHEN 503 WHEN 504
                   IF ATTEMPT = 3 EXIT PARAGRAPH END-IF
                   PERFORM TIME-LEFT
                   IF IO-RETRY >= MS-LEFT EXIT PARAGRAPH END-IF
                   COMPUTE IO-WAIT = FUNCTION MIN(50 * ATTEMPT,
                     MS-LEFT - 1)
                   MOVE "SLEEP" TO IO-ACTION
                   CALL "OTELPORT" USING IO-REC
                   IF NOT IO-OK EXIT PARAGRAPH END-IF
                 WHEN OTHER EXIT PARAGRAPH
               END-EVALUATE
           END-PERFORM.
       TIME-LEFT.
           MOVE "MONO" TO IO-ACTION
           CALL "OTELPORT" USING IO-REC
           IF IO-OK
               COMPUTE MS-LEFT =
                 (DEADLINE - FUNCTION NUMVAL(IO-CLOCK) + 999999)
                 / 1000000
           ELSE
               MOVE ZERO TO MS-LEFT
           END-IF.
      *> Parse the two-field response grammar with a bounded cursor.
      *> Do not display or retain diagnostic text from the server.
       READ-ACK.
           MOVE ZERO TO GAP-COUNT ACK-FIELDS SEEN-COUNT SEEN-TEXT
           MOVE 1 TO P
           PERFORM NEXT-SYMBOL
           IF SYM NOT = "{" EXIT PARAGRAPH END-IF
           PERFORM ADVANCE
           IF SYM NOT = "}"
               IF P + 15 > IO-USED EXIT PARAGRAPH END-IF
               IF IO-REPLY(P:16) NOT = '"partialSuccess"'
                   EXIT PARAGRAPH
               END-IF
               ADD 16 TO P
               PERFORM NEXT-SYMBOL
               IF SYM NOT = ":" EXIT PARAGRAPH END-IF
               PERFORM ADVANCE
               IF SYM NOT = "{" EXIT PARAGRAPH END-IF
               PERFORM ADVANCE
               IF SYM NOT = "}"
                   PERFORM UNTIL ACK-FIELDS = 2
                       MOVE 0 TO FIELD-OK
                       PERFORM PARTIAL-FIELD
                       IF FIELD-OK = 0 EXIT PARAGRAPH END-IF
                       ADD 1 TO ACK-FIELDS
                       IF SYM = "}" EXIT PERFORM END-IF
                       IF SYM NOT = "," OR ACK-FIELDS = 2
                           EXIT PARAGRAPH
                       END-IF
                       PERFORM ADVANCE
                   END-PERFORM
               END-IF
               IF SYM NOT = "}" EXIT PARAGRAPH END-IF
               PERFORM ADVANCE
           END-IF
           IF SYM NOT = "}" EXIT PARAGRAPH END-IF
           PERFORM ADVANCE
           IF P <= IO-USED EXIT PARAGRAPH END-IF
           IF ACK-FIELDS > 0
               SET OTEL-PARTIAL TO TRUE
           ELSE
               SET OTEL-OK TO TRUE
           END-IF.
       ADVANCE.
           ADD 1 TO P
           PERFORM NEXT-SYMBOL.
       NEXT-SYMBOL.
           MOVE LOW-VALUE TO SYM
           PERFORM UNTIL P > IO-USED
               MOVE IO-REPLY(P:1) TO SYM
               IF SYM NOT = " " AND X"09" AND X"0A" AND X"0D"
                   EXIT PERFORM
               END-IF
               ADD 1 TO P
           END-PERFORM.
       PARTIAL-FIELD.
           IF P + 13 > IO-USED EXIT PARAGRAPH END-IF
           EVALUATE TRUE
             WHEN IO-REPLY(P:14) = '"errorMessage"'
               IF SEEN-TEXT = 1 EXIT PARAGRAPH END-IF
               MOVE 1 TO SEEN-TEXT
               ADD 14 TO P
               PERFORM NEXT-SYMBOL
               IF SYM NOT = ":" EXIT PARAGRAPH END-IF
               PERFORM ADVANCE
               IF SYM NOT = '"' EXIT PARAGRAPH END-IF
               PERFORM READ-MESSAGE
             WHEN OTHER
               IF P + 14 > IO-USED EXIT PARAGRAPH END-IF
               IF IO-REPLY(P:15) NOT = '"rejectedSpans"'
                  OR SEEN-COUNT = 1
                   EXIT PARAGRAPH
               END-IF
               MOVE 1 TO SEEN-COUNT
               ADD 15 TO P
               PERFORM NEXT-SYMBOL
               IF SYM NOT = ":" EXIT PARAGRAPH END-IF
               PERFORM ADVANCE
               PERFORM READ-COUNT
           END-EVALUATE.
       READ-COUNT.
           MOVE P TO J
           IF SYM = '"' ADD 1 TO P END-IF
           IF P > IO-USED EXIT PARAGRAPH END-IF
           IF IO-REPLY(P:1) NOT NUMERIC EXIT PARAGRAPH END-IF
           IF IO-REPLY(P:1) = "0"
               ADD 1 TO P
           ELSE
               PERFORM UNTIL P > IO-USED
                   IF IO-REPLY(P:1) NOT NUMERIC EXIT PERFORM
                   END-IF
                   COMPUTE GAP-COUNT =
                     GAP-COUNT * 10 + FUNCTION NUMVAL(IO-REPLY(P:1))
                     ON SIZE ERROR EXIT PARAGRAPH
                   END-COMPUTE
                   IF GAP-COUNT > QUEUE-SIZE EXIT PARAGRAPH
                   END-IF
                   ADD 1 TO P
               END-PERFORM
           END-IF
           IF IO-REPLY(J:1) = '"'
               IF P > IO-USED EXIT PARAGRAPH END-IF
               IF IO-REPLY(P:1) NOT = '"' EXIT PARAGRAPH END-IF
               ADD 1 TO P
           END-IF
           PERFORM NEXT-SYMBOL
           MOVE 1 TO FIELD-OK.
       READ-MESSAGE.
           ADD 1 TO P
           PERFORM UNTIL P > IO-USED
               MOVE IO-REPLY(P:1) TO SYM
               EVALUATE TRUE
                 WHEN SYM = '"'
                   PERFORM ADVANCE
                   MOVE 1 TO FIELD-OK EXIT PARAGRAPH
                 WHEN SYM < " "
                   EXIT PARAGRAPH
                 WHEN SYM >= X"80"
                   PERFORM READ-UTF8
                   IF SCALAR-OK = 0 EXIT PARAGRAPH END-IF
                 WHEN SYM = "\"
                   ADD 1 TO P
                   IF P > IO-USED EXIT PARAGRAPH END-IF
                   EVALUATE IO-REPLY(P:1)
                     WHEN '"' WHEN "\" WHEN "/" WHEN "n" WHEN "r"
                     WHEN "b" WHEN "t" WHEN "f" CONTINUE
                     WHEN "u"
                       PERFORM READ-UNICODE
                       IF SCALAR-OK = 0 EXIT PARAGRAPH END-IF
                     WHEN OTHER EXIT PARAGRAPH
                   END-EVALUATE
               END-EVALUATE
               ADD 1 TO P
           END-PERFORM.
      *> P starts on the lead byte. Consume exactly one scalar,
      *> leaving P on the last byte for READ-MESSAGE to advance.
       READ-UTF8.
           MOVE 0 TO SCALAR-OK
           MOVE X"80" TO LOW-BYTE
           MOVE X"BF" TO HIGH-BYTE
           EVALUATE SYM
             WHEN X"C2" THRU X"DF"
               MOVE 1 TO TAIL-SIZE
             WHEN X"E0" THRU X"EF"
               MOVE 2 TO TAIL-SIZE
      *> Exclude overlong encodings and surrogate code points.
               IF SYM = X"E0" MOVE X"A0" TO LOW-BYTE END-IF
               IF SYM = X"ED" MOVE X"9F" TO HIGH-BYTE END-IF
             WHEN X"F0" THRU X"F4"
               MOVE 3 TO TAIL-SIZE
      *> Only U+10000 through U+10FFFF need four bytes.
               IF SYM = X"F0" MOVE X"90" TO LOW-BYTE END-IF
               IF SYM = X"F4" MOVE X"8F" TO HIGH-BYTE END-IF
             WHEN OTHER EXIT PARAGRAPH
           END-EVALUATE
           IF P + TAIL-SIZE > IO-USED EXIT PARAGRAPH END-IF
           PERFORM TAIL-SIZE TIMES
               ADD 1 TO P
               IF IO-REPLY(P:1) < LOW-BYTE OR > HIGH-BYTE
                   EXIT PARAGRAPH
               END-IF
               MOVE X"80" TO LOW-BYTE
               MOVE X"BF" TO HIGH-BYTE
           END-PERFORM
           MOVE 1 TO SCALAR-OK.
      *> P starts on u. A high surrogate must be immediately
      *> followed by an escaped low surrogate in the same string.
       READ-UNICODE.
           PERFORM READ-CODE-UNIT
           IF SCALAR-OK = 0 EXIT PARAGRAPH END-IF
           EVALUATE UNIT-PREFIX
             WHEN "D8" THRU "DB"
               MOVE 0 TO SCALAR-OK
               IF P + 2 > IO-USED EXIT PARAGRAPH END-IF
               IF IO-REPLY(P + 1:2) NOT = "\u" EXIT PARAGRAPH
               END-IF
               ADD 2 TO P
               PERFORM READ-CODE-UNIT
               IF UNIT-PREFIX < "DC" OR > "DF"
                   MOVE 0 TO SCALAR-OK
               END-IF
             WHEN "DC" THRU "DF" MOVE 0 TO SCALAR-OK
           END-EVALUATE.
       READ-CODE-UNIT.
           MOVE 0 TO SCALAR-OK
           IF P + 4 > IO-USED EXIT PARAGRAPH END-IF
           MOVE FUNCTION UPPER-CASE(IO-REPLY(P + 1:2))
             TO UNIT-PREFIX
           PERFORM 4 TIMES
               ADD 1 TO P
               EVALUATE IO-REPLY(P:1)
                 WHEN "0" THRU "9" WHEN "a" THRU "f"
                 WHEN "A" THRU "F" CONTINUE
                 WHEN OTHER EXIT PARAGRAPH
               END-EVALUATE
           END-PERFORM
           MOVE 1 TO SCALAR-OK.
