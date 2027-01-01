      *> SPDX-License-Identifier: MIT
      *> trace-sdk harness. Two caller-owned records.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. SDKDRIVE.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01 SESSIONS.
          02 HOLDER OCCURS 2.
             03 MARK-A PIC X.
             03 SAVED-REC PIC X(65799).
             03 MARK-B PIC X.
       COPY OTELREC.
       01 CMD-LINE.
          02 SESSION-ID PIC 9.
          02 VERB-IN PIC X(8).
          02 RESULT-IN PIC 9.
          02 PARENT-IN PIC X(55).
          02 NAME-IN PIC X(128).
       PROCEDURE DIVISION.
           INITIALIZE OTEL-REC
           PERFORM VARYING SESSION-ID FROM 1 BY 1
             UNTIL SESSION-ID > 2
             MOVE OTEL-REC TO SAVED-REC(SESSION-ID)
             MOVE "!" TO MARK-A(SESSION-ID) MARK-B(SESSION-ID)
           END-PERFORM
           PERFORM FOREVER
             ACCEPT CMD-LINE
             IF VERB-IN = SPACES EXIT PERFORM END-IF
             MOVE SAVED-REC(SESSION-ID) TO OTEL-REC
             MOVE VERB-IN TO OTEL-OP
             MOVE NAME-IN TO OTEL-NAME
             MOVE PARENT-IN TO OTEL-INBOUND
             MOVE RESULT-IN TO OTEL-RESULT
             CALL "COBOTEL" USING OTEL-REC
             IF RETURN-CODE NOT = 0 OR MARK-A(SESSION-ID) NOT = "!"
                OR MARK-B(SESSION-ID) NOT = "!"
                MOVE 77 TO RETURN-CODE
                GOBACK
             END-IF
             MOVE OTEL-REC TO SAVED-REC(SESSION-ID)
             DISPLAY OTEL-STATUS " " OTEL-DEPTH " " OTEL-QUEUED
                " " OTEL-DROPPED " " OTEL-TRACEPARENT
           END-PERFORM
           GOBACK.
