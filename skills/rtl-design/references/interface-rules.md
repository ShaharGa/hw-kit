# Interface rules

1. valid/ready: `valid` must not depend combinationally on `ready`.
2. Once `valid` is high, `data` and `valid` hold until the handshake. Transfer = `valid && ready`.
3. Break long `ready` paths with a skid buffer (`templates.md`).
4. AXI: honour channel independence and the documented ordering/ID rules.
5. AXI: never wait for `ready` before asserting `valid`.
6. Every valid/ready output gets `` `ASSERT_VR_HOLD `` and `` `ASSERT_KNOWN `` on its `valid` (macros in `assert_defines.svh`).
