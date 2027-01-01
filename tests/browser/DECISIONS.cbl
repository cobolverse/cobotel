      *> SPDX-License-Identifier: MIT
      *> TC-PAGE-003 all legal job, threshold and child counts.
       IDENTIFICATION DIVISION.
       PROGRAM-ID. DECISIONS.
       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01 PARAMS.
          05 J PIC S9(9) COMP-5.
          05 R PIC S9(9) COMP-5.
          05 N PIC S9(9) COMP-5.
          05 K PIC S9(9) COMP-5.
       01 RESULTS.
          05 V PIC S9(9) COMP-5 OCCURS 4.
       01 OUT-LINE.
          05 Z PIC 9 OCCURS 4.
       01 IDX PIC 9.
       PROCEDURE DIVISION.
           PERFORM VARYING J FROM 0 BY 1 UNTIL J >= 100
             PERFORM VARYING R FROM 0 BY 1 UNTIL R > 100
               PERFORM VARYING N FROM 0 BY 1 UNTIL N > 2
                 PERFORM VARYING K FROM 0 BY 1 UNTIL K > 5 + 2 * N
                   CALL "MACHINE" USING PARAMS RESULTS
                   PERFORM VARYING IDX FROM 1 BY 1 UNTIL IDX > 4
                     MOVE V(IDX) TO Z(IDX)
                   END-PERFORM
                   DISPLAY OUT-LINE
                 END-PERFORM
               END-PERFORM
             END-PERFORM
           END-PERFORM
           MOVE 0 TO RETURN-CODE
           GOBACK.
