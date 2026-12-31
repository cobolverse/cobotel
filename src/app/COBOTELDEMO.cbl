      *> SPDX-License-Identifier: MIT
      *> app. trace-sdk example, an outer job and an inner loop.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. COBOTELDEMO.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       COPY OTELREC.
       01 ARGS PIC 9(6).
       01 RC PIC 9.
       PROCEDURE DIVISION.
           ACCEPT ARGS FROM ARGUMENT-NUMBER
           IF ARGS NOT = ZERO
               MOVE 2 TO RETURN-CODE
               GOBACK
           END-IF
           INITIALIZE OTEL-REC
           MOVE "INIT" TO OTEL-OP
           CALL "COBOTEL" USING OTEL-REC
           IF OTEL-DISABLED
               MOVE 0 TO RETURN-CODE
               GOBACK
           END-IF
           MOVE "START" TO OTEL-OP
           MOVE "ARITH" TO OTEL-NAME
           PERFORM INVOKE-SDK
           MOVE "arith.loop" TO OTEL-NAME
           PERFORM INVOKE-SDK
           MOVE "END" TO OTEL-OP
           PERFORM INVOKE-SDK
           PERFORM INVOKE-SDK
           MOVE "FLUSH" TO OTEL-OP
           PERFORM INVOKE-SDK
           IF OTEL-OK MOVE 0 TO RC ELSE MOVE 1 TO RC END-IF
           MOVE "STOP" TO OTEL-OP
           CALL "COBOTEL" USING OTEL-REC
           IF NOT OTEL-OK MOVE 1 TO RC END-IF
           MOVE RC TO RETURN-CODE
           GOBACK.
       INVOKE-SDK.
           IF OTEL-OK CALL "COBOTEL" USING OTEL-REC END-IF.
