# Architecture

## Initial data path

```text
Python test runner (later)
        |
        v
Register access API (later)
        |
        v
MBIST control/status interface
        |
        v
MBIST RTL controller ---- SRAM interface ---- Behavioral SRAM model
        |                                           |
        +-------------- status/result --------------+
```

## Evolution path

1. Direct RTL testbench drives the register interface.
2. Verilator exposes the RTL model to a C++ harness.
3. A Python/C++ runtime drives the same abstract register operations.
4. A QEMU device model and transport bridge provide a virtual SoC access path.
5. A physical backend uses a documented, authorized test-access adapter.

## Separation of concerns

- **DFT RTL:** actual test controller and test-access logic.
- **Memory model:** functional SRAM behavior and optional fault injection.
- **Runtime:** test intent, register operations, result interpretation.
- **Backend:** how register operations reach the target (testbench, Verilator, QEMU, or physical adapter).

The software runtime must not assume that a register-level model proves scan-chain integrity or physical defect coverage. Physical validation requires the implemented DFT circuitry and appropriate test equipment.
