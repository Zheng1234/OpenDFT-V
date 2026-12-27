# OpenDFT-V MBIST Demonstration

This demonstration documents the initial SRAM MBIST reference implementation.

## Clean SRAM test

The integrated mbist_top runs the six-element March C- sequence against
the behavioral SRAM model.

Default configuration:
- Data width: 32 bits
- Address width: 4 bits
- Memory depth: 16 words
- Memory transactions: 160

Expected result:
- MBIST completes.
- DONE is asserted.
- FAIL remains deasserted.
- Failure diagnostics remain clear.

Run: make -C sim integration-test

## Injected stuck-at fault

The integration test enables a stuck-at-1 fault on bit 0 at address 3.

The test expects zero but reads back one.

Expected diagnostics:
- Failure address: 0x00000003
- Expected data: 0x00000000
- Observed data: 0x00000001

The integration test checks that the fault is detected.

## Controller-level regression

Run: make -C sim test

The controller-level testbench covers:
- March C- transaction ordering
- Clean execution
- Stuck-at fault detection
- Slow-to-rise and slow-to-fall blocked-transition fault detection
- ABORT while a test is active
- START while BUSY
- Asynchronous reset during an active test

## Scope and limitations

The SRAM is a behavioral simulation model. Its transition-fault injection
represents a blocked data transition; it is not a timing-based SRAM cell-delay
model.

These results demonstrate functional behavior of this reference
implementation. They do not establish physical silicon defect coverage,
production ATPG capability, or timing sign-off.
