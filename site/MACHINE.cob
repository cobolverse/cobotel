      *> SPDX-License-Identifier: MIT
       IDENTIFICATION DIVISION.
       PROGRAM-ID. MACHINE.
       DATA DIVISION.
       LINKAGE SECTION.
       01 SCENARIO-INPUT.
          05 JOB-NO PIC S9(9) COMP-5.
          05 RATE-PCT PIC S9(9) COMP-5.
          05 CHILDREN-N PIC S9(9) COMP-5.
          05 CURSOR-N PIC S9(9) COMP-5.
       01 MACHINE-OUT.
          05 IS-ON PIC S9(9) COMP-5.
          05 ACTIVE-N PIC S9(9) COMP-5.
          05 CARDS-N PIC S9(9) COMP-5.
          05 SENT-N PIC S9(9) COMP-5.
       PROCEDURE DIVISION USING SCENARIO-INPUT MACHINE-OUT.
       LOCATE-CARDS.
           MOVE 0 TO IS-ON ACTIVE-N CARDS-N SENT-N
           IF FUNCTION MOD(JOB-NO * 37 + 11, 100) < RATE-PCT
               MOVE 1 TO IS-ON
           END-IF
           IF CURSOR-N >= 2
               IF CURSOR-N < CHILDREN-N * 2 + 3
                   COMPUTE ACTIVE-N = 1 + FUNCTION MOD(CURSOR-N, 2)
                   COMPUTE CARDS-N =
                       FUNCTION INTEGER((CURSOR-N - 2) / 2) * IS-ON
               ELSE
                   IF CURSOR-N = CHILDREN-N * 2 + 3
                       COMPUTE CARDS-N = (1 + CHILDREN-N) * IS-ON
                   ELSE
                       COMPUTE SENT-N = (1 + CHILDREN-N) * IS-ON
                   END-IF
               END-IF
           END-IF
           GOBACK.
