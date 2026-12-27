# OpenDFT-V

**An open-source, vendor-neutral framework for pre-silicon DFT functional validation**

OpenDFT-V is an independently developed project for validating design-for-test (DFT) functionality through RTL simulation, gate-level simulation, timing-aware validation, and software-controlled test infrastructure.

The initial milestone is a configurable SRAM Memory Built-In Self-Test (MBIST) reference implementation. The longer-term objective is to develop a reusable validation flow connecting simulation models, virtual platforms, and physical test-access environments.

## Project principles

- Vendor-neutral architecture and independently authored implementations.
- Publicly available standards, documentation, and development tools only.
- No vendor-internal specifications, register maps, RTL, firmware, source code, or proprietary test sequences.
- Clear separation between behavioral simulation results and physical silicon test or defect-coverage claims.
- Third-party tools and dependencies retain their respective licenses.

## Current milestone: SRAM MBIST reference IP

The current MVP contains:

- Parameterized MBIST controller with a 32-bit register interface.
- Conventional six-element March C- test sequence.
- Behavioral single-port synchronous-read SRAM model.
- Stuck-at and persistent blocked-transition fault injection.
- First-failure address, expected-data, and observed-data diagnostics.
- Controller-level self-checking SystemVerilog testbench.
- Integrated `mbist_top` wrapper and top-level integration testbench.
- Verilator simulation and regression Makefile.
- Successful technology-independent synthesis using Yosys with the Surelog/UHDM SystemVerilog frontend.

The default configuration uses a 32-bit data width and a 4-bit address width (16 words). March C- performs 160 memory transactions in this configuration.

The transition-fault model is a behavioral abstraction of blocked data transitions. It is not a timing-based SRAM cell-delay model.

## Verification

The current regression covers:

- Clean March C- execution and transaction ordering.
- Stuck-at fault detection.
- Slow-to-rise and slow-to-fall blocked-transition fault detection.
- START while BUSY behavior.
- ABORT behavior.
- Asynchronous reset during an active test.
- Integrated top-level clean execution and stuck-at fault detection.

Both simulation testbenches have passed clean builds with Verilator 5.054. The integrated hierarchy has also passed technology-independent Yosys synthesis and design checks.

Generic synthesis cell counts are not mapped standard-cell area, physical SRAM implementation metrics, or PPA results.

## Build and run

Requirements:

- Verilator (tested with 5.054)
- GNU Make
- A C++ compiler

Run the controller-level regression with `make -C sim test`.

Run the integrated top-level regression with `make -C sim integration-test`.

Remove generated simulation build directories with `make -C sim clean`.

## Planned development stages

1. **RTL functional validation** — MBIST, test-control interfaces, and behavioral fault injection.
2. **Gate-level validation** — synthesized netlists and verification of inserted DFT logic.
3. **Timing-aware validation** — SDF-annotated simulation and timing-sensitive functional checks.
4. **Software integration** — reusable C++ and Python test-control and reporting interfaces.
5. **Virtual-platform integration** — software-driven validation through virtual hardware models.
6. **Hardware correlation** — FPGA prototyping and, where available, comparison with physical test-access results.

These are planned project stages, not claims of completed functionality. Behavioral simulation alone does not establish physical silicon defect coverage.

## Repository layout

- `rtl/mbist/` — MBIST controller, SRAM model, and integration wrapper.
- `tb/mbist/` — Self-checking SystemVerilog testbenches.
- `sim/` — Verilator build and regression Makefile.
- `software/` — Planned Python and C++ test clients.
- `platform/` — Planned virtual-platform integration.
- `physical/` — Planned physical test-access adapters.
- `docs/` — Architecture, interface, and verification specifications.
- `examples/` — Reference examples.

## License

Original project source files are licensed under Apache-2.0 unless otherwise noted. Third-party tools and dependencies retain their own licenses. See `THIRD_PARTY.md` as dependencies are incorporated.
