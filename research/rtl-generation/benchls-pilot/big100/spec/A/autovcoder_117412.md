The module autovcoder_117412 has no parameters. It has inputs clock_25, clock_maior, rst (active high), att_color, 16-bit v0 to v3, 5-bit sp0 to sp3, 24-bit data_color, and 8-bit outputs red, green and blue. It holds a 32-entry by 24-bit color memory with no reset, four 16-bit sprite registers S0 to S3, four 5-bit code registers P0 to P3, a flag start, a 2-bit state (Inicio 0, Atualizando 1, Enviando 2, Sync 3), a 5-bit index e and a 4-bit counter cnt.

On each rising clock_maior edge with rst low, Sk loads vk, Pk loads spk, and start becomes 1 if the next state computed below equals Sync, else 0; with rst high these hold.

On each rising clock_25 edge, rst high resets state to Inicio and e and cnt to 0. Otherwise state, e and cnt load their next values and, if the next state is Atualizando, the memory entry addressed by the next e is written with data_color.

Next values (by default e and cnt hold): Inicio goes to Atualizando. Atualizando: if e is 31, e becomes 0 and the state goes to Sync; else e increments and it stays. Sync: if start is 1 and cnt is 15, go to Enviando; if start is 1 and cnt is not 15, cnt increments and it stays; if start is 0, stay. cnt is never cleared except by rst, so once at 15 it stays 15. Enviando: if att_color is 1, e becomes 0 and the state goes to Atualizando; otherwise it stays, e increments modulo 32, and a pixel is selected.

Pixel selection uses bit number 15 minus the low 4 bits of e of each Sk, checking S0, S1, S2, S3 in priority order; the first set bit chooses that Pk as color address. The outputs are combinational: when in Enviando with att_color 0 and some such bit set, red, green and blue are bits 23 to 16, 15 to 8 and 7 to 0 of the memory entry at the chosen address; in every other case all three are 0.
