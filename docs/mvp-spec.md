# MVP Specification: SRAM MBIST Reference IP

## Goal

Create a small, vendor-neutral Memory Built-In Self-Test (MBIST)
demonstrator that can be verified in RTL simulation and later controlled
through a software API.

The first version validates the controller's functional sequencing,
register interface, and basic fault detection. It is not an ATPG engine
and does not claim production memory-test coverage.

## Configuration

- Data width: parameterized; default 32 bits.
- Address width: parameterized; default 4 bits (16 words).
- One logical single-port SRAM.
- One MBIST engine owns the SRAM port while a test is active.
- A simple register interface exposes control, status, and diagnostics.
- The behavioral SRAM model supports configurable stuck-at and
  transition-fault injection.
- SRAM contents are unspecified at startup. The MBIST sequence writes
  every address before relying on stored data for its read comparisons;
  the model does not impose a reset-time memory initialization.


## March C- Algorithm

The controller implements the conventional six-element March C-
sequence:

| Element | Address order | Operation |
|---|---|---|
| M0 | Ascending | w0 |
| M1 | Ascending | r0, w1 |
| M2 | Ascending | r1, w0 |
| M3 | Descending | r0, w1 |
| M4 | Descending | r1, w0 |
| M5 | Ascending | r0 |

Notation:

- `↑`: ascending address order, from address 0 to the highest address.
- `↓`: descending address order, from the highest address to address 0.
- `r0`: read and compare against zero.
- `r1`: read and compare against all ones.
- `w0`: write all zeros.
- `w1`: write all ones.

For an SRAM containing N words, the sequence performs 10N memory
operations:

- M0: N writes.
- M1: 2N operations.
- M2: 2N operations.
- M3: 2N operations.
- M4: 2N operations.
- M5: N reads.

For the default 16-word configuration, the expected transaction count
is 160.

The SRAM model uses synchronous access with one-cycle read latency.
The controller accounts for this latency when issuing reads and checking
returned data.

A mismatch latches the first failing address, expected data, and
observed data. The controller then terminates the test with failure
status.

## Register Interface

The demonstrator uses 32-bit register accesses. Register offsets are
byte offsets.

| Offset | Register | Access | Description |
|---:|---|---|---|
| 0x00 | CONTROL | RW | Bit 0: START write-one pulse; bit 1: ABORT write-one pulse |
| 0x04 | STATUS | RO/W1C | Bit 0: BUSY; bit 1: DONE; bit 2: FAIL; bit 3: ABORTED |
| 0x08 | FAIL_ADDR | RO | Address of the first mismatch |
| 0x0C | EXPECTED | RO | Expected data at the first mismatch |
| 0x10 | OBSERVED | RO | Observed data at the first mismatch |
| 0x14 | CONFIG | RO | Encoded data/address width or implementation ID; final encoding TBD |

Register behavior is an interface contract for this demonstrator.
It is independently defined and is not copied from any commercial
SoC register map.

## Verification Status

### Implemented and verified

#### RTL simulation

- Clean SRAM completes March C- with DONE asserted and FAIL deasserted.
- The controller-level testbench independently generates the expected
  March C- transaction sequence and checks address order, read/write
  direction, and write data.
- The default 16-word configuration produces exactly 160 SRAM requests.
- A stuck-at-1 fault on bit 0 at address 3 is detected; the failure
  diagnostics report address 3, expected value 0, and observed value 1.
- A slow-to-rise transition fault on bit 0 at address 3 is detected.
  The selected bit cannot change from 0 to 1; diagnostics report
  expected value `0xffffffff` and observed value `0xfffffffe`.
- A slow-to-fall transition fault on bit 0 at address 3 is detected.
  The selected bit cannot change from 1 to 0; diagnostics report
  expected value `0x00000000` and observed value `0x00000001`.
- Transition-fault direction is controlled independently from stuck-at
  injection. The model represents a persistent blocked-transition fault:
  selected bits cannot make the configured transition during a write.
  Reads return the stored memory value. This is a behavioral fault
  abstraction, not a timing-based SRAM cell-delay model.
- START written while BUSY is ignored; the original run completes with
  the expected 160-request transaction trace.
- ABORT terminates an active run, asserts ABORTED, and prevents further
  SRAM requests.
- Asynchronous reset during an active run clears BUSY, DONE, FAIL,
  ABORTED, and all failure diagnostic registers. No further SRAM
  requests occur while reset is asserted, and the controller remains
  idle after reset release.

#### Integrated top-level verification

- `mbist_top` integrates the MBIST controller with the behavioral SRAM
  model and exposes the register interface and fault-injection controls.
- The top-level integration testbench verifies a clean March C- run
  through the integrated register interface.
- The integration testbench enables a stuck-at fault at address 3 and
  verifies failure status and the expected diagnostic address, expected
  data, and observed data.
- Both the controller-level and integrated testbenches pass after clean
  builds using Verilator 5.054.

#### SystemVerilog elaboration and synthesis

- The SRAM model was parsed and elaborated using Surelog/UHDM through
  the Yosys `read_sv` frontend.
- Process lowering and design checks completed without reported
  problems.
- Full technology-independent synthesis of the SRAM model completed
  successfully. The synthesized model contains 1,648 generic cells,
  including 544 enabled flip-flops and 512 mux cells.
- Full technology-independent synthesis of the integrated `mbist_top`
  hierarchy completed successfully. The hierarchy contains 2,277
  generic cells: 629 in the MBIST controller and 1,648 in the
  behavioral SRAM model.
- Final Yosys design checks on the integrated hierarchy reported
  zero problems.
- ABC emitted informational warnings that certain extracted networks
  were combinational. These did not prevent synthesis or result in
  Yosys design-check failures.

The reported synthesis cell counts are generic technology-independent
logic cells. They are not mapped standard-cell area, physical SRAM
implementation metrics, or PPA results.

### Remaining verification work

- Expand fault injection and test coverage to additional fault
  locations, bit masks, and combinations of fault mechanisms.
- Add further tests for reset and control-interface corner cases as the
  register interface and controller evolve.
- Exercise additional address-width and data-width configurations.
- Add gate-level and SDF-annotated timing validation as later project
  stages; these are not part of the current RTL MVP.

These items are planned verification work and are not claimed as
completed by the current test results.

## Out of Scope for MVP

- Production ATPG, fault grading, diagnosis, redundancy analysis,
  and memory repair.
- Vendor-specific register maps or firmware protocols.
- Physical silicon defect-coverage claims based solely on behavioral
  simulation.
- Claims that the behavioral SRAM model represents every physical
  SRAM fault mechanism.
