# OpenDFT-V

**An open-source, vendor-neutral framework for pre-silicon DFT functional validation**

OpenDFT-V is an independently developed project for validating design-for-test (DFT) functionality through RTL simulation, gate-level simulation, timing-aware validation, and software-controlled test infrastructure.

The initial milestone is a configurable SRAM Memory Built-In Self-Test (MBIST) reference implementation. The longer-term objective is to develop a reusable validation flow connecting simulation models, virtual platforms, and physical test-access environments.

For a consolidated overview of completed work, validation results, technical limitations, and next milestones, see the [OpenDFT-V Project Status Report](docs/project-status.md).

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
- IEEE 1149.1-inspired 16-state JTAG TAP with IDCODE, MBIST, and BYPASS instructions.
- 42-bit serial USER-register command/response interface and MBIST register bridge.
- End-to-end JTAG-to-MBIST functional regression, including fault diagnostic readback.
- Verilator simulation and regression Makefile.
- Successful technology-independent synthesis using Yosys with the Surelog/UHDM SystemVerilog frontend.
- Initial SKY130HD standard-cell implementation of the MBIST controller, including placement, clock-tree synthesis, detailed routing, and extracted-parasitic setup/hold analysis.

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
- JTAG TAP reset, IDCODE, BYPASS, instruction selection, and Pause-IR/DR behavior.
- JTAG bridge register access, invalid/busy command handling, and coordinated reset recovery.
- End-to-end JTAG-to-MBIST clean execution and fault diagnostic readback.

The controller-level and integrated RTL regressions pass with Verilator 5.054. The integrated hierarchy has also passed technology-independent Yosys synthesis and design checks.

Synthesized-controller functional validation is implemented:

- Yosys synthesizes the MBIST controller into a generic logic netlist.
- Verilator compiles and simulates the generated netlist with the behavioral SRAM model.
- The synthesized controller completes a clean March C- test.
- Stuck-at fault detection is verified with failure diagnostics.
- Slow-to-rise and slow-to-fall blocked-transition faults are detected with failure diagnostics.
- ABORT behavior is verified during an active MBIST run.
- Asynchronous reset is verified during an active MBIST run, including status and diagnostic-register clearing.

The gate-level integration regression passes all six scenarios with Verilator 5.054.

This validates functional behavior of the generic synthesized controller. It is distinct from the SKY130HD physical implementation described below. Neither flow establishes SDF timing simulation, physical SRAM validation, or silicon defect-coverage measurement. Generic synthesis cell counts are not mapped standard-cell area or PPA results.

## JTAG and MBIST access

The project includes an IEEE 1149.1-inspired JTAG TAP controller and a USER-register
bridge to the MBIST register interface.

The implementation provides:
- A 16-state TAP controller with IDCODE, MBIST, and BYPASS instructions.
- A fixed 42-bit serial command/response frame.
- A toggle-based request/acknowledge handshake between the JTAG TCK and MBIST
  system-clock domains.
- Register reads and writes, including STATUS write-one-to-clear behavior.
- End-to-end TAP-to-MBIST functional verification.

The JTAG regression covers TAP reset, IDCODE readback, instruction selection,
BYPASS, unsupported instructions, Pause-IR/DR paths, MBIST register access,
invalid and busy commands, coordinated reset recovery, and end-to-end MBIST
execution with fault diagnostic readback.

Run the JTAG regression:

    make -C sim jtag-test

**Implementation scope and limitations:**
- The default IDCODE is a placeholder parameter value.
- EXTEST and physical I/O boundary cells are not implemented.
- The bridge's CDC behavior is functionally tested but has not undergone
  physical CDC signoff.
- Reset deassertion synchronization and implementation-specific bundled-data
  timing constraints remain physical-integration requirements.
- These simulations do not establish physical boundary-scan capability or
  silicon defect coverage.

See [JTAG architecture and verification](docs/jtag.md) for protocol details,
register access, reset behavior, and test coverage.
## Build and run

Requirements:

- Verilator (tested with 5.054)
- GNU Make
- A C++ compiler
- Yosys with the Surelog/UHDM `read_sv` plugin (tested with a custom Yosys 0.71+ build)

The synthesis script defaults to the locally built Yosys executable and UHDM plugin under `~/tools/uhdm2rtlil`. Set `YOSYS` and `UHDM_PLUGIN` environment variables to use different installation paths.

Run the controller-level RTL regression with `make -C sim test`.

Run the integrated top-level RTL regression with `make -C sim integration-test`.

Run the JTAG TAP, bridge, and end-to-end MBIST regression with `make -C sim jtag-test`.

Run generic synthesis and synthesized-controller functional validation with `make -C sim gate-level-test`.

Remove generated simulation and synthesis build directories with `make -C sim clean`.

## Synthesized-controller validation

The synthesized-controller validation flow uses Yosys and Verilator:

For the tested toolchain versions, setup instructions, detailed regression procedure, and validation limitations, see [Synthesized MBIST Controller Validation](docs/gate-level-validation.md).

1. The Surelog/UHDM `read_sv` frontend imports the SystemVerilog MBIST controller.
2. Yosys synthesizes the `mbist_controller` top module into a generic logic netlist.
3. Yosys runs design consistency checks and writes the generated Verilog netlist to `synth/build/mbist_controller_gate.v`.
4. Verilator compiles the generated netlist together with the behavioral SRAM model and the gate-level integration testbench.
5. The simulation exercises normal March C- execution, fault detection, abort, and asynchronous reset.

