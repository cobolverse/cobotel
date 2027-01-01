      *> SPDX-License-Identifier: MIT
      *> platform. trace-sdk Linux ABI boundary.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. OTELPORT.
       DATA DIVISION.
       LINKAGE SECTION.
       COPY OTELIO.
       PROCEDURE DIVISION USING IO-REC.
           EVALUATE IO-ACTION
             WHEN "ENV"
               CALL "OCENV" USING IO-ENV IO-ARG RETURNING IO-RC
             WHEN "RANDOM"
               CALL "OCRANDOM" USING IO-RANDOM RETURNING IO-RC
             WHEN "REAL" WHEN "MONO"
               CALL "OCTIME" USING IO-ACTION IO-CLOCK
                 RETURNING IO-RC
             WHEN "WRITE"
               CALL "OCWRITE" USING IO-PATH IO-BODY IO-SIZE
                 RETURNING IO-RC
             WHEN "URL"
               CALL "OCURL" USING IO-URL RETURNING IO-RC
             WHEN "POST"
               CALL "OCPOST" USING IO-URL IO-PATH IO-BODY
                  IO-SIZE IO-WAIT IO-REPLY IO-USED IO-RETRY
                  RETURNING IO-RC
             WHEN "SLEEP"
               CALL "OCSLEEP" USING IO-WAIT IO-RETRY
                 RETURNING IO-RC
             WHEN OTHER
               MOVE -1 TO IO-RC
           END-EVALUATE
           GOBACK.
