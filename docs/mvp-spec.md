# MVP Specification: SRAM MBIST Reference IP

## Goal

Create a small, vendor-neutral MBIST demonstrator that can be verified in RTL simulation and later controlled through a software API. The first version validates the controller's functional sequencing; it is not an ATPG engine and does not claim production memory-test coverage.

## Configuration

- Data width: parameterized; default 32 bits.
- Address width: parameterized; default 4 bits (16 words).
- One logical single-port SRAM.
- One MBIST engine owns the SRAM port while `start` is active.
- A simple register interface exposes control and status.

## First algorithm

Implement March C- over every address:

1. `⇑ (w0)` — write zero, ascending.
2. `⇓ (w0)` — write zero, descending.
3. `⇑ (r0, w1)` — read zero then write one, ascending.
4. `⇑ (r1, w0)` — read one then write zero, ascending.
5. `⇓ (r0, w1)` — read zero then write one, descending.
6. `⇓ (r1, w0)` — read one then write zero, descending.
7. `⇑ (r0)` — read zero, ascending.
8. `⇓ (r0)` — read zero, descending.

This is the directional expansion of the conventional March C- sequence. The implementation must document address order and SRAM read latency. A mismatch latches `fail`, `fail_addr`, `expected`, and `observed`; the first version may stop on the first failure.

## Register interface (initial proposal)

32-bit word accesses; offsets are byte offsets.

| Offset | Register | Access | Description |
|---:|---|---|---|
| 0x00 | CONTROL | RW | bit 0: START (write-one pulse); bit 1: ABORT (write-one pulse) |
| 0x04 | STATUS | RO/W1C | bit 0: BUSY; bit 1: DONE; bit 2: FAIL; bit 3: ABORTED |
| 0x08 | FAIL_ADDR | RO | Address of first mismatch |
| 0x0C | EXPECTED | RO | Expected read data at first mismatch |
| 0x10 | OBSERVED | RO | Observed read data at first mismatch |
| 0x14 | CONFIG | RO | Encoded data/address width or implementation ID (final encoding TBD) |

Register behavior is an interface contract for the demonstrator, not copied from any commercial SoC.

## Verification requirements

- A clean memory completes with `done=1`, `fail=0`.
- A stuck-at fault is detected and reports the first failing address/data.
- A transition fault is detected by the selected March sequence and documented fault model.
- Start while busy is ignored or returns a documented error; choose one behavior and test it.
- Abort terminates cleanly and reports `aborted`.
- Reset returns the controller to idle and clears status.

## Out of scope for MVP

- Production ATPG, fault grading, diagnosis, redundancy analysis, and memory repair.
- Vendor-specific register maps or firmware protocols.
- Claiming that behavioral simulation proves silicon defect coverage.
