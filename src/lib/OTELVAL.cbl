      *> SPDX-License-Identifier: MIT
      *> lib. trace-sdk label policy and W3C version 00 extraction.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. OTELVAL.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01 J PIC 999.
       01 K PIC 999.
       01 GLYPH PIC X.
       LINKAGE SECTION.
       COPY VALREC.
       PROCEDURE DIVISION USING VAL-REC.
       MAIN-LOGIC.
           PERFORM CHECK-INPUT
           GOBACK.
       CHECK-INPUT.
           MOVE "N" TO VAL-REMOTE
           MOVE "0" TO VAL-SAMPLE
           MOVE "N" TO V-STATUS
           MOVE 0 TO K
           PERFORM VARYING J FROM 1 BY 1 UNTIL J > 128
               IF VAL-NAME(J:1) NOT = SPACE MOVE J TO K END-IF
           END-PERFORM
           IF K > 0
               MOVE "Y" TO V-STATUS
               PERFORM LABEL-CHARS
               PERFORM CHECK-PARENT
           END-IF.
       LABEL-CHARS.
           MOVE 0 TO J
           PERFORM UNTIL J >= K
               ADD 1 TO J
               MOVE VAL-NAME(J:1) TO GLYPH
               EVALUATE TRUE
                 WHEN GLYPH >= "0" AND GLYPH <= "9"
                 WHEN GLYPH >= "A" AND GLYPH <= "Z"
                 WHEN GLYPH >= "a" AND GLYPH <= "z"
                 WHEN GLYPH = "." OR "-" OR "_" OR ":" OR "/"
                   CONTINUE
                 WHEN OTHER
                   MOVE "N" TO V-STATUS
               END-EVALUATE
           END-PERFORM.
       CHECK-PARENT.
           IF VAL-INBOUND(1:3) NOT = "00-"
              OR VAL-INBOUND(36:1) NOT = "-"
              OR VAL-INBOUND(53:1) NOT = "-"
              OR VAL-INBOUND(4:32) = "00000000000000000000000000000000"
              OR VAL-INBOUND(37:16) = "0000000000000000"
               MOVE "N" TO VAL-REMOTE
           ELSE
               MOVE "Y" TO VAL-REMOTE
               PERFORM HEX-CHARS
           END-IF.
       HEX-CHARS.
           PERFORM VARYING J FROM 4 BY 1 UNTIL J > 55
               MOVE VAL-INBOUND(J:1) TO GLYPH
               EVALUATE TRUE
                 WHEN J = 36 OR 53
                 WHEN GLYPH >= "0" AND GLYPH <= "9"
                 WHEN GLYPH >= "a" AND GLYPH <= "f"
                   CONTINUE
                 WHEN OTHER
                   MOVE "N" TO VAL-REMOTE
               END-EVALUATE
           END-PERFORM
           IF GLYPH = "1" OR "3" OR "5" OR "7" OR "9"
              OR "b" OR "d" OR "f"
               MOVE "1" TO VAL-SAMPLE
           END-IF.
