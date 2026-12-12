# fec_rot_32

The module fec_rot_32 is a purely combinational linear map over GF(2) on 32 bits, with no parameters, clock or reset. It has one input c, 32 bits wide, and one output co, 32 bits wide. Every output bit is the exclusive OR of the listed bits of c, as follows.

co[0] is c bits 0, 9, 11, 18, 21, 22, 27, 29, 30, 31. co[1] is c bits 1, 10, 12, 19, 22, 23, 28, 30, 31. co[2] is c bits 0, 2, 9, 13, 18, 20, 21, 22, 23, 24, 27, 30. co[3] is c bits 1, 3, 10, 14, 19, 21, 22, 23, 24, 25, 28, 31. co[4] is c bits 2, 4, 11, 15, 20, 22, 23, 24, 25, 26, 29. co[5] is c bits 3, 5, 12, 16, 21, 23, 24, 25, 26, 27, 30. co[6] is c bits 4, 6, 13, 17, 22, 24, 25, 26, 27, 28, 31. co[7] is c bits 5, 7, 14, 18, 23, 25, 26, 27, 28, 29. co[8] is c bits 6, 8, 15, 19, 24, 26, 27, 28, 29, 30. co[9] is c bits 7, 9, 16, 20, 25, 27, 28, 29, 30, 31. co[10] is c bits 8, 10, 17, 21, 26, 28, 29, 30, 31.

For n from 11 to 20, co[n] is c bit (n minus 11) XOR c bit (n plus 10); that is, co[11] is c0 and c21, up to co[20] being c9 and c30.

co[21] is c bits 0, 9, 10, 11, 18, 21, 22, 27, 29, 30. co[22] is c bits 1, 10, 11, 12, 19, 22, 23, 28, 30, 31. co[23] is c bits 0, 2, 9, 12, 13, 18, 20, 21, 22, 23, 24, 27, 30. co[24] is c bits 1, 3, 10, 13, 14, 19, 21, 22, 23, 24, 25, 28, 31. co[25] is c bits 2, 4, 11, 14, 15, 20, 22, 23, 24, 25, 26, 29. co[26] is c bits 3, 5, 12, 15, 16, 21, 23, 24, 25, 26, 27, 30. co[27] is c bits 4, 6, 13, 16, 17, 22, 24, 25, 26, 27, 28, 31. co[28] is c bits 5, 7, 14, 17, 18, 23, 25, 26, 27, 28, 29. co[29] is c bits 6, 8, 15, 18, 19, 24, 26, 27, 28, 29, 30. co[30] is c bits 7, 9, 16, 19, 20, 25, 27, 28, 29, 30, 31. co[31] is c bits 8, 10, 17, 20, 21, 26, 28, 29, 30, 31.