Run the complete flow from the repository root:

```bash
make -C sim synth
make -C sim gate-level-test
```

The synthesis script defaults to:

- Yosys: `~/tools/uhdm2rtlil/out/current/bin/yosys`
- Surelog/UHDM plugin: `~/tools/uhdm2rtlil/build/uhdm2rtlil.so`

To use another installation, override the paths:

```bash
YOSYS=/path/to/yosys \
UHDM_PLUGIN=/path/to/uhdm2rtlil.so \
make -C sim gate-level-test
```

The gate-level regression checks six scenarios:

| Test | Expected result |
|---|---|
| Clean March C- execution | Completion without failure |
| Stuck-at fault | Detection with failure diagnostics |
| Slow-to-rise fault | Detection with failure diagnostics |
| Slow-to-fall fault | Detection with failure diagnostics |
| Active-run abort | ABORTED status and memory request deassertion |
| Asynchronous reset | Status and diagnostic registers cleared |

Generated netlists and simulation build products are placed under `synth/build/` and are excluded from version control. Use `make -C sim clean` to remove generated build artifacts.

**Validation scope:** The generated netlist uses generic synthesis cells rather than a target standard-cell library. The SRAM remains a behavioral model. This flow verifies functional behavior of the synthesized controller; it does not perform technology mapping, SDF timing simulation, physical SRAM characterization, or silicon validation.

## SKY130HD physical implementation

An exploratory OpenROAD flow maps the MBIST controller to SKY130HD standard cells and completes floorplanning, placement, clock-tree synthesis, detailed routing, and extracted-parasitic timing analysis.

Under the documented exploratory TT, 1.8 V, 25 °C timing constraints, the final extracted analysis reports:

- Setup WNS: +3.599 ns; setup TNS: 0 ns.
- Hold WNS: +0.0625 ns; hold TNS: 0 ns.
- Setup and hold violating endpoints: zero.
- OpenROAD detailed-router DRC violations: zero (not foundry signoff DRC).
- Standard-cell area: approximately 5,625.4 µm².

These are single-corner experimental results, not production timing or physical signoff. The merged GDS generation step remains incomplete. The SRAM is still behavioral and is not part of the physical implementation.

See [SKY130HD Physical Implementation and Timing Analysis](docs/sky130-physical-flow.md) for the configuration, commands, results, and limitations.

## SDF timing-simulation investigation

The SKY130HD physical flow generated an SDF file from the routed standard-cell implementation. This provides timing data for subsequent gate-level simulation work; generation alone does not demonstrate that the SDF has been correctly annotated or simulated.

Separate experiments using public SKY130HD standard-cell models and the Xezim simulator have investigated:

- SDF cell and instance matching.
- Timing-path and timing-check annotation.
- Setup and hold checks.
- Recovery and removal checks.
- Timing violations and notifier behavior.

A focused DFRTP timing-check experiment completed six passing scenarios covering clean and violating recovery, clean and violating removal, setup violation, and hold violation. However, the combined experiment model reported zero signal-delay annotations. These results exercise selected SDF timing-check annotation and notifier behavior. Because the combined experiment model reported zero signal-delay annotations, they do not demonstrate successful cell-path delay annotation.

The DFRTP experiment was conducted outside this repository and is not yet a reproducible OpenDFT-V regression target. These results must also be distinguished from the separate generic synthesized-controller regression described above.

**Full routed-netlist SDF simulation remains incomplete.** In particular, the project has not yet demonstrated complete annotation and timing-aware functional validation of the routed SKY130HD netlist.

## Planned development stages

1. **RTL functional validation — completed** — MBIST controller, integration tests, and behavioral fault injection.
2. **Generic synthesized-netlist validation — completed** — functional checks using Yosys and Verilator.
3. **SKY130HD physical implementation — initial milestone completed** — standard-cell mapping, placement, CTS, detailed routing, SDF generation, and extracted-parasitic timing analysis.
4. **SDF timing-simulation validation — in progress** — isolated standard-cell timing experiments completed for selected constructs; full routed-netlist SDF annotation and simulation remain outstanding.
5. **Software and virtual-platform integration — planned** — reusable C++/Python test interfaces and software-driven virtual hardware validation.
6. **Hardware correlation — planned** — FPGA prototyping and comparison with physical test-access results where available.

These stages describe project progress, not claims of silicon signoff. The SKY130HD results are exploratory single-corner results. Full routed-netlist SDF validation, physical SRAM integration, and silicon defect-coverage measurement remain incomplete.

## Repository layout

- `rtl/mbist/` — MBIST controller, SRAM model, and integration wrapper.
- `rtl/jtag/` — JTAG TAP controller and MBIST register bridge.
- `tb/mbist/` — RTL self-checking SystemVerilog testbenches.
- `tb/jtag/` — JTAG TAP, bridge, and end-to-end integration testbenches.
- `tb/gate_level/` — Synthesized-controller testbench.
- `sim/` — Verilator build and regression Makefile.
- `synth/` — Generic synthesis script and generated-netlist workflow.
- `flow/` — SKY130HD OpenROAD design configuration and timing constraints.
- `docs/` — Architecture, specifications, demonstrations, validation reports, and project policies.
- `.github/workflows/` — Automated regression workflow.

## License

Original project source files are licensed under Apache-2.0 unless otherwise noted. Third-party tools and dependencies retain their own licenses. See `THIRD_PARTY.md` as dependencies are incorporated.
