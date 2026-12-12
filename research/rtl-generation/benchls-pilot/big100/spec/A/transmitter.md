The module transmitter has inputs pc_t (8 bits), clk and fifo_status, and registered 1-bit outputs tx and dma_txend. There is no reset. Everything happens on rising clk edges where fifo_status is 1; when it is 0 all state holds.

State: a 2-bit mode initialised to 0 (idle; 1 start, 2 data, 3 stop), an 8-bit thr, a 10-bit tsr, a flag txrdy, and integer index and clk_count, all other registers without initial values. Every enabled cycle thr loads pc_t.

Idle: tx, txrdy and dma_txend become 1, clk_count and index become 0. If txrdy was already 1, tsr loads 1, old thr, 0 (bit 9 down to bit 0) and mode goes to start; otherwise stays idle (an unknown txrdy counts as not 1).

Start, data and stop each drive tx from tsr bit index. If clk_count is at most 867 it increments; otherwise clk_count clears and the state advances. Start also clears txrdy, and sets dma_txend to 0 while counting; on advancing it increments index and enters data. In data, on advancing, index increments if below 8, else becomes 9 and mode goes to stop. In stop, on advancing, dma_txend becomes 1 and mode returns to idle.
