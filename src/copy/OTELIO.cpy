      *> SPDX-License-Identifier: MIT
      *> platform. trace-sdk Linux primitive requests.
       01 IO-REC.
          02 IO-ACTION PIC X(8).
          02 IO-RC PIC S9(9) COMP-5.
             88 IO-OK VALUE 0.
          02 IO-ENV PIC X(64).
          02 IO-ARG PIC X(2048).
          02 IO-URL PIC X(2048).
          02 IO-PATH PIC X(1024).
          02 IO-WAIT PIC S9(9) COMP-5.
          02 IO-RANDOM PIC X(32).
          02 IO-CLOCK PIC X(19).
          02 IO-SIZE PIC S9(9) COMP-5.
          02 IO-BODY PIC X(131072).
          02 IO-REPLY PIC X(16384).
          02 IO-USED PIC S9(9) COMP-5.
          02 IO-RETRY PIC S9(9) COMP-5.
