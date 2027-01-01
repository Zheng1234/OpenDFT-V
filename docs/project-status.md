# OpenDFT-V — Project Status, Technical Achievements, and Validation Results

**Status date:** December 29, 2026
**Project:** [OpenDFT-V](https://github.com/Zheng1234/OpenDFT-V)
**License:** Apache-2.0

## 1. Project Overview

OpenDFT-V is an open-source, vendor-neutral framework for pre-silicon Design-for-Test (DFT) functional validation.

The project investigates a reproducible validation path spanning:

1. RTL functional simulation.
2. Synthesized gate-level simulation.
3. Physical implementation and timing analysis.
4. SDF-annotated timing simulation.
5. Future correlation with physical hardware testing.

The initial reference implementation is a memory built-in self-test (MBIST) controller and an SRAM behavioral model. The project uses publicly available tools, open-source design collateral, and public standard-cell models.

A key principle is to distinguish functional fault detection in simulation from physical defect coverage. Successful simulation does not, by itself, establish silicon defect coverage or manufacturing-test effectiveness.

## 2. RTL MBIST Reference Implementation

The initial implementation provides a parameterized MBIST controller and a single-port SRAM behavioral model.

### March C-minus algorithm

The controller implements six March elements:

| Element | Address direction | Operation |
|---|---|---|
| M0 | Ascending | Write 0 |
| M1 | Ascending | Read 0, write 1 |
| M2 | Ascending | Read 1, write 0 |
| M3 | Descending | Read 0, write 1 |
| M4 | Descending | Read 1, write 0 |
| M5 | Ascending | Read 0 |

The default demonstration configuration uses:

- 16 memory words.
- 32 bits per word.
- 160 memory requests for a complete March C-minus execution.

### Controller interface

The controller includes:

- START and ABORT controls.
- BUSY, DONE, FAIL, and ABORTED status reporting.
- Configuration and diagnostic registers.
- First-failure address and expected/observed data reporting.
- Asynchronous reset.
- A simple register interface with READY permanently asserted in the reference implementation.

### SRAM behavioral fault model

The SRAM model supports functional fault injection, including:

- Stuck-at faults.
- Persistent blocked-transition faults.
- Slow-rise behavior.
- Slow-fall behavior.

These mechanisms provide controllable fault scenarios for evaluating the MBIST algorithm and controller response. They are behavioral simulation models, not transistor-level or silicon defect models.

## 3. RTL Functional Regression

The RTL regression exercises normal operation and selected fault and control scenarios.

Validated scenarios include:

- Clean-memory test completion.
- Stuck-at fault detection.
- Slow-rise fault detection.
- Slow-fall fault detection.
- START while BUSY is ignored.
- ABORT handling.
- Asynchronous reset behavior.
- Integration-level MBIST operation.

The tests check both the controller's completion status and the reported diagnostic information where applicable.

The RTL regression establishes functional behavior for the implemented model and test scenarios. It does not establish complete coverage of all SRAM fault models or physical memory defects.

## 4. Synthesized Gate-Level Validation

A synthesis flow was added to validate the MBIST controller after logic synthesis.

### Synthesis flow

The flow uses Yosys with the UHDM front end/plugin setup to process the SystemVerilog design and generate a synthesized Verilog netlist.

The generated gate-level netlist is used by a separate testbench, rather than relying exclusively on RTL simulation.

### Gate-level regression

The gate-level regression checks:

- Clean-memory operation.
- Stuck-at fault detection.
- Slow-rise fault detection.
- Slow-fall fault detection.
- Abort behavior.
- Reset behavior.

This provides an additional validation layer between RTL simulation and physical implementation.

The gate-level tests validate the synthesized controller against the behavioral memory model. They are not a substitute for full routed-netlist timing simulation.

## 5. Automated Regression and Continuous Integration

The repository includes automated RTL regression through GitHub Actions.

The CI workflow builds and uses Verilator and runs the project regression targets.

The project also provides Makefile targets for local regression and synthesis/gate-level validation.

This makes the reference implementation easier to reproduce and helps detect regressions as the project evolves.

## 6. SKY130HD Physical Implementation

An exploratory physical-design flow was established using the open-source SKY130HD platform and OpenROAD-flow-scripts.

The flow covers the major implementation stages:

1. Logic synthesis.
2. Floorplanning.
3. Placement.
4. Clock-tree synthesis.
5. Routing.
6. Parasitic extraction.
7. Static timing analysis.

The physical implementation provides a real standard-cell design context for investigating timing constraints, routing parasitics, and SDF generation.

### Recorded implementation results

The current exploratory run produced the following reported results:

| Metric | Result |
|---|---:|
| Reported standard-cell area | 5,625.4 µm² |
| Reported utilization | 44% |
| Setup WNS | +3.599 ns |
| Setup TNS | 0 |
| Hold WNS | +0.0625 ns |
| Hold TNS | 0 |
| Hold-fix delay cells | 34 |
| Detailed-router DRC violations | 0 |

These are results from the recorded SKY130HD implementation run and its configured constraints. They should not be interpreted as foundry signoff results.

### Generated physical-design artifacts

The flow generated implementation artifacts and reports, including routed netlist, database/DEF, timing constraints, extracted parasitics, timing reports, and an SDF file.

The generated SDF provides a basis for subsequent timing-simulation experiments.

### Physical-flow limitations

The current flow is exploratory rather than production signoff:

- The reported timing analysis is for the configured typical-corner setup, not a complete multi-corner/multi-mode analysis.
- I/O constraints are provisional.
- The design does not yet integrate a physical SRAM macro.
- The reported power result is not considered reliable because activity propagation is incomplete.
- GDS merge was not completed because of a KLayout Python integration issue.
- Zero detailed-router DRC violations do not establish foundry DRC signoff.

## 7. SDF Timing-Simulation Investigation

The project has progressed beyond generating SDF files to investigating how
SDF timing information is interpreted by a simulator and applied to
standard-cell models.

Separate experiments have covered isolated standard-cell models, timing
paths, and timing checks. These experiments investigate specific simulator
and model behaviors; they do not constitute a complete routed-netlist
simulation.

The work has included:

- SDF cell and instance matching.
- Delay annotation investigation.
- Timing-check annotation.
- Setup and hold checks.
- Recovery and removal checks.
- Timing-violation behavior and notifier response.
- Comparison of clean and deliberately violating test scenarios.

The experiments use publicly available SKY130HD standard-cell models and the Xezim simulator.

These isolated experiments are useful for validating specific simulator/model interactions. They should not be described as full-chip routed-netlist SDF validation.

## 8. DFRTP Timing-Check Regression

A focused DFRTP (resettable flip-flop) experiment was completed on December 29, 2026.

The experiment uses a combined regression model, separate SDF files, dedicated testbenches, and an automated regression script.

**Experiment location:** `/tmp/opendft_sdf_models`
**Simulator:** Xezim 0.11.8

### Timing checks exercised

The regression covers four timing-check categories:

- Setup.
- Hold.
- Recovery.
- Removal.

The SDF timing-check values used in the experiment are 200 ps.

### Automated scenarios

Six scenarios were executed:

| Scenario | Expected behavior | Result |
|---|---|---|
| Recovery clean | No recovery violation | PASS |
| Recovery violation | Recovery violation detected | PASS |
| Removal clean | No removal violation | PASS |
| Removal violation | Removal violation detected | PASS |
| Setup violation | Setup violation detected | PASS |
| Hold violation | Hold violation detected | PASS |

The setup and hold testbenches include clean intervals before their deliberate violation scenarios. Recovery and removal each have separate clean and violation executions.

The automated script checks SDF timing-check annotation counts, expected clean/violation log behavior, and testbench PASS messages.

The recorded regression output was:

```text
REGRESSION PASS: recovery clean
REGRESSION PASS: recovery violation
REGRESSION PASS: removal clean
REGRESSION PASS: removal violation
REGRESSION PASS: setup violation
REGRESSION PASS: hold violation
ALL DFRTP REGRESSION SCENARIOS PASS
```

### Annotation scope and interpretation

The six passing scenarios demonstrate selected SDF timing-check annotation,
violation detection, and notifier behavior for the tested DFRTP model.

The combined regression model reported zero signal-delay annotations.
Consequently, these results do not demonstrate successful cell-path delay
annotation or complete timing-delay simulation.

The DFRTP experiment is currently an external experiment under
`/tmp/opendft_sdf_models`. It has not yet been integrated into the public
OpenDFT-V repository.

It is also not a full routed-netlist SDF simulation.

## 9. Current Validation Coverage

| Validation layer | Current status | Scope |
|---|---|---|
| RTL functional simulation | Implemented | MBIST controller and behavioral SRAM scenarios |
| Synthesized gate-level simulation | Implemented | Synthesized controller with behavioral memory model |
| Automated CI regression | Implemented | Repository RTL regression |
| SKY130HD physical implementation | Exploratory flow completed | Standard-cell implementation and timing analysis |
| SDF generation | Completed for current physical run | Routed implementation timing data |
| Isolated standard-cell SDF experiments | In progress | Selected cells and timing constructs |
| External DFRTP timing-check regression | Six scenarios passed | Selected setup, hold, recovery, and removal checks; not integrated into OpenDFT-V |
| Full routed-netlist SDF simulation | Not yet completed | Future validation milestone |
| Physical SRAM macro validation | Not yet completed | Future integration |
| Silicon correlation | Not yet completed | Future hardware validation |

## 10. Important Technical Boundaries

The current achievements demonstrate a growing pre-silicon validation workflow, but several claims would be premature.

The project has not yet established:

- Complete SRAM defect-model coverage.
- Physical SRAM macro defect coverage.
- Manufacturing ATPG fault coverage.
- Foundry-qualified timing signoff.
- Full-chip SDF simulation correctness.
- Silicon-level defect coverage.
- Correlation between simulation results and physical hardware test results.

In particular, detecting injected faults in a behavioral SRAM model is evidence of functional fault detection for those modeled scenarios. It is not a measurement of silicon defect coverage.

Similarly, successful isolated timing-check experiments do not establish that every timing arc and interconnect delay in a routed design is correctly annotated or that a complete routed-netlist SDF simulation is correct.

## 11. Next Engineering Milestones

The next development steps are intended to strengthen the connection between physical implementation, timing simulation, and DFT validation.

### Timing simulation

- Continue validating SDF timing-check annotation using public SKY130HD standard-cell models.
- Integrate selected, verified isolated SDF experiments into the OpenDFT-V repository as reproducible regression tests.
- Expand isolated cell experiments to additional timing-check and cell-delay constructs.
- Investigate complete routed-netlist SDF annotation and timing-aware simulation using the generated physical-design artifacts.
- Quantify annotation coverage and document unsupported or unannotated timing constructs.
- Compare annotated timing behavior against expected cell-model and extracted-parasitic timing data.

### DFT validation

- Extend the MBIST reference implementation and its fault-model coverage.
- Investigate physical SRAM macro integration.
- Improve the relationship between RTL, synthesized netlist, and physical implementation regressions.

### Reproducibility

- Document tool versions, configuration assumptions, and reproducible commands.
- Keep experimental results separate from established regression coverage.
- Continue using publicly available tools, models, and process-design-kit resources.

## 12. Repository Organization

The repository separates RTL, simulation, synthesis, physical implementation, documentation, and automated regression infrastructure.

Important areas include:

- `rtl/` — MBIST controller, SRAM model, and integration RTL.
- `tb/` — RTL and synthesized gate-level testbenches.
- `sim/` — simulation and regression Makefiles.
- `synth/` — synthesis scripts and generated-netlist workflow.
- `physical/` — physical implementation configuration and scripts.
- `docs/` — project specification, demonstration instructions, and technical status.

Generated build products and external experiments are not automatically part of the committed repository.

## 13. Summary

OpenDFT-V has progressed from an RTL-based SRAM MBIST reference implementation to a multi-stage pre-silicon validation project.

The demonstrated work includes:

- March C-minus MBIST functional verification using behavioral SRAM fault injection.
- Synthesized gate-level controller regression.
- Automated RTL regression through GitHub Actions.
- Exploratory SKY130HD physical implementation and timing analysis.
- SDF generation from the physical implementation flow.
- Isolated standard-cell timing experiments.
- Six passing DFRTP timing-check regression scenarios covering setup, hold, recovery, and removal.

The project distinguishes demonstrated simulation results from incomplete timing-validation stages and physical silicon coverage. Its longer-term objective is a reproducible, vendor-neutral framework connecting DFT functional verification, gate-level validation, timing-aware simulation, and eventual physical hardware correlation.
